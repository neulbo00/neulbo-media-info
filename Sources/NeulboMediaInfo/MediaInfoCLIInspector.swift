import Foundation

/// Adapter for the official MediaInfo CLI, which is backed by MediaInfoLib.
/// The executable is expected to be bundled in the app's Resources folder for
/// public distribution. Homebrew paths are supported for local development.
struct MediaInfoCLIInspector: MediaInspecting {
    let engineName = "MediaInfoLib"

    func inspect(_ url: URL) async throws -> MediaInspection {
        let didStartAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        guard url.isFileURL else {
            throw InspectorError.cannotReadFile
        }

        // Normalize the file URL once and use the same path for access checks,
        // MediaInfo and file metadata. Do not rebuild the path through a shell.
        let fileURL = url.standardizedFileURL
        guard FileManager.default.isReadableFile(atPath: fileURL.path) else {
            throw InspectorError.cannotReadFile
        }

        guard let executableURL = Self.executableURL() else {
            throw InspectorError.engineUnavailable
        }

        let output = try await Self.run(executableURL: executableURL, fileURL: fileURL)
        let jsonText = output.hasPrefix("\u{FEFF}") ? String(output.dropFirst()) : output
        let trimmedJSON = jsonText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedJSON.isEmpty else {
            throw InspectorError.invalidEngineOutput("MediaInfo stdout was empty.")
        }

        let rootObject: Any
        do {
            guard let data = trimmedJSON.data(using: .utf8) else {
                throw InspectorError.invalidEngineOutput("MediaInfo stdout was not valid UTF-8.")
            }
            rootObject = try JSONSerialization.jsonObject(with: data)
        } catch let error as InspectorError {
            throw error
        } catch {
            throw InspectorError.invalidEngineOutput("JSON parsing failed: \(error.localizedDescription)")
        }

        guard let root = rootObject as? [String: Any] else {
            throw InspectorError.invalidEngineOutput("The JSON root was not an object.")
        }
        guard let media = root["media"] as? [String: Any] else {
            throw InspectorError.invalidEngineOutput("The JSON report did not contain a media object. Root keys: \(root.keys.sorted().joined(separator: ", ")).")
        }
        guard let tracks = media["track"] as? [Any], !tracks.isEmpty else {
            let mediaKeys = media.keys.sorted().joined(separator: ", ")
            throw InspectorError.invalidEngineOutput("The media object did not contain a non-empty track array. Media keys: \(mediaKeys).")
        }

        var streams: [MediaStream] = []
        var typeCounts: [String: Int] = [:]

        for (index, rawTrack) in tracks.enumerated() {
            guard let track = rawTrack as? [String: Any] else {
                let fallbackOrder = (typeCounts["unknown"] ?? 0) + 1
                typeCounts["unknown"] = fallbackOrder
                streams.append(MediaStream(
                    kind: .unknown,
                    originalType: "Unknown",
                    title: "Unknown #\(fallbackOrder)",
                    sourceIndex: index,
                    typeOrder: nil,
                    fallbackOrder: fallbackOrder,
                    fields: []
                ))
                continue
            }

            let originalType = track["@type"] as? String ?? "Unknown"
            let kind = Self.streamKind(for: originalType)
            let countKey = originalType.lowercased()
            let fallbackOrder = (typeCounts[countKey] ?? 0) + 1
            typeCounts[countKey] = fallbackOrder
            let typeOrder = Self.stringValue(track["@typeorder"])
            let number = typeOrder ?? String(fallbackOrder)
            let title = kind == .general ? "General" : "\(originalType) #\(number)"

            let fields = track.keys
                .filter { !$0.hasPrefix("@") }
                .map { key -> MediaField in
                    let value = MediaJSONValue(any: track[key] ?? NSNull())
                    let metadata = Self.fieldMetadata(key, kind: kind)
                    return MediaField(
                        key: key,
                        label: metadata.label,
                        rawValue: value,
                        priority: metadata.priority,
                        group: metadata.group
                    )
                }
                .sorted { lhs, rhs in
                    switch (lhs.priority, rhs.priority) {
                    case let (left?, right?): return left == right ? lhs.key < rhs.key : left < right
                    case (_?, nil): return true
                    case (nil, _?): return false
                    case (nil, nil): return lhs.key < rhs.key
                    }
                }

            streams.append(MediaStream(
                kind: kind,
                originalType: originalType,
                title: title,
                sourceIndex: index,
                typeOrder: typeOrder,
                fallbackOrder: fallbackOrder,
                fields: fields
            ))
        }

        streams.sort {
            if $0.kind.displayOrder != $1.kind.displayOrder {
                return $0.kind.displayOrder < $1.kind.displayOrder
            }
            return $0.sourceIndex < $1.sourceIndex
        }

        guard !streams.isEmpty else {
            throw InspectorError.invalidEngineOutput("The track array contained no recognizable MediaInfo stream types.")
        }

        let fileSize = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init)
        let prettyJSON = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
        let rawMetadata = prettyJSON.flatMap { String(data: $0, encoding: .utf8) }
        return MediaInspection(
            url: fileURL,
            fileSize: fileSize,
            streams: streams,
            engineName: engineName,
            warnings: [],
            isComplete: true,
            rawMetadata: rawMetadata
        )
    }

    private static func executableURL() -> URL? {
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("mediainfo"),
           FileManager.default.isExecutableFile(atPath: bundled.path) {
            return bundled
        }

        for path in ["/opt/homebrew/bin/mediainfo", "/usr/local/bin/mediainfo", "/usr/bin/mediainfo"] {
            if FileManager.default.isExecutableFile(atPath: path) {
                return URL(fileURLWithPath: path)
            }
        }
        return nil
    }

    private static func run(executableURL: URL, fileURL: URL) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            let stdout = Pipe()
            let stderr = Pipe()
            process.executableURL = executableURL
            process.arguments = ["--Output=JSON", "--Full", "--Language=raw", fileURL.path]
            process.standardOutput = stdout
            process.standardError = stderr
            process.standardInput = FileHandle.nullDevice

            // Finder-launched apps may inherit a non-UTF-8 locale (for example, C).
            // MediaInfo then replaces non-ASCII file-name characters and may emit
            // bytes that cannot be decoded as UTF-8. Pin the child process to UTF-8.
            var environment = ProcessInfo.processInfo.environment
            environment["LANG"] = "en_US.UTF-8"
            environment["LC_ALL"] = "en_US.UTF-8"
            process.environment = environment

            do {
                try process.run()
            } catch {
                throw InspectorError.engineLaunchFailed(error.localizedDescription)
            }

            // Drain both pipes concurrently. Reading stdout first and stderr
            // second can deadlock when a verbose failure fills the stderr pipe.
            let outputCapture = ProcessOutputCapture()
            outputCapture.startReading(
                stdout: stdout.fileHandleForReading,
                stderr: stderr.fileHandleForReading
            )

            process.waitUntilExit()
            outputCapture.waitForCompletion()
            let (capturedStdout, capturedStderr) = outputCapture.data()

            let stderrText = String(decoding: capturedStderr, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let diagnostic = stderrText.isEmpty ? nil : String(stderrText.prefix(1200))

            guard process.terminationStatus == 0 else {
                let detail = diagnostic ?? "No diagnostic text was written to stderr. stdout bytes: \(capturedStdout.count)."
                throw InspectorError.engineFailed(process.terminationStatus, diagnostic: detail)
            }

            guard let text = String(data: capturedStdout, encoding: .utf8) else {
                throw InspectorError.invalidEngineOutput("MediaInfo stdout was not valid UTF-8. stdout bytes: \(capturedStdout.count).")
            }
            return text
        }.value
    }

    private static func streamKind(for type: String) -> MediaStreamKind {
        switch type.lowercased() {
        case "general": return .general
        case "video": return .video
        case "audio": return .audio
        case "text", "subtitle": return .text
        case "image": return .image
        case "menu": return .menu
        case "other": return .other
        default: return .unknown
        }
    }

    private static func stringValue(_ value: Any?) -> String? {
        guard let value else { return nil }
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    private static func normalizedKey(_ key: String) -> String {
        key.lowercased().filter { $0 != "_" && $0 != " " && $0 != "-" }
    }

    private static func fieldMetadata(
        _ key: String,
        kind: MediaStreamKind
    ) -> (label: String, priority: Int?, group: String?) {
        let normalized = normalizedKey(key)
        let groups: [(String, [String])]
        switch kind {
        case .general:
            groups = [
                ("Overview", ["format", "formatcommercial", "formatprofile", "codecid", "filesize", "duration", "overallbitrate", "overallbitratemode", "framerate", "encodeddate", "taggeddate", "encodedapplication", "encodedlibrary", "writingapplication", "writinglibrary", "completename"]),
                ("File details", ["formatsettings", "isstreamable", "streamsize", "fileextension", "filename", "foldername", "filemodifieddate"])
            ]
        case .video:
            groups = [
                ("Format & Codec", ["format", "commercialname", "formatcommercial", "formatcommercialifany", "formatversion", "formatprofile", "formatlevel", "formatsettings", "codecid", "codec"]),
                ("Track identity & Language", ["id", "uniqueid", "title", "language", "default", "forced"]),
                ("Image geometry", ["width", "height", "storedwidth", "storedheight", "sampledwidth", "sampledheight", "displayaspectratio", "pixelaspectratio", "rotation"]),
                ("Frame rate & Scan", ["framerate", "frameratemode", "framerateoriginal", "framecount", "scantype", "scanorder", "standard"]),
                ("Color & HDR", ["colorspace", "chromasubsampling", "bitdepth", "colorrange", "colourrange", "colorprimaries", "transfercharacteristics", "matrixcoefficients", "hdrformat", "hdrformatcompatibility", "maxcll", "maxfall"]),
                ("Bitrate & Compression", ["bitrate", "bitratemode", "compressionmode", "streamsize"]),
                ("Duration, Delay & Encoding", ["duration", "delay", "timecodeoffirstframe", "timecodeoflastframe", "timecodefirstframe", "timecodelastframe", "timecodesource", "encodedapplication", "encodedlibrary", "encodedlibrarysettings", "encodeddate", "taggeddate"])
            ]
        case .audio:
            groups = [
                ("Format & Codec", ["format", "commercialname", "formatcommercial", "formatcommercialifany", "formatversion", "formatprofile", "codecid", "codec"]),
                ("Track identity & Language", ["id", "uniqueid", "title", "language", "default", "forced"]),
                ("Channels & Layout", ["channels", "channelpositions", "channellayout"]),
                ("Sampling & Bit depth", ["samplingrate", "samplesperframe", "bitdepth", "compressionmode"]),
                ("Bitrate & Compression", ["bitrate", "bitratemode", "streamsize"]),
                ("Duration, Delay & Encoding", ["duration", "delay", "delayrelative", "videosourcedelay", "encodedapplication", "encodedlibrary", "encodedlibrarysettings", "encodeddate", "taggeddate"])
            ]
        case .text:
            groups = [
                ("Format & Codec", ["format", "commercialname", "formatcommercial", "formatcommercialifany", "codecid", "codec"]),
                ("Language & Title", ["language", "title", "id", "uniqueid"]),
                ("Muxing & Flags", ["muxingmode", "default", "forced", "streamsize"])
            ]
        case .image:
            groups = [
                ("Format & Codec", ["format", "commercialname", "codecid"]),
                ("Image geometry", ["width", "height", "displayaspectratio", "pixelaspectratio"]),
                ("Color & Bit depth", ["colorspace", "chromasubsampling", "bitdepth", "colorprimaries", "transfercharacteristics", "matrixcoefficients"])
            ]
        case .menu:
            groups = [("Menu & Chapters", ["format", "list", "chapters"])]
        case .other:
            groups = [
                ("Timecode", ["format", "type", "timecodefirstframe", "timecodelastframe", "timecodedropframe", "timecodestripped", "framerate", "framecount"]),
                ("Track identity", ["id", "language"]),
                ("Timing", ["duration"])
            ]
        case .unknown:
            groups = []
        }

        for (groupIndex, group) in groups.enumerated() {
            if let fieldIndex = group.1.firstIndex(where: { normalizedKey($0) == normalized }) {
                return (
                    Self.fieldLabel(key),
                    groupIndex * 100 + fieldIndex,
                    group.0
                )
            }
        }
        return (Self.fieldLabel(key), nil, nil)
    }

    private static func fieldLabel(_ key: String) -> String {
        let labels: [String: String] = [
            "completename": "Complete name", "formatprofile": "Format profile",
            "commercialname": "Commercial name", "formatcommercial": "Commercial format",
            "formatcommercialifany": "Commercial name", "codecid": "Codec ID",
            "filesize": "File size", "overallbitrate": "Overall bit rate",
            "framerate": "Frame rate", "frameratemode": "Frame rate mode",
            "framerateoriginal": "Original frame rate", "framecount": "Frame count",
            "displayaspectratio": "Display aspect ratio", "pixelaspectratio": "Pixel aspect ratio",
            "storedwidth": "Stored width", "storedheight": "Stored height",
            "sampledwidth": "Sampled width", "sampledheight": "Sampled height",
            "bitrate": "Bit rate", "bitratemode": "Bit rate mode",
            "bitdepth": "Bit depth", "samplingrate": "Sampling rate",
            "channellayout": "Channel layout", "channelpositions": "Channel positions",
            "chromasubsampling": "Chroma subsampling", "colorspace": "Color space",
            "colorprimaries": "Color primaries", "transfercharacteristics": "Transfer characteristics",
            "matrixcoefficients": "Matrix coefficients", "hdrformat": "HDR format",
            "hdrformatcompatibility": "HDR format compatibility", "maxcll": "MaxCLL",
            "maxfall": "MaxFALL", "timecodeoffirstframe": "Time code of first frame",
            "timecodefirstframe": "Time code of first frame",
            "timecodeoflastframe": "Time code of last frame",
            "timecodelastframe": "Time code of last frame",
            "timecodedropframe": "Drop-frame timecode", "timecodestripped": "Timecode stripped",
            "timecodesource": "Time code source", "overallbitratemode": "Overall bit rate mode",
            "encodeddate": "Encoded date", "taggeddate": "Tagged date",
            "encodedapplication": "Encoded application",
            "writingapplication": "Writing application", "writinglibrary": "Writing library",
            "streamsize": "Stream size", "compressionmode": "Compression mode",
            "encodedlibrary": "Encoded library", "encodedlibrarysettings": "Encoded library settings",
            "muxingmode": "Muxing mode", "language": "Language", "title": "Title",
            "channels": "Channels", "delay": "Delay", "default": "Default",
            "forced": "Forced", "formatsettings": "Format settings",
            "isstreamable": "Streamable", "fileextension": "File extension",
            "filename": "File name", "foldername": "Folder name",
            "filemodifieddate": "File modified date", "scantype": "Scan type",
            "scanorder": "Scan order", "colorrange": "Color range",
            "colourrange": "Color range", "rotation": "Rotation",
            "uniqueid": "Unique ID", "id": "ID"
        ]
        return labels[normalizedKey(key)] ?? key
    }

    private static func displayValue(_ value: Any?) -> String? {
        guard let value, !(value is NSNull) else { return nil }
        if let string = value as? String { return string.isEmpty ? nil : string }
        if let number = value as? NSNumber { return number.stringValue }
        if JSONSerialization.isValidJSONObject(value),
           let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]),
           let string = String(data: data, encoding: .utf8) {
            return string
        }
        return String(describing: value)
    }
}

/// Prefers the full MediaInfoLib report when the CLI is present, then falls
/// back to AVFoundation for the small subset of formats it can inspect.
struct PreferredMediaInspector: MediaInspecting {
    private let mediaInfo = MediaInfoCLIInspector()
    private let fallback = AVFoundationInspector()

    var engineName: String { mediaInfo.engineName }

    func inspect(_ url: URL) async throws -> MediaInspection {
        do {
            return try await mediaInfo.inspect(url)
        } catch InspectorError.engineUnavailable {
            return try await fallback.inspect(url)
        }
    }
}


/// Thread-safe storage for concurrently drained Process output pipes.
private final class ProcessOutputCapture: @unchecked Sendable {
    private let readers = DispatchGroup()
    private let lock = NSLock()
    private var stdoutData = Data()
    private var stderrData = Data()

    func startReading(stdout: FileHandle, stderr: FileHandle) {
        readers.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let data = stdout.readDataToEndOfFile()
            self.lock.lock()
            self.stdoutData = data
            self.lock.unlock()
            self.readers.leave()
        }

        readers.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let data = stderr.readDataToEndOfFile()
            self.lock.lock()
            self.stderrData = data
            self.lock.unlock()
            self.readers.leave()
        }
    }

    func waitForCompletion() {
        readers.wait()
    }

    func data() -> (Data, Data) {
        lock.lock()
        defer { lock.unlock() }
        return (stdoutData, stderrData)
    }
}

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
        guard let tracks = media["track"] as? [[String: Any]], !tracks.isEmpty else {
            let mediaKeys = media.keys.sorted().joined(separator: ", ")
            throw InspectorError.invalidEngineOutput("The media object did not contain a non-empty track array. Media keys: \(mediaKeys).")
        }

        var streams: [MediaStream] = []
        for (index, track) in tracks.enumerated() {
            guard let type = track["@type"] as? String else { continue }
            let kind = Self.streamKind(for: type)
            let title = type == "General" ? "General" : "\(type) #\(Self.trackNumber(track, fallback: index))"
            let fields = track.keys
                .filter { !$0.hasPrefix("@") }
                .sorted()
                .compactMap { key -> MediaField? in
                    guard let value = Self.displayValue(track[key]) else { return nil }
                    return MediaField(name: Self.prettyName(key), value: value)
                }
            streams.append(MediaStream(kind: kind, title: title, fields: fields))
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
        case "video", "image": return .video
        case "audio": return .audio
        case "text", "subtitle": return .text
        default: return .other
        }
    }

    private static func trackNumber(_ track: [String: Any], fallback: Int) -> String {
        if let order = track["@typeorder"] as? String { return order }
        return String(fallback + 1)
    }

    private static func prettyName(_ key: String) -> String {
        key.replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)
            .capitalized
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

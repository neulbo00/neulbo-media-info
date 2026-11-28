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

        guard FileManager.default.isReadableFile(atPath: url.path) else {
            throw InspectorError.cannotReadFile
        }

        guard let executableURL = Self.executableURL() else {
            throw InspectorError.engineUnavailable
        }

        let output = try await Self.run(executableURL: executableURL, fileURL: url)
        guard let data = output.data(using: .utf8),
              let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let media = root["media"] as? [String: Any],
              let tracks = media["track"] as? [[String: Any]] else {
            throw InspectorError.invalidEngineOutput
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

        let fileSize = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init)
        let prettyJSON = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
        let rawMetadata = prettyJSON.flatMap { String(data: $0, encoding: .utf8) }
        return MediaInspection(
            url: url,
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
            process.executableURL = executableURL
            process.arguments = ["--Output=JSON", "--Full", "--Language=raw", fileURL.path]
            process.standardOutput = stdout
            process.standardError = FileHandle.nullDevice

            do {
                try process.run()
            } catch {
                throw InspectorError.engineLaunchFailed(error.localizedDescription)
            }

            let data = stdout.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                throw InspectorError.engineFailed(process.terminationStatus)
            }
            guard let text = String(data: data, encoding: .utf8) else {
                throw InspectorError.invalidEngineOutput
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

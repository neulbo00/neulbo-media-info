import Foundation

protocol MediaInspecting {
    var engineName: String { get }
    func inspect(_ url: URL) async throws -> MediaInspection
}

enum InspectorError: LocalizedError {
    case unsupportedByStarter(String)
    case cannotReadFile
    case engineUnavailable
    case engineLaunchFailed(String)
    case engineFailed(Int32)
    case invalidEngineOutput

    var errorDescription: String? {
        switch self {
        case .unsupportedByStarter(let ext):
            return "The fallback engine does not inspect .\(ext) files. Install or bundle MediaInfo to enable full format coverage."
        case .cannotReadFile:
            return "The selected file could not be read."
        case .engineUnavailable:
            return "MediaInfo is not installed or bundled with this app."
        case .engineLaunchFailed(let reason):
            return "MediaInfo could not be launched: \(reason)"
        case .engineFailed(let status):
            return "MediaInfo analysis failed (exit code \(status))."
        case .invalidEngineOutput:
            return "MediaInfo returned an unreadable JSON report."
        }
    }
}

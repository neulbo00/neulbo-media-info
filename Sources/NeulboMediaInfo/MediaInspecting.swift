import Foundation

protocol MediaInspecting {
    var engineName: String { get }
    func inspect(_ url: URL) async throws -> MediaInspection
}

enum InspectorError: LocalizedError {
    case unsupportedByStarter(String)
    case cannotReadFile

    var errorDescription: String? {
        switch self {
        case .unsupportedByStarter(let ext):
            return "The starter engine does not yet fully inspect .\(ext) files. MediaInfoLib integration is required for the planned full format coverage."
        case .cannotReadFile:
            return "The selected file could not be read."
        }
    }
}

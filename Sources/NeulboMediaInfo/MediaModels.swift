import Foundation

enum MediaStreamKind: String {
    case general = "GENERAL"
    case video = "VIDEO"
    case audio = "AUDIO"
    case text = "TEXT"
    case other = "OTHER"
}

struct MediaField: Identifiable {
    let id = UUID()
    let name: String
    let value: String
}

struct MediaStream: Identifiable {
    let id = UUID()
    let kind: MediaStreamKind
    let title: String
    let fields: [MediaField]
}

struct MediaInspection: Identifiable {
    let id = UUID()
    let url: URL
    let fileSize: Int64?
    let streams: [MediaStream]
    let engineName: String
    let warnings: [String]
    let isComplete: Bool
    let rawMetadata: String?
}

enum InspectionState {
    case idle
    case inspecting
    case complete(MediaInspection)
    case failed(String)
}

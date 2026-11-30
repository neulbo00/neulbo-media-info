import Foundation
import CoreFoundation

enum MediaStreamKind: String, CaseIterable {
    case general = "GENERAL"
    case video = "VIDEO"
    case audio = "AUDIO"
    case text = "TEXT"
    case image = "IMAGE"
    case menu = "MENU"
    case other = "OTHER"
    case unknown = "UNKNOWN"

    var displayOrder: Int {
        switch self {
        case .general: return 0
        case .video: return 1
        case .audio: return 2
        case .text: return 3
        case .image: return 4
        case .menu: return 5
        case .other: return 6
        case .unknown: return 7
        }
    }
}

/// A typed representation of a MediaInfo JSON value. The original JSON type is
/// retained; display formatting is deliberately separate from the stored value.
indirect enum MediaJSONValue: Equatable, Sendable {
    case string(String)
    case number(String)
    case boolean(Bool)
    case object([String: MediaJSONValue])
    case array([MediaJSONValue])
    case null

    init(any value: Any) {
        if value is NSNull {
            self = .null
        } else if let string = value as? String {
            self = .string(string)
        } else if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                self = .boolean(number.boolValue)
            } else {
                self = .number(number.stringValue)
            }
        } else if let array = value as? [Any] {
            self = .array(array.map(MediaJSONValue.init(any:)))
        } else if let object = value as? [String: Any] {
            self = .object(object.mapValues(MediaJSONValue.init(any:)))
        } else {
            self = .string(String(describing: value))
        }
    }

    var displayText: String {
        switch self {
        case .string(let value): return value
        case .number(let value): return value
        case .boolean(let value): return value ? "true" : "false"
        case .null: return "null"
        case .array, .object:
            guard let data = try? JSONSerialization.data(
                withJSONObject: foundationObject,
                options: [.prettyPrinted, .sortedKeys, .fragmentsAllowed]
            ), let text = String(data: data, encoding: .utf8) else {
                return String(describing: self)
            }
            return text
        }
    }

    var isDisplayable: Bool {
        switch self {
        case .null: return false
        case .string(let value): return !value.isEmpty
        case .array(let values): return !values.isEmpty
        case .object(let values): return !values.isEmpty
        case .number, .boolean: return true
        }
    }

    private var foundationObject: Any {
        switch self {
        case .string(let value): return value
        case .number(let value): return Decimal(string: value).map { NSDecimalNumber(decimal: $0) } ?? value
        case .boolean(let value): return value
        case .null: return NSNull()
        case .array(let values): return values.map(\.foundationObject)
        case .object(let values): return values.mapValues(\.foundationObject)
        }
    }
}

struct MediaField: Identifiable, Equatable, Sendable {
    var id: String { key }
    let key: String                    // Exact MediaInfo source key
    let label: String                 // Independent display label
    let rawValue: MediaJSONValue      // Original JSON value/type
    let priority: Int?                // nil means Additional information
    let group: String?                // Type-specific display subgroup

    var value: String { rawValue.displayText }
    var isDisplayable: Bool { rawValue.isDisplayable }

    init(key: String, label: String, rawValue: MediaJSONValue, priority: Int?, group: String?) {
        self.key = key
        self.label = label
        self.rawValue = rawValue
        self.priority = priority
        self.group = group
    }

    /// Compatibility initializer for the AVFoundation fallback inspector.
    init(name: String, value: String) {
        self.init(
            key: name,
            label: name,
            rawValue: .string(value),
            priority: 0,
            group: "Overview"
        )
    }
}

enum MediaFrameRateMode: Equatable, Sendable {
    case constant
    case variable
    case unknown

    static func classify(_ rawValue: String?) -> MediaFrameRateMode {
        guard let value = rawValue?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
              !value.isEmpty else {
            return .unknown
        }

        switch value {
        case "variable", "vfr":
            return .variable
        case "constant", "cfr":
            return .constant
        default:
            return .unknown
        }
    }
}

struct MediaStream: Identifiable, Equatable, Sendable {
    var id: String { "\(kind.rawValue)-\(sourceIndex)" }
    let kind: MediaStreamKind
    let originalType: String
    let title: String
    let sourceIndex: Int              // Original media.track array index
    let typeOrder: String?
    let fallbackOrder: Int
    let fields: [MediaField]

    /// Uses only MediaInfo's explicit FrameRate_Mode value. Missing or
    /// unrecognized values remain unknown; they are never inferred as CFR.
    var frameRateMode: MediaFrameRateMode {
        guard kind == .video else { return .unknown }
        let value = fields.first {
            $0.key.lowercased().filter { $0 != "_" && $0 != " " && $0 != "-" } == "frameratemode"
        }?.value
        return MediaFrameRateMode.classify(value)
    }

    var primaryFields: [MediaField] {
        fields.filter { $0.priority != nil && $0.isDisplayable }
    }
    var additionalFields: [MediaField] {
        fields.filter { $0.priority == nil && $0.isDisplayable }
    }
    init(
        kind: MediaStreamKind,
        originalType: String,
        title: String,
        sourceIndex: Int,
        typeOrder: String?,
        fallbackOrder: Int,
        fields: [MediaField]
    ) {
        self.kind = kind
        self.originalType = originalType
        self.title = title
        self.sourceIndex = sourceIndex
        self.typeOrder = typeOrder
        self.fallbackOrder = fallbackOrder
        self.fields = fields
    }

    /// Compatibility initializer for the AVFoundation fallback inspector.
    init(kind: MediaStreamKind, title: String, fields: [MediaField]) {
        self.init(
            kind: kind,
            originalType: kind.rawValue.capitalized,
            title: title,
            sourceIndex: 0,
            typeOrder: nil,
            fallbackOrder: 1,
            fields: fields
        )
    }

    var groupedPrimaryFields: [(title: String, fields: [MediaField])] {
        let visible = primaryFields
        var result: [(title: String, fields: [MediaField])] = []
        for field in visible {
            let title = field.group ?? "General"
            if let index = result.firstIndex(where: { $0.title == title }) {
                result[index].fields.append(field)
            } else {
                result.append((title, [field]))
            }
        }
        return result
    }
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

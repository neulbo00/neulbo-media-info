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

/// Converts a MediaInfo duration in milliseconds into HH;MM;SS;FF.
/// Drop-frame label skipping is applied only when MediaInfo explicitly reports it.
enum MediaTimecodeFormatter {
    static func format(
        durationMilliseconds: Double,
        frameRate: Double,
        frameCount: Double? = nil,
        dropFrame: Bool
    ) -> String? {
        guard durationMilliseconds.isFinite, durationMilliseconds >= 0,
              frameRate.isFinite, frameRate > 0 else {
            return nil
        }

        let nominalRate = Int(frameRate.rounded())
        guard nominalRate > 0, nominalRate <= 120 else { return nil }
        let exactFrames = frameCount ?? (durationMilliseconds / 1_000 * frameRate)
        guard exactFrames.isFinite, exactFrames >= 0,
              exactFrames < Double(Int64.max) / 2 else { return nil }
        let frameNumber = Int64(exactFrames.rounded())

        let dropCount: Int64
        if dropFrame && nominalRate == 30 && abs(frameRate - (30_000.0 / 1_001.0)) < 0.02 {
            dropCount = 2
        } else if dropFrame && nominalRate == 60 && abs(frameRate - (60_000.0 / 1_001.0)) < 0.02 {
            dropCount = 4
        } else {
            dropCount = 0
        }

        var displayedFrames = frameNumber
        if dropCount > 0 {
            let framesPerMinute = Int64(nominalRate) * 60 - dropCount
            let framesPerTenMinutes = Int64(nominalRate) * 600 - dropCount * 9
            let tenMinuteBlocks = frameNumber / framesPerTenMinutes
            let remainder = frameNumber % framesPerTenMinutes
            let additionalMinutes = max(Int64(0), (remainder - dropCount) / framesPerMinute)
            displayedFrames += dropCount * (tenMinuteBlocks * 9 + additionalMinutes)
        }

        let rate = Int64(nominalRate)
        let framesPerHour = rate * 3_600
        let framesPerMinute = rate * 60
        let hours = displayedFrames / framesPerHour
        let minutes = (displayedFrames % framesPerHour) / framesPerMinute
        let seconds = (displayedFrames % framesPerMinute) / rate
        let frames = displayedFrames % rate
        return String(format: "%02lld;%02lld;%02lld;%02lld", hours, minutes, seconds, frames)
    }
}

/// Adds explicit units to numeric MediaInfo fields without changing source data.
/// MediaInfo JSON reports byte counts in bytes, bit rates in bits/second,
/// durations and delays in milliseconds, and sampling rates in hertz.
private enum MediaValueFormatter {
    static func display(_ rawValue: MediaJSONValue, key: String) -> String {
        guard let number = numericValue(from: rawValue), number.isFinite else {
            return rawValue.displayText
        }

        switch normalizedKey(key) {
        case "filesize", "streamsize":
            guard abs(number) <= Double(Int64.max) else { return rawValue.displayText }
            return ByteCountFormatter.string(
                fromByteCount: Int64(number.rounded()),
                countStyle: .file
            )
        case "bitrate", "overallbitrate", "bitratenominal", "bitratemaximum", "bitrateminimum":
            return bitRate(number)
        case "duration":
            return duration(milliseconds: number)
        case "delay", "delayrelative", "videosourcedelay":
            return "\(compactNumber(number)) ms"
        case "samplingrate":
            return number >= 1_000
                ? "\(compactNumber(number / 1_000)) kHz"
                : "\(compactNumber(number)) Hz"
        case "framerate", "framerateoriginal", "framerateminimum", "frameratemaximum":
            return "\(compactNumber(number, maximumFractionDigits: 3)) fps"
        case "width", "height", "storedwidth", "storedheight", "sampledwidth", "sampledheight":
            return "\(compactNumber(number, maximumFractionDigits: 0)) px"
        case "bitdepth":
            return "\(compactNumber(number, maximumFractionDigits: 0))-bit"
        case "framecount":
            return "\(compactNumber(number, maximumFractionDigits: 0)) frames"
        case "channels":
            return "\(compactNumber(number, maximumFractionDigits: 0)) ch"
        case "samplesperframe":
            return "\(compactNumber(number, maximumFractionDigits: 0)) samples"
        case "rotation":
            return "\(compactNumber(number, maximumFractionDigits: 1))°"
        case "maxcll", "maxfall":
            return "\(compactNumber(number, maximumFractionDigits: 1)) cd/m²"
        default:
            return rawValue.displayText
        }
    }

    private static func numericValue(from value: MediaJSONValue) -> Double? {
        let text: String
        switch value {
        case .number(let number), .string(let number):
            text = number.trimmingCharacters(in: .whitespacesAndNewlines)
        default:
            return nil
        }
        return Double(text)
    }

    private static func normalizedKey(_ key: String) -> String {
        key.lowercased().filter { $0 != "_" && $0 != " " && $0 != "-" }
    }

    private static func bitRate(_ bitsPerSecond: Double) -> String {
        let magnitude = abs(bitsPerSecond)
        if magnitude >= 1_000_000_000 {
            return "\(compactNumber(bitsPerSecond / 1_000_000_000)) Gb/s"
        }
        if magnitude >= 1_000_000 {
            return "\(compactNumber(bitsPerSecond / 1_000_000)) Mb/s"
        }
        if magnitude >= 1_000 {
            return "\(compactNumber(bitsPerSecond / 1_000)) kb/s"
        }
        return "\(compactNumber(bitsPerSecond, maximumFractionDigits: 0)) bit/s"
    }

    private static func duration(milliseconds: Double) -> String {
        let totalSeconds = abs(milliseconds) / 1_000
        let sign = milliseconds < 0 ? "-" : ""
        if totalSeconds >= 3_600 {
            let hours = Int(totalSeconds / 3_600)
            let minutes = Int((totalSeconds - Double(hours * 3_600)) / 60)
            let seconds = totalSeconds - Double(hours * 3_600 + minutes * 60)
            return "\(sign)\(hours) h \(minutes) min \(compactNumber(seconds, maximumFractionDigits: 3)) s"
        }
        if totalSeconds >= 60 {
            let minutes = Int(totalSeconds / 60)
            let seconds = totalSeconds - Double(minutes * 60)
            return "\(sign)\(minutes) min \(compactNumber(seconds, maximumFractionDigits: 3)) s"
        }
        return "\(sign)\(compactNumber(totalSeconds, maximumFractionDigits: 3)) s"
    }

    private static func compactNumber(_ value: Double, maximumFractionDigits: Int = 2) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = maximumFractionDigits
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}

struct MediaField: Identifiable, Equatable, Sendable {
    var id: String { key }
    let key: String                    // Exact MediaInfo source key
    let label: String                 // Independent display label
    let rawValue: MediaJSONValue      // Original JSON value/type
    let priority: Int?                // nil means Additional information
    let group: String?                // Type-specific display subgroup

    /// Human-readable value for the report. The original typed value remains
    /// available as rawValue and is never rewritten in the raw MediaInfo JSON.
    var value: String { MediaValueFormatter.display(rawValue, key: key) }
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

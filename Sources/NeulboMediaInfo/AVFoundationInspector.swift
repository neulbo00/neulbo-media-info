import Foundation
import AVFoundation
import CoreMedia

struct AVFoundationInspector: MediaInspecting {
    let engineName = "AVFoundation (fallback)"

    func inspect(_ url: URL) async throws -> MediaInspection {
        let didStartAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let ext = url.pathExtension.lowercased()
        let supported = ["mov", "mp4", "m4v", "wav", "mp3"]
        guard supported.contains(ext) else {
            throw InspectorError.unsupportedByStarter(ext.isEmpty ? "unknown" : ext)
        }

        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        let asset = AVURLAsset(url: url)
        let duration = try? await asset.load(.duration)
        let tracks = (try? await asset.load(.tracks)) ?? []

        var streams: [MediaStream] = []
        var videoTrackCount = 0
        var audioTrackCount = 0
        for track in tracks {
            if let mediaType = try? await track.load(.mediaType) {
                if mediaType == .video { videoTrackCount += 1 }
                if mediaType == .audio { audioTrackCount += 1 }
            }
        }

        var generalFields = [
            MediaField(name: "Format", value: formatName(for: ext)),
            MediaField(name: "File name", value: url.lastPathComponent),
            MediaField(name: "File path", value: url.path),
            MediaField(name: "File size", value: Self.formatBytes(Int64(values.fileSize ?? 0)))
        ]

        if let duration, duration.isNumeric {
            generalFields.append(MediaField(
                name: "Duration",
                value: Self.formatDuration(CMTimeGetSeconds(duration))
            ))
        }
        generalFields.append(MediaField(name: "Video tracks", value: "\(tracks.filter { (try? $0.load(.mediaType)) == .video }.count)"))
        generalFields.append(MediaField(name: "Audio tracks", value: "\(tracks.filter { (try? $0.load(.mediaType)) == .audio }.count)"))
        streams.append(MediaStream(kind: .general, title: "General", fields: generalFields))

        for (index, track) in tracks.enumerated() {
            let mediaType = try? await track.load(.mediaType)
            let descriptions = (try? await track.load(.formatDescriptions)) ?? []

            if mediaType == .video {
                var fields: [MediaField] = []
                if let description = descriptions.first,
                   let videoDescription = description as? CMVideoFormatDescription {
                    let dimensions = CMVideoFormatDescriptionGetDimensions(videoDescription)
                    fields.append(MediaField(name: "Width", value: "\(dimensions.width) px"))
                    fields.append(MediaField(name: "Height", value: "\(dimensions.height) px"))

                    let subtype = CMFormatDescriptionGetMediaSubType(description)
                    let fourCC = Self.fourCC(subtype)
                    fields.append(MediaField(name: "Codec", value: Self.codecName(for: fourCC)))
                    fields.append(MediaField(name: "Codec FourCC", value: fourCC))
                } else if let description = descriptions.first {
                    fields.append(MediaField(
                        name: "Codec FourCC",
                        value: Self.fourCC(CMFormatDescriptionGetMediaSubType(description))
                    ))
                }

                if let rate = try? await track.load(.nominalFrameRate), rate > 0 {
                    fields.append(MediaField(name: "Nominal frame rate", value: String(format: "%.3f fps", rate)))
                }
                if let timeRange = try? await track.load(.timeRange),
                   timeRange.duration.isNumeric {
                    fields.append(MediaField(
                        name: "Track duration",
                        value: Self.formatDuration(CMTimeGetSeconds(timeRange.duration))
                    ))
                }
                streams.append(MediaStream(kind: .video, title: "Video #\(index + 1)", fields: fields))

            } else if mediaType == .audio {
                var fields: [MediaField] = []
                if let description = descriptions.first,
                   let audioDescription = description as? CMAudioFormatDescription,
                   let basic = CMAudioFormatDescriptionGetStreamBasicDescription(audioDescription) {
                    let sampleRate = basic.pointee.mSampleRate
                    let channels = basic.pointee.mChannelsPerFrame
                    let bits = basic.pointee.mBitsPerChannel
                    let codec = Self.fourCC(basic.pointee.mFormatID)

                    if sampleRate > 0 {
                        fields.append(MediaField(name: "Sample rate", value: String(format: "%.0f Hz", sampleRate)))
                    }
                    fields.append(MediaField(name: "Channels", value: Self.channelName(channels)))
                    if bits > 0 {
                        fields.append(MediaField(name: "Bits per channel", value: "\(bits) bit"))
                    }
                    fields.append(MediaField(name: "Codec", value: Self.codecName(for: codec)))
                    fields.append(MediaField(name: "Codec FourCC", value: codec))
                }
                streams.append(MediaStream(kind: .audio, title: "Audio #\(index + 1)", fields: fields))
            }
        }

        return MediaInspection(
            url: url,
            fileSize: values.fileSize.map(Int64.init),
            streams: streams,
            engineName: engineName,
            warnings: [
                "AVFoundation fallback only. This is not a complete MediaInfoLib report.",
                "MXF, MTS/M2TS, timecode metadata, field order, pixel aspect ratio and full color metadata require the MediaInfoLib engine."
            ],
            isComplete: false
        )
    }

    private static func formatName(for ext: String) -> String {
        switch ext {
        case "mov": return "QuickTime"
        case "mp4", "m4v": return "MPEG-4"
        case "wav": return "Wave"
        case "mp3": return "MPEG Audio"
        default: return ext.uppercased()
        }
    }

    private static func codecName(for fourCC: String) -> String {
        switch fourCC {
        case "apcs": return "Apple ProRes 422 LT"
        case "apco": return "Apple ProRes 422 Proxy"
        case "apcn": return "Apple ProRes 422"
        case "apch": return "Apple ProRes 422 HQ"
        case "ap4h": return "Apple ProRes 4444"
        case "ap4x": return "Apple ProRes 4444 XQ"
        case "in24": return "24-bit Integer PCM"
        case "lpcm": return "Linear PCM"
        case "mp4a": return "MPEG-4 Audio"
        case "avc1": return "H.264 / AVC"
        case "hvc1", "hev1": return "H.265 / HEVC"
        default: return fourCC
        }
    }

    private static func channelName(_ channels: UInt32) -> String {
        switch channels {
        case 1: return "Mono (1)"
        case 2: return "Stereo (2)"
        case 6: return "5.1 (6)"
        case 8: return "7.1 (8)"
        default: return "\(channels)"
        }
    }

    private static func fourCC(_ code: FourCharCode) -> String {
        let bytes = [
            UInt8((code >> 24) & 0xff), UInt8((code >> 16) & 0xff),
            UInt8((code >> 8) & 0xff), UInt8(code & 0xff)
        ]
        return String(bytes: bytes, encoding: .macOSRoman) ?? String(format: "0x%08X", code)
    }

    private static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private static func formatDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "Unknown" }
        let total = Int(seconds.rounded())
        return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }
}

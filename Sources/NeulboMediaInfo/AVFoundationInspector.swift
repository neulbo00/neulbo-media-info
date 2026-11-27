import Foundation
import AVFoundation
import CoreMedia

struct AVFoundationInspector: MediaInspecting {
    let engineName = "AVFoundation (starter)"

    func inspect(_ url: URL) async throws -> MediaInspection {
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
        var generalFields = [
            MediaField(name: "Format", value: ext.uppercased()),
            MediaField(name: "File name", value: url.lastPathComponent),
            MediaField(name: "File size", value: Self.formatBytes(Int64(values.fileSize ?? 0)))
        ]
        if let duration, duration.isNumeric {
            generalFields.append(MediaField(name: "Duration", value: Self.formatDuration(CMTimeGetSeconds(duration))))
        }
        streams.append(MediaStream(kind: .general, title: "General", fields: generalFields))

        for (index, track) in tracks.enumerated() {
            let mediaType = try? await track.load(.mediaType)
            let descriptions = (try? await track.load(.formatDescriptions)) ?? []
            if mediaType == .video {
                var fields: [MediaField] = []
                if let desc = descriptions.first {
                    let size = CMVideoFormatDescriptionGetDimensions(desc as! CMVideoFormatDescription)
                    fields.append(MediaField(name: "Width", value: "\(size.width) px"))
                    fields.append(MediaField(name: "Height", value: "\(size.height) px"))
                    let subtype = CMFormatDescriptionGetMediaSubType(desc)
                    fields.append(MediaField(name: "Codec FourCC", value: Self.fourCC(subtype)))
                }
                if let rate = try? await track.load(.nominalFrameRate), rate > 0 {
                    fields.append(MediaField(name: "Frame rate", value: String(format: "%.3f fps", rate)))
                }
                streams.append(MediaStream(kind: .video, title: "Video #\(index + 1)", fields: fields))
            } else if mediaType == .audio {
                var fields: [MediaField] = []
                if let desc = descriptions.first {
                    let basic = CMAudioFormatDescriptionGetStreamBasicDescription(desc as! CMAudioFormatDescription)
                    if let basic {
                        fields.append(MediaField(name: "Sample rate", value: String(format: "%.0f Hz", basic.pointee.mSampleRate)))
                        fields.append(MediaField(name: "Channels", value: "\(basic.pointee.mChannelsPerFrame)"))
                        fields.append(MediaField(name: "Bits per channel", value: "\(basic.pointee.mBitsPerChannel)"))
                        fields.append(MediaField(name: "Codec FourCC", value: Self.fourCC(basic.pointee.mFormatID)))
                    }
                }
                streams.append(MediaStream(kind: .audio, title: "Audio #\(index + 1)", fields: fields))
            }
        }

        return MediaInspection(
            url: url,
            fileSize: values.fileSize.map(Int64.init),
            streams: streams,
            engineName: engineName,
            warnings: ["Starter metadata only. Full stream-level metadata, MXF, MTS/M2TS, ProRes/DNx profile details, timecode and QC require MediaInfoLib integration."],
            isComplete: false
        )
    }

    private static func fourCC(_ code: FourCharCode) -> String {
        let chars = [
            UInt8((code >> 24) & 0xff), UInt8((code >> 16) & 0xff),
            UInt8((code >> 8) & 0xff), UInt8(code & 0xff)
        ]
        return String(bytes: chars, encoding: .macOSRoman) ?? String(format: "0x%08X", code)
    }

    private static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private static func formatDuration(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "Unknown" }
        let total = Int(seconds.rounded())
        return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }
}

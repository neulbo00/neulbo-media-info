import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var appState: MediaInfoAppState
    @State private var files: [URL] = []
    @State private var selectedURL: URL?
    @State private var inspection: MediaInspection?
    @State private var errorMessage: String?
    @State private var isInspecting = false
    @State private var isDropTargeted = false
    @State private var inspectionRequestID = UUID()
    @State private var showImporter = false

    private let inspector = PreferredMediaInspector()

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    private var buildVersion: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider().overlay(Color.white.opacity(0.08))
            detail
        }
        .background(Color(red: 0.055, green: 0.063, blue: 0.078))
        .preferredColorScheme(.dark)
        .onChange(of: selectedURL) { _, newValue in
            guard let newValue else { return }
            let requestID = UUID()
            inspectionRequestID = requestID
            inspection = nil
            errorMessage = nil
            Task { await inspect(newValue, requestID: requestID) }
        }
        .onChange(of: appState.incomingURLs) { _, urls in
            guard !urls.isEmpty else { return }
            addFiles(urls)
            appState.incomingURLs = []
        }
        .onAppear {
            if !appState.incomingURLs.isEmpty {
                addFiles(appState.incomingURLs)
                appState.incomingURLs = []
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): addFiles(urls)
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .alert("Analysis notice", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 4).fill(Color.red).frame(width: 5, height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("neulbo").font(.system(size: 18, weight: .bold, design: .rounded))
                    Text("MEDIA INFO").font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(2).foregroundStyle(.secondary)
                }
            }
            Button { showImporter = true } label: {
                Label("Add Media Files", systemImage: "plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.72, green: 0.12, blue: 0.16))

            Text("LIBRARY").font(.system(size: 10, weight: .bold)).tracking(1.6).foregroundStyle(.secondary)
            ScrollView {
                VStack(spacing: 5) {
                    ForEach(files, id: \.self) { url in
                        Button { selectedURL = url } label: {
                            HStack(spacing: 9) {
                                Image(systemName: icon(for: url)).foregroundStyle(Color.red.opacity(0.9))
                                Text(url.lastPathComponent).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .font(.system(size: 12))
                            .padding(9)
                            .background(selectedURL == url ? Color.white.opacity(0.09) : .clear, in: RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Spacer()
            VStack(alignment: .leading, spacing: 4) {
                Text("LOCAL ANALYSIS • OFFLINE FIRST").font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundStyle(.tertiary)
                Text("APP VERSION  \(appVersion)  ·  BUILD  \(buildVersion)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(18)
        .frame(width: 255)
        .background(Color.black.opacity(0.16))
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("MEDIA INSPECTOR").font(.system(size: 10, weight: .bold)).tracking(2).foregroundStyle(.secondary)
                    Text(selectedURL?.lastPathComponent ?? "Technical overview")
                        .font(.system(size: 23, weight: .semibold))
                        .lineLimit(1)
                        .textSelection(.enabled)
                }
                Spacer()
                if isInspecting { ProgressView().controlSize(.small) }
                Button { showImporter = true } label: { Image(systemName: "folder.badge.plus") }
                    .buttonStyle(.bordered)
                    .help("Add files")
            }

            if let inspection {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        fileOverview

                        ForEach(inspection.streams) { stream in
                            MediaStreamSection(stream: stream)
                        }

                        ForEach(inspection.warnings, id: \.self) { warning in
                            Label(warning, systemImage: "info.circle")
                                .font(.system(size: 11))
                                .foregroundStyle(.orange)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                        }

                        if let rawMetadata = inspection.rawMetadata {
                            DisclosureGroup {
                                ScrollView([.horizontal, .vertical]) {
                                    Text(rawMetadata)
                                        .font(.system(size: 11, design: .monospaced))
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(12)
                                }
                                .frame(maxHeight: 360)
                            } label: {
                                Text("RAW MEDIAINFO JSON")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .tracking(1)
                            }
                            .padding(14)
                            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 9))
                        }
                    }
                }
            } else {
                Spacer()
                VStack(spacing: 14) {
                    Image(systemName: "waveform.path").font(.system(size: 42, weight: .light)).foregroundStyle(Color.red.opacity(0.85))
                    Text("Drop media files to inspect").font(.system(size: 19, weight: .medium))
                    Text("MOV · MP4 · MXF · MTS · M2TS · WAV · MP3").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                    Button("Choose Files") { showImporter = true }.buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity)
                .padding(35)
                .background(isDropTargeted ? Color.red.opacity(0.08) : Color.white.opacity(0.025), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(isDropTargeted ? Color.red.opacity(0.6) : Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 1, dash: [6, 5])))
                Spacer()
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
            for provider in providers {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    DispatchQueue.main.async { addFiles([url]) }
                }
            }
            return true
        }
    }

    private var fileOverview: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("FILE OVERVIEW")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 10)], spacing: 10) {
                overviewMetric("ENGINE", value: inspection?.engineName ?? "Not reported")
                overviewMetric("FILE SIZE", value: fileSizeText)
                overviewMetric("CONTAINER", value: generalValue(for: ["Format_Commercial_IfAny", "Format_Commercial", "Format"]) ?? "Not reported")
                overviewMetric("VIDEO SIZE", value: videoSizeText)
                overviewMetric("VIDEO CODEC", value: videoCodecText)
                overviewMetric("AUDIO CODEC", value: audioCodecText)
                overviewMetric("AUDIO CHANNELS", value: audioChannelsText)
                overviewMetric("DURATION", value: durationTimecodeText)
                overviewMetric("OVERALL BIT RATE", value: generalValue(for: ["OverallBitRate"]) ?? "Not reported")
                overviewMetric("STREAM INVENTORY", value: streamInventoryText)
            }
        }
        .padding(15)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
    }

    private var fileSizeText: String {
        if let fileSize = inspection?.fileSize {
            return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
        }
        return generalValue(for: ["FileSize"]) ?? "Not reported"
    }

    private var streamInventoryText: String {
        guard let inspection else { return "Not reported" }
        let counts = MediaStreamKind.allCases
            .filter { $0 != .general }
            .compactMap { kind -> String? in
                let count = inspection.streams.filter { $0.kind == kind }.count
                guard count > 0 else { return nil }
                return "\(count) \(kind.rawValue.capitalized)"
            }
        return counts.isEmpty ? "No streams" : counts.joined(separator: " · ")
    }

    private func generalValue(for keys: [String]) -> String? {
        guard let general = inspection?.streams.first(where: { $0.kind == .general }) else {
            return nil
        }
        return streamField(in: general, keys: keys)?.value
    }

    private func streamField(in stream: MediaStream, keys: [String]) -> MediaField? {
        for key in keys {
            if let field = stream.fields.first(where: {
                normalizedKey($0.key) == normalizedKey(key)
            }), field.isDisplayable {
                return field
            }
        }
        return nil
    }

    private func normalizedKey(_ key: String) -> String {
        key.lowercased().filter { $0 != "_" && $0 != " " && $0 != "-" }
    }

    private var firstVideoStream: MediaStream? {
        inspection?.streams.first(where: { $0.kind == .video })
    }

    private var audioStreams: [MediaStream] {
        inspection?.streams.filter { $0.kind == .audio } ?? []
    }

    private func codecText(for stream: MediaStream) -> String? {
        if let commercial = streamField(in: stream, keys: [
            "Format_Commercial_IfAny", "Format_Commercial", "CommercialName"
        ]) {
            return commercial.value
        }
        let format = streamField(in: stream, keys: ["Format"])?.value
        let profile = streamField(in: stream, keys: ["Format_Profile"])?.value
        if let format, let profile, format.caseInsensitiveCompare(profile) != .orderedSame {
            return "\(format) (\(profile))"
        }
        return format ?? profile ?? streamField(in: stream, keys: ["CodecID"])?.value
    }

    private var videoSizeText: String {
        guard let stream = firstVideoStream,
              let width = streamField(in: stream, keys: ["Width"]),
              let height = streamField(in: stream, keys: ["Height"]) else {
            return "Not reported"
        }
        let widthText = dimensionNumber(width) ?? width.value
        let heightText = dimensionNumber(height) ?? height.value
        return "\(widthText) × \(heightText)"
    }

    private func numericValue(of field: MediaField) -> Double? {
        let text = field.rawValue.displayText
        if let number = Double(text) { return number }
        let prefix = String(text.prefix(while: { $0.isNumber || $0 == "." || $0 == "-" }))
        return Double(prefix)
    }

    private func dimensionNumber(_ field: MediaField) -> String? {
        guard let number = numericValue(of: field) else { return nil }
        return String(Int(number.rounded()))
    }

    private var videoCodecText: String {
        guard let stream = firstVideoStream else { return "Not reported" }
        return codecText(for: stream) ?? "Not reported"
    }

    private var audioCodecText: String {
        let values = audioStreams.enumerated().compactMap { index, stream -> String? in
            guard let codec = codecText(for: stream) else { return nil }
            return audioStreams.count > 1 ? "A\(index + 1): \(codec)" : codec
        }
        return values.isEmpty ? "Not reported" : values.joined(separator: " · ")
    }

    private var audioChannelsText: String {
        let values = audioStreams.enumerated().compactMap { index, stream -> String? in
            guard let channels = streamField(in: stream, keys: ["Channels"]) else { return nil }
            let value: String
            if let number = numericValue(of: channels) {
                value = "\(Int(number.rounded())) ch"
            } else {
                value = channels.value
            }
            return audioStreams.count > 1 ? "A\(index + 1): \(value)" : value
        }
        return values.isEmpty ? "Not reported" : values.joined(separator: " · ")
    }

    private var durationTimecodeText: String {
        guard let general = inspection?.streams.first(where: { $0.kind == .general }),
              let durationField = streamField(in: general, keys: ["Duration"]),
              let duration = numericValue(of: durationField),
              let frameRateField = firstVideoStream.flatMap({ streamField(in: $0, keys: ["FrameRate", "FrameRate_Original"]) })
                ?? inspection?.streams.first(where: { $0.kind == .general }).flatMap({ streamField(in: $0, keys: ["FrameRate"]) }),
              let frameRate = numericValue(of: frameRateField),
              let timecode = MediaTimecodeFormatter.format(
                durationMilliseconds: duration,
                frameRate: frameRate,
                frameCount: firstVideoStream.flatMap({ streamField(in: $0, keys: ["FrameCount"]) }).flatMap(numericValue),
                dropFrame: isDropFrame
              ) else {
            return "Not reported"
        }
        return timecode
    }

    private var isDropFrame: Bool {
        let dropFrameField = inspection?.streams
            .flatMap(\.fields)
            .first { normalizedKey($0.key) == "timecodedropframe" }
        guard let value = dropFrameField?.rawValue.displayText.lowercased() else { return false }
        return ["yes", "true", "1", "drop frame", "drop-frame"].contains(value)
    }

    private func overviewMetric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(1)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.16), in: RoundedRectangle(cornerRadius: 7))
    }

    private func addFiles(_ urls: [URL]) {
        let incomingFiles = urls.filter { $0.isFileURL && !$0.hasDirectoryPath }
        guard let firstIncomingFile = incomingFiles.first else { return }
        for url in incomingFiles where !files.contains(url) {
            files.append(url)
        }
        // A Finder Services request is a new selection. Always show its first file.
        selectedURL = firstIncomingFile
    }

    @MainActor
    private func inspect(_ url: URL, requestID: UUID) async {
        guard requestID == inspectionRequestID else { return }
        isInspecting = true
        defer {
            if requestID == inspectionRequestID { isInspecting = false }
        }
        do {
            let result = try await inspector.inspect(url)
            guard requestID == inspectionRequestID else { return }
            inspection = result
        } catch {
            guard requestID == inspectionRequestID else { return }
            inspection = nil
            errorMessage = error.localizedDescription
        }
    }

    private func icon(for url: URL) -> String {
        ["wav", "mp3"].contains(url.pathExtension.lowercased()) ? "waveform" : "film"
    }
}

/// One independently collapsible MediaInfo track. General starts expanded;
/// all other tracks remain compact until the user opens them.
private struct MediaStreamSection: View {
    let stream: MediaStream
    @State private var isExpanded: Bool
    @State private var isAdditionalExpanded = false

    init(stream: MediaStream) {
        self.stream = stream
        _isExpanded = State(initialValue: stream.kind == .general)
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 15) {
                ForEach(Array(stream.groupedPrimaryFields.enumerated()), id: \.offset) { item in
                    let group = item.element
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.title.uppercased())
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundStyle(.secondary)
                            .padding(.bottom, 5)
                        ForEach(group.fields) { field in
                            MediaFieldRow(field: field)
                        }
                    }
                }

                if !stream.additionalFields.isEmpty {
                    DisclosureGroup(isExpanded: $isAdditionalExpanded) {
                        VStack(spacing: 0) {
                            ForEach(stream.additionalFields) { field in
                                MediaFieldRow(field: field)
                            }
                        }
                        .padding(.top, 5)
                    } label: {
                        HStack {
                            Text("ADDITIONAL INFORMATION")
                            Spacer()
                            Text("\(stream.additionalFields.count) fields")
                                .foregroundStyle(.tertiary)
                        }
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(.top, 12)
        } label: {
            HStack(spacing: 10) {
                Text(stream.kind.rawValue)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1)
                    .foregroundStyle(Color.red)
                    .frame(width: 66, alignment: .leading)
                Text(stream.title)
                    .font(.system(size: 14, weight: .semibold))
                if stream.frameRateMode == .variable {
                    Label("VARIABLE FRAME RATE", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(0.5)
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.orange.opacity(0.12), in: Capsule())
                        .help("MediaInfo reports a variable frame rate for this video track.")
                }
                Spacer()
                Text("\(stream.fields.filter(\.isDisplayable).count) fields")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .tint(.secondary)
        .padding(15)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// Ordered two-column key/value rows. Long and structured values can be expanded
/// without losing the original value held by the model.
private struct MediaFieldRow: View {
    let field: MediaField
    @State private var isValueExpanded = false

    private var shouldCollapse: Bool {
        field.value.count > 260 || field.value.contains("\n")
            || field.value.hasPrefix("{") || field.value.hasPrefix("[")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 14) {
                Text(field.label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 178, alignment: .leading)
                    .textSelection(.enabled)
                Text(field.value)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .lineLimit(shouldCollapse && !isValueExpanded ? 3 : nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if shouldCollapse {
                Button(isValueExpanded ? "Show less" : "Show full value") {
                    isValueExpanded.toggle()
                }
                .font(.system(size: 9, weight: .medium))
                .buttonStyle(.plain)
                .foregroundStyle(Color.red.opacity(0.9))
                .padding(.leading, 192)
            }
        }
        .padding(.vertical, 7)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.white.opacity(0.055)).frame(height: 1)
        }
    }
}

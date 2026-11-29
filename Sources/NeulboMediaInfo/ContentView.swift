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

    private let inspector = PreferredMediaInspector()\n\n    private var appVersion: String {\n        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"\n    }\n\n    private var buildVersion: String {\n        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"\n    }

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
        .alert("Analysis notice", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @State private var showImporter = false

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
                        Button {
                            selectedURL = url
                        } label: {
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
                Text("APP VERSION  \\(appVersion)  ·  BUILD  \\(buildVersion)")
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
                    Text(selectedURL?.lastPathComponent ?? "Technical overview").font(.system(size: 23, weight: .semibold))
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
                        HStack {
                            metric("FILE SIZE", value: inspection.fileSize.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "Unknown")
                            metric("ENGINE", value: inspection.engineName)
                            metric("STREAMS", value: "\(inspection.streams.count)")
                        }
                        ForEach(inspection.streams) { stream in
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text(stream.kind.rawValue).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(Color.red)
                                    Text(stream.title).font(.system(size: 15, weight: .semibold))
                                }
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 12) {
                                    ForEach(stream.fields) { field in
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(field.name.uppercased()).font(.system(size: 9, weight: .semibold)).tracking(1).foregroundStyle(.secondary)
                                            Text(field.value).font(.system(size: 13, weight: .medium, design: .monospaced)).textSelection(.enabled)
                                        }
                                    }
                                }
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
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
                            DisclosureGroup("RAW MEDIAINFO JSON") {
                                ScrollView([.horizontal, .vertical]) {
                                    Text(rawMetadata)
                                        .font(.system(size: 11, design: .monospaced))
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(12)
                                }
                                .frame(maxHeight: 320)
                            }
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1)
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

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 9, weight: .bold)).tracking(1.2).foregroundStyle(.secondary)
            Text(value).font(.system(size: 13, weight: .medium, design: .monospaced)).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
    }

    private func addFiles(_ urls: [URL]) {
        let incomingFiles = urls.filter { $0.isFileURL && !$0.hasDirectoryPath }
        guard let firstIncomingFile = incomingFiles.first else { return }

        for url in incomingFiles where !files.contains(url) {
            files.append(url)
        }

        // A Finder Services request represents a new user selection. Always
        // switch the detail view to that request, even when another file is
        // already selected or the requested URL is already in the library.
        selectedURL = firstIncomingFile
    }

    @MainActor
    private func inspect(_ url: URL, requestID: UUID) async {
        guard requestID == inspectionRequestID else { return }
        isInspecting = true
        defer {
            if requestID == inspectionRequestID {
                isInspecting = false
            }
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

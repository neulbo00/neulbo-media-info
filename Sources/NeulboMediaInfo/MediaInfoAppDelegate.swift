import AppKit
import SwiftUI

@MainActor
final class MediaInfoAppState: ObservableObject {
    @Published var incomingURLs: [URL] = []

    func open(_ urls: [URL]) {
        let files = urls.filter { !$0.hasDirectoryPath }
        guard !files.isEmpty else { return }
        incomingURLs = files
    }
}

/// Receives Finder Services requests and ordinary file-open events.
@MainActor
final class MediaInfoAppDelegate: NSObject, NSApplicationDelegate {
    let appState = MediaInfoAppState()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Register this object as the provider for the NSServices entry in Info.plist.
        NSApp.servicesProvider = self
    }

    func application(_ application: NSApplication, openFiles filenames: [String]) {
        appState.open(filenames.map { URL(fileURLWithPath: $0) })
        presentMainWindowAfterStateUpdate()
        application.reply(toOpenOrPrint: .success)
    }

    @objc(analyzeService:userData:error:)
    func analyzeService(
        _ pasteboard: NSPasteboard,
        userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        var urls: [URL] = []

        if let paths = pasteboard.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String] {
            urls = paths.map { URL(fileURLWithPath: $0) }
        }

        if urls.isEmpty,
           let objects = pasteboard.readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
           ) as? [URL] {
            urls = objects
        }

        if urls.isEmpty,
           let value = pasteboard.string(forType: .string) {
            let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)

            if trimmedValue.hasPrefix("/") {
                // A raw POSIX path is not a URL string. Construct a file URL
                // directly so spaces and non-ASCII characters are preserved.
                urls = [URL(fileURLWithPath: trimmedValue)]
            } else if let url = URL(string: trimmedValue), url.isFileURL {
                // Finder may also provide a serialized file:// URL.
                urls = [url]
            }
        }

        guard !urls.isEmpty else {
            error.pointee = "No file paths were received from Finder" as NSString
            return
        }

        appState.open(urls)
        presentMainWindowAfterStateUpdate()
    }

    /// Let SwiftUI consume the incoming file request before bringing its window
    /// to the front. Finder Services can arrive during a cold launch, when the
    /// WindowGroup view and its key window are not ready yet.
    private func presentMainWindowAfterStateUpdate() {
        DispatchQueue.main.async { [weak self] in
            guard self != nil else { return }

            NSApp.unhide(nil)

            if let window = NSApp.windows.first(where: { $0.canBecomeKey }) {
                // Finder Services may invoke this app while Finder remains active.
                // Order the window above the active app before requesting activation.
                window.orderFrontRegardless()
                NSApp.activate()
                window.makeKeyAndOrderFront(nil)
            } else {
                NSApp.activate()
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows {
            sender.windows.first(where: { $0.canBecomeKey })?.makeKeyAndOrderFront(nil)
        }
        return true
    }
}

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
        NSApp.setServicesProvider(self)
    }

    func application(_ application: NSApplication, openFiles filenames: [String]) {
        appState.open(filenames.map { URL(fileURLWithPath: $0) })
        NSApp.activate(ignoringOtherApps: true)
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
           let value = pasteboard.string(forType: .string),
           let url = URL(string: value),
           url.isFileURL {
            urls = [url]
        }

        guard !urls.isEmpty else {
            error.pointee = "No file paths were received from Finder" as NSString
            return
        }

        appState.open(urls)
        NSApp.activate(ignoringOtherApps: true)
        NSApp.unhide(nil)
        NSApp.windows.first(where: { $0.canBecomeKey })?.makeKeyAndOrderFront(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows {
            sender.windows.first(where: { $0.canBecomeKey })?.makeKeyAndOrderFront(nil)
        }
        return true
    }
}

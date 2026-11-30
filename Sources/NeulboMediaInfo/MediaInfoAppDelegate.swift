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
    private var isWindowPresentationPending = false
    private var didOrderWindowToFrontWhileInactive = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // A Finder Services request can arrive before SwiftUI's WindowGroup
        // has created and shown its NSWindow. Wait for both app activation and
        // window visibility instead of assuming one main-queue turn is enough.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleApplicationDidBecomeActive(_:)),
            name: NSApplication.didBecomeActiveNotification,
            object: NSApp
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidUpdateWindows(_:)),
            name: NSApplication.didUpdateNotification,
            object: NSApp
        )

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

    /// Request activation, then present the actual SwiftUI window only after
    /// AppKit reports that the app is active and the window is visible.
    private func presentMainWindowAfterStateUpdate() {
        isWindowPresentationPending = true
        didOrderWindowToFrontWhileInactive = false
        NSApp.unhide(nil)
        NSApp.activate()

        // Also handle the case where activation/window visibility happened
        // before the corresponding notification observer could run.
        DispatchQueue.main.async { [weak self] in
            self?.presentPendingWindowIfReady()
        }
    }

    @objc private func handleApplicationDidBecomeActive(_ notification: Notification) {
        presentPendingWindowIfReady()
    }

    @objc private func applicationDidUpdateWindows(_ notification: Notification) {
        presentPendingWindowIfReady()
    }

    private func presentPendingWindowIfReady() {
        guard isWindowPresentationPending,
              let window = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeKey }) else {
            return
        }

        // Unlike makeKeyAndOrderFront, orderFrontRegardless can order a window
        // above other apps even while this app is not yet active. Once AppKit
        // activates this app, make it the key window as well.
        if !didOrderWindowToFrontWhileInactive {
            window.orderFrontRegardless()
            didOrderWindowToFrontWhileInactive = true
        }
        guard NSApp.isActive else { return }

        window.makeKeyAndOrderFront(nil)
        isWindowPresentationPending = false
        didOrderWindowToFrontWhileInactive = false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows {
            sender.windows.first(where: { $0.canBecomeKey })?.makeKeyAndOrderFront(nil)
        }
        return true
    }
}

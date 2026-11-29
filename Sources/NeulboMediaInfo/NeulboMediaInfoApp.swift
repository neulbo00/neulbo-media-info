import AppKit
import SwiftUI

@main
struct NeulboMediaInfoApp: App {
    @NSApplicationDelegateAdaptor(MediaInfoAppDelegate.self) private var appDelegate

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    private var buildVersion: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appDelegate.appState)
                .preferredColorScheme(.dark)
                .frame(minWidth: 920, minHeight: 620)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About neulbo MEDIA INFO") {
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .applicationName: "neulbo MEDIA INFO",
                        .applicationVersion: appVersion,
                        .version: "Build \(buildVersion)"
                    ])
                }
            }
        }
    }
}

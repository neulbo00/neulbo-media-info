import SwiftUI

@main
struct NeulboMediaInfoApp: App {
    @NSApplicationDelegateAdaptor(MediaInfoAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appDelegate.appState)
                .preferredColorScheme(.dark)
                .frame(minWidth: 920, minHeight: 620)
        }
        .windowStyle(.titleBar)
    }
}

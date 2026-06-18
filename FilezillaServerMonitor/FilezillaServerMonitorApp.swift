import SwiftUI

@main
struct FilezillaServerMonitorApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appDelegate.serviceManager)
        }
        .windowStyle(.titleBar)
        .windowResizability(.contentSize)
        .commands {
            // Remove standard New Window command — this app has exactly one window.
            CommandGroup(replacing: .newItem) {}
        }
    }
}

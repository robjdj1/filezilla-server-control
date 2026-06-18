import AppKit
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {

    var serviceManager = ServiceManager()
    var statusBarController: StatusBarController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // ── 1. One-time privilege setup ────────────────────────────────────
        // Blocks launch until setup is complete (or app exits on failure/cancel).
        PrivilegeManager.ensureSetup(in: NSApp.windows.first)

        // ── 3. Set up menu bar controller ─────────────────────────────────
        statusBarController = StatusBarController(serviceManager: serviceManager)
        statusBarController.show()   // always visible in menu bar

        // ── 4. Apply activation policy (menu-bar-only vs. regular) ────────
        let menuBarOnly = UserDefaults.standard.bool(forKey: "menuBarOnly")
        if menuBarOnly {
            NSApp.setActivationPolicy(.accessory)
        } else {
            NSApp.setActivationPolicy(.regular)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Clicking the Dock icon re-opens the main window.
        if !flag {
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // When menu-bar-only mode is on, closing the window should not quit the app.
        return !UserDefaults.standard.bool(forKey: "menuBarOnly")
    }
}

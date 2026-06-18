import AppKit
import Combine

/// Manages the optional menu bar (NSStatusItem) presence of the app.
class StatusBarController {

    private var statusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()
    private weak var serviceManager: ServiceManager?

    init(serviceManager: ServiceManager) {
        self.serviceManager = serviceManager
        subscribeToServiceUpdates()
    }

    // MARK: - Visibility

    var isVisible: Bool { statusItem != nil }

    func show() {
        guard statusItem == nil else { return }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.title = "FZ"
            button.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        }
        buildMenu()
        updateIcon()
    }

    func hide() {
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    // MARK: - Menu Construction

    private func buildMenu() {
        let menu = NSMenu()

        // Status label (not clickable)
        let statusItem = NSMenuItem(title: statusMenuTitle, action: nil, keyEquivalent: "")
        statusItem.isEnabled = false
        menu.addItem(statusItem)

        menu.addItem(.separator())

        // Start
        let startItem = NSMenuItem(title: "Start FileZilla Server",
                                   action: #selector(startService),
                                   keyEquivalent: "")
        startItem.target = self
        menu.addItem(startItem)

        // Stop
        let stopItem = NSMenuItem(title: "Stop FileZilla Server",
                                  action: #selector(stopService),
                                  keyEquivalent: "")
        stopItem.target = self
        menu.addItem(stopItem)

        menu.addItem(.separator())

        // Show Window
        let windowItem = NSMenuItem(title: "Show Window",
                                    action: #selector(showWindow),
                                    keyEquivalent: "")
        windowItem.target = self
        menu.addItem(windowItem)

        // Menu Bar App toggle
        let toggleItem = NSMenuItem(title: "Run as Menu Bar App",
                                    action: #selector(toggleMenuBarMode),
                                    keyEquivalent: "")
        toggleItem.target = self
        toggleItem.state = UserDefaults.standard.bool(forKey: "menuBarOnly") ? .on : .off
        menu.addItem(toggleItem)

        menu.addItem(.separator())

        // Quit
        let quitItem = NSMenuItem(title: "Quit",
                                  action: #selector(NSApplication.terminate(_:)),
                                  keyEquivalent: "q")
        menu.addItem(quitItem)

        self.statusItem?.menu = menu
    }

    // MARK: - Updates

    private func subscribeToServiceUpdates() {
        guard let sm = serviceManager else { return }

        sm.$isRunning
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateIcon()
                self?.buildMenu()
            }
            .store(in: &cancellables)

        sm.$isUnknown
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateIcon()
            }
            .store(in: &cancellables)
    }

    private func updateIcon() {
        guard let button = statusItem?.button else { return }
        guard let sm = serviceManager else { return }

        if sm.isUnknown {
            button.title = "FZ"
            button.contentTintColor = .secondaryLabelColor
        } else if sm.isRunning {
            button.title = "FZ ●"
            button.contentTintColor = NSColor.systemGreen
        } else {
            button.title = "FZ ●"
            button.contentTintColor = NSColor.systemRed
        }
    }

    private var statusMenuTitle: String {
        guard let sm = serviceManager else { return "Status: Unknown" }
        if sm.isUnknown { return "Status: Unknown" }
        return sm.isRunning ? "● Running" : "● Stopped"
    }

    // MARK: - Actions

    @objc private func startService() {
        serviceManager?.startService()
    }

    @objc private func stopService() {
        serviceManager?.stopService()
    }

    @objc private func showWindow() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.windows.first(where: { $0.isKind(of: NSWindow.self) })?.makeKeyAndOrderFront(nil)
    }

    @objc private func toggleMenuBarMode() {
        let current = UserDefaults.standard.bool(forKey: "menuBarOnly")
        let newValue = !current
        UserDefaults.standard.set(newValue, forKey: "menuBarOnly")

        if newValue {
            NSApp.setActivationPolicy(.accessory)
        } else {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
        }

        buildMenu() // Refresh checkmark state
    }
}

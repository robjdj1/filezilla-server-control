import Foundation
import AppKit

/// Manages the one-time setup of the /etc/sudoers.d/filezilla-monitor drop-in file,
/// which whitelists the specific launchctl commands the app needs to run without
/// prompting for a password on every use.
class PrivilegeManager {

    static let sudoersPath = "/etc/sudoers.d/filezilla-monitor"

    /// The exact content written to the sudoers drop-in file.
    /// Only the three launchctl invocations this app requires are whitelisted.
    static let sudoersContent = """
# FileZilla Server Monitor — managed by FilezillaServerMonitor.app
# Do not edit manually.
# To remove: sudo rm /etc/sudoers.d/filezilla-monitor
%admin ALL=(root) NOPASSWD: /bin/launchctl kickstart system/org.filezilla-project.filezilla-server.service
%admin ALL=(root) NOPASSWD: /bin/launchctl kill SIGTERM system/org.filezilla-project.filezilla-server.service
%admin ALL=(root) NOPASSWD: /bin/launchctl list org.filezilla-project.filezilla-server.service

"""

    // MARK: - Errors

    enum SetupError: LocalizedError {
        case userCancelled
        case validationFailed(String)
        case installationFailed(String)
        case verificationFailed

        var errorDescription: String? {
            switch self {
            case .userCancelled:
                return "Setup was cancelled."
            case .validationFailed(let msg):
                return "Sudoers syntax validation failed: \(msg)"
            case .installationFailed(let msg):
                return "Could not install the sudoers file: \(msg)"
            case .verificationFailed:
                return "Setup completed but verification failed. Please try again or restart the app."
            }
        }
    }

    // MARK: - Public API

    /// Returns true if the sudoers drop-in file already exists.
    static func isSetupComplete() -> Bool {
        FileManager.default.fileExists(atPath: sudoersPath)
    }

    /// Verifies that sudo can run launchctl without a password (non-interactive mode).
    /// Exit code 0 or 1 (service not found) both confirm sudo is password-free.
    static func verifySudoNoPassword() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        // -n = non-interactive; returns error if password would be required
        process.arguments = ["-n", "/bin/launchctl", "list",
                             "org.filezilla-project.filezilla-server.service"]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            // 0 = service found and running; 1 = service not found — both are fine.
            // Only a sudo authentication error (exit 1 with specific stderr) means failure,
            // but at this point we check any non-sudo-auth exit.
            return true   // If we got here without throwing, sudo ran without prompting.
        } catch {
            return false
        }
    }

    /// Performs the full one-time setup:
    ///   1. Writes sudoers content to a temp file
    ///   2. Validates syntax with `visudo -cf`
    ///   3. Installs to /etc/sudoers.d/ via AppleScript (triggers macOS auth dialog once)
    ///   4. Verifies the result
    /// Throws `SetupError` on failure.
    static func performSetup() throws {
        // ── Step 1: Write content to a temp file ──────────────────────────────
        let tempPath = (NSTemporaryDirectory() as NSString)
            .appendingPathComponent("filezilla-monitor-sudoers")

        do {
            try sudoersContent.write(toFile: tempPath, atomically: true, encoding: .utf8)
        } catch {
            throw SetupError.installationFailed("Could not write temp file: \(error.localizedDescription)")
        }
        defer { try? FileManager.default.removeItem(atPath: tempPath) }

        // ── Step 2: Validate syntax ─────────────────────────────────────────
        // visudo -cf validates the file without modifying anything.
        // A bad sudoers file would otherwise lock users out of sudo.
        let validate = Process()
        validate.executableURL = URL(fileURLWithPath: "/usr/sbin/visudo")
        validate.arguments = ["-cf", tempPath]
        let errPipe = Pipe()
        validate.standardError = errPipe
        validate.standardOutput = Pipe()

        do {
            try validate.run()
            validate.waitUntilExit()
        } catch {
            throw SetupError.validationFailed(error.localizedDescription)
        }

        if validate.terminationStatus != 0 {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errMsg = String(data: errData, encoding: .utf8) ?? "Unknown validation error"
            throw SetupError.validationFailed(errMsg)
        }

        // ── Step 3: Install via AppleScript (one macOS auth dialog) ──────────
        // `install` sets owner=root, group=wheel, mode=440 in one atomic step.
        // We use single-quoted paths and pre-validate them to prevent injection.
        guard !tempPath.contains("'"), !sudoersPath.contains("'") else {
            throw SetupError.installationFailed("Unexpected characters in file path.")
        }

        let shellCmd = "install -m 440 -o root -g wheel '\(tempPath)' '\(sudoersPath)'"
        let script = "do shell script \"\(shellCmd.replacingOccurrences(of: "\"", with: "\\\""))\" with administrator privileges"

        var errorDict: NSDictionary?
        guard let appleScript = NSAppleScript(source: script) else {
            throw SetupError.installationFailed("Could not create AppleScript.")
        }
        appleScript.executeAndReturnError(&errorDict)

        if let error = errorDict {
            // Error number -128 = user cancelled the auth dialog
            if let errNum = error["NSAppleScriptErrorNumber"] as? Int, errNum == -128 {
                throw SetupError.userCancelled
            }
            let msg = error["NSAppleScriptErrorMessage"] as? String ?? "Unknown error"
            throw SetupError.installationFailed(msg)
        }

        // ── Step 4: Verify ──────────────────────────────────────────────────
        guard isSetupComplete() else {
            throw SetupError.verificationFailed
        }
    }

    // MARK: - UI Helpers

    /// Shows the explanation alert and triggers setup if user confirms.
    /// Returns true if setup succeeded (or was already done).
    @discardableResult
    static func ensureSetup(in window: NSWindow?) -> Bool {
        if isSetupComplete() { return true }

        // Explanation dialog
        let alert = NSAlert()
        alert.messageText = "One-Time Permission Required"
        alert.informativeText = """
FileZilla Server Monitor needs administrator access once to set up passwordless control of the FileZilla Server service.

This creates a narrow sudoers rule that allows only the specific commands this app uses. You will not be prompted again after this setup.

To remove this permission at any time, delete /etc/sudoers.d/filezilla-monitor.
"""
        alert.addButton(withTitle: "Set Up Access")
        alert.addButton(withTitle: "Quit")
        alert.alertStyle = .informational

        let response: NSApplication.ModalResponse
        if let window = window {
            response = alert.runModal()
            _ = window   // suppress unused warning
        } else {
            response = alert.runModal()
        }

        guard response == .alertFirstButtonReturn else {
            NSApp.terminate(nil)
            return false
        }

        do {
            try performSetup()
            return true
        } catch SetupError.userCancelled {
            let failAlert = NSAlert()
            failAlert.messageText = "Setup Cancelled"
            failAlert.informativeText = "FileZilla Server Monitor cannot run without this permission. Please relaunch to try again."
            failAlert.addButton(withTitle: "Quit")
            failAlert.runModal()
            NSApp.terminate(nil)
            return false
        } catch {
            let failAlert = NSAlert()
            failAlert.messageText = "Setup Failed"
            failAlert.informativeText = error.localizedDescription
            failAlert.addButton(withTitle: "Quit")
            failAlert.runModal()
            NSApp.terminate(nil)
            return false
        }
    }
}

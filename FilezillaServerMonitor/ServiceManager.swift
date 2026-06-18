import Foundation
import Combine

class ServiceManager: ObservableObject {

    @Published var isRunning: Bool = false
    @Published var isUnknown: Bool = true
    @Published var lastChecked: Date? = nil
    @Published var isBusy: Bool = false

    private let serviceName = "org.filezilla-project.filezilla-server.service"
    private let serviceDomain = "system/org.filezilla-project.filezilla-server.service"
    private var timer: Timer?

    init() {
        startPolling()
    }

    deinit {
        timer?.invalidate()
    }

    // MARK: - Polling

    func startPolling() {
        checkStatus()
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.checkStatus()
        }
    }

    // MARK: - Service Control

    func startService() {
        setIsBusy(true)
        runSudoLaunchctl(arguments: ["kickstart", serviceDomain]) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self?.checkStatus()
                self?.setIsBusy(false)
            }
        }
    }

    func stopService() {
        setIsBusy(true)
        runSudoLaunchctl(arguments: ["kill", "SIGTERM", serviceDomain]) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self?.checkStatus()
                self?.setIsBusy(false)
            }
        }
    }

    // MARK: - Status

    func checkStatus() {
        DispatchQueue.global(qos: .background).async { [weak self] in
            guard let self = self else { return }

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
            process.arguments = ["-n", "/bin/launchctl", "list", self.serviceName]

            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = errPipe

            do {
                try process.run()
                process.waitUntilExit()

                let data = outPipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8) ?? ""

                // Exit 0 means the service label exists in launchd.
                // A running service will have a "PID" key with a non-zero value.
                let running = process.terminationStatus == 0 && self.hasPID(in: output)

                DispatchQueue.main.async {
                    self.isRunning = running
                    self.isUnknown = false
                    self.lastChecked = Date()
                }
            } catch {
                DispatchQueue.main.async {
                    self.isUnknown = true
                    self.lastChecked = Date()
                }
            }
        }
    }

    // MARK: - Private

    private func setIsBusy(_ busy: Bool) {
        DispatchQueue.main.async {
            self.isBusy = busy
        }
    }

    /// Parses `launchctl list <service>` output to determine whether a PID is present.
    /// Output example when running:
    ///   { "PID" = 1234; "Label" = "org.filezilla-project..."; }
    private func hasPID(in output: String) -> Bool {
        for line in output.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("\"PID\"") else { continue }
            // Line looks like: "PID" = 1234;
            let parts = trimmed.components(separatedBy: "=")
            guard parts.count >= 2 else { continue }
            let pidStr = parts[1]
                .trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: ";", with: "")
                .trimmingCharacters(in: .whitespaces)
            if let pid = Int(pidStr), pid > 0 {
                return true
            }
        }
        return false
    }

    private func runSudoLaunchctl(arguments: [String], completion: @escaping (Bool) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
            process.arguments = ["-n", "/bin/launchctl"] + arguments
            process.standardOutput = Pipe()
            process.standardError = Pipe()

            do {
                try process.run()
                process.waitUntilExit()
                completion(process.terminationStatus == 0)
            } catch {
                completion(false)
            }
        }
    }
}

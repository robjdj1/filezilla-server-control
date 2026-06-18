import SwiftUI

struct ContentView: View {

    @EnvironmentObject var serviceManager: ServiceManager

    var body: some View {
        VStack(spacing: 20) {

            // ── Title ──────────────────────────────────────────────────────
            Text("FileZilla Server Monitor")
                .font(.headline)

            Divider()

            // ── Status indicator ───────────────────────────────────────────
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 12, height: 12)
                Text(statusLabel)
                    .font(.system(.body, design: .default))
                    .foregroundColor(.primary)
            }

            // ── Buttons ────────────────────────────────────────────────────
            VStack(spacing: 10) {
                Button(action: { serviceManager.startService() }) {
                    Text("Start FileZilla Server")
                        .frame(maxWidth: .infinity)
                }
                .disabled(serviceManager.isRunning || serviceManager.isBusy)
                .controlSize(.large)

                Button(action: { serviceManager.stopService() }) {
                    Text("Stop FileZilla Server")
                        .frame(maxWidth: .infinity)
                }
                .disabled(!serviceManager.isRunning || serviceManager.isBusy)
                .controlSize(.large)
            }

            Divider()

            // ── Last checked ───────────────────────────────────────────────
            if let checked = serviceManager.lastChecked {
                Text("Last checked: \(checked, formatter: timeFormatter)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                Text("Checking status…")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(20)
        .frame(width: 300)
    }

    // MARK: - Helpers

    private var statusColor: Color {
        if serviceManager.isUnknown { return .gray }
        return serviceManager.isRunning ? .green : .red
    }

    private var statusLabel: String {
        if serviceManager.isUnknown { return "Unknown" }
        return serviceManager.isRunning ? "Running" : "Stopped"
    }
}

private let timeFormatter: DateFormatter = {
    let f = DateFormatter()
    f.timeStyle = .medium
    f.dateStyle = .none
    return f
}()

import AppKit
import QCYKit
import RCSP
import ServiceManagement
import SwiftUI

@main
struct QCYMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra("QCY-Mac", systemImage: "headphones") {
            MenuPanel(session: delegate.session)
        }
        .menuBarExtraStyle(.window)
    }


}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    let session = EarbudSession()
    func applicationDidFinishLaunching(_ notification: Notification) {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
    }
    @objc private func sleep() { session.sleep() }
    @objc private func wake() { session.wake() }
    func applicationWillTerminate(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        session.disconnect()
    }
}

private struct MenuPanel: View {
    @ObservedObject var session: EarbudSession
    @State private var preferences = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if preferences {
                HStack {
                    Button { preferences = false } label: { Image(systemName: "chevron.backward") }
                        .help("Back to earbuds").accessibilityLabel("Back to earbuds")
                    Text("Preferences").font(.headline)
                }
                LoginPreference()
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "headphones").font(.title2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("QCY MeloBuds N20 Pro").font(.headline)
                        HStack(spacing: 5) {
                            Circle().fill(session.state == .ready ? Color.green : Color.secondary).frame(width: 6, height: 6)
                            Text(session.state.rawValue).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    connectionButton
                }
                if session.state == .selecting {
                    ForEach(Array(session.candidates.enumerated()), id: \.element.id) { index, device in
                        Button { session.select(device) } label: {
                            Text("\(index + 1). \(device.name)  ·  \(device.signal) dBm").lineLimit(1)
                        }
                    }
                    if session.candidates.count > 1 {
                        Text("If unsure, move other pairs away and scan again.").font(.caption)
                    }
                }
                Divider()
                Text("Noise control").font(.subheadline.weight(.semibold))
                HStack(spacing: 6) {
                    ForEach([NoiseMode.normal, .anc, .transparency], id: \.self) { mode in
                        let active = session.confirmed == mode
                        Button { session.setMode(mode) } label: {
                            HStack(spacing: 4) {
                                if active { Image(systemName: "checkmark") }
                                Text(mode == .anc ? "ANC" : mode.rawValue.capitalized)
                            }.font(.callout).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(active ? Color.accentColor : nil)
                        .disabled(session.state != .ready || session.busy)
                        .accessibilityValue(active ? "Confirmed" : "")
                    }
                }
                if let pending = session.pending {
                    HStack {
                        ProgressView().controlSize(.small)
                        Text(session.acknowledged ? "Awaiting state confirmation" : "Requesting \(pending.rawValue)…")
                    }.font(.caption)
                }
                Divider()
                HStack {
                    Text("Battery · raw bytes")
                    Spacer()
                    Text(session.battery?.map { String(format: "%02X", $0) }.joined(separator: "  ") ?? "—  —  —")
                        .font(.system(.body, design: .monospaced))
                }
                Text("Hex, in wire order. Field meanings unverified.").font(.caption).foregroundStyle(.secondary)
                if let message = session.message {
                    Label(message, systemImage: "exclamationmark.circle").font(.caption).foregroundStyle(.primary)
                }
            }
            Divider()
            HStack {
                if !preferences {
                    Button("Preferences…") { preferences = true }
                }
                Button("About") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.orderFrontStandardAboutPanel(nil)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }.controlSize(.small)
        }
        .padding(16)
        .frame(width: 370)
    }

    @ViewBuilder private var connectionButton: some View {
        switch session.state {
        case .idle:
            Button("Connect") { session.connect() }
        case .backoff:
            Button("Retry now") { session.connect() }
            Button("Cancel") { session.disconnect() }
        case .ready:
            Button("Disconnect") { session.disconnect() }
        case .asleep:
            EmptyView()
        default:
            Button("Cancel") { session.disconnect() }
        }
    }
}

private struct LoginPreference: View {
    @State private var status = SMAppService.mainApp.status
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Launch at login", isOn: Binding(get: {
                status == .enabled || status == .requiresApproval
            }, set: { enabled in
                do {
                    if enabled { try SMAppService.mainApp.register() }
                    else { try SMAppService.mainApp.unregister() }
                    error = nil
                } catch let failure { error = failure.localizedDescription }
                status = SMAppService.mainApp.status
            }))
            if status == .requiresApproval {
                Button("Approve in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
            }
            if let error { Text(error).font(.caption) }
        }
        .onAppear { status = SMAppService.mainApp.status }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
    }
}

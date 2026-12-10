import AppKit
import QCYKit
import RCSP
import ServiceManagement
import SwiftUI

@main
struct QCYMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuPanel(session: delegate.session)
        } label: {
            MenuBarStatus(session: delegate.session)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuBarStatus: View {
    @ObservedObject var session: EarbudSession
    @AppStorage("menuBarBatteryDisplay") private var display = MenuBarBatteryDisplay.iconOnly.rawValue

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "waveform")
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 14, weight: .medium))
                .imageScale(.medium)
            if display == MenuBarBatteryDisplay.individualPercentages.rawValue,
               let text = BatteryValuePresentation.menuBar(session.battery, isFresh: batteryIsFresh) {
                Text(text).font(.system(.caption2, design: .rounded).monospacedDigit())
            }
        }
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        guard display == MenuBarBatteryDisplay.individualPercentages.rawValue else { return "QCY-Mac" }
        guard batteryIsFresh, let text = BatteryValuePresentation.menuBar(session.battery) else {
            return "QCY-Mac battery readings stale or unavailable, L dash, R dash"
        }
        return "QCY-Mac battery, \(text)"
    }

    private var batteryIsFresh: Bool {
        guard session.state == .ready, session.battery != nil, let updated = session.batteryUpdatedAt else { return false }
        return Date().timeIntervalSince(updated) <= 90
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var preferences = false
    @State private var isVisible = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if preferences {
                preferencesHeader
                LoginPreference()
                menuBarPreference
            } else {
                deviceHeader
                if session.state == .selecting {
                    candidateSelector
                }
                batterySection
                noiseSection
                if isANC {
                    sceneSelector
                    if let level = selectedLevel { strengthSelector(level: level) }
                }
                if let pending = session.pendingConfiguration {
                    Label(session.acknowledged ? "Waiting for earbud confirmation" : "Requesting \(pending.description)…", systemImage: "hourglass")
                        .font(.caption).foregroundStyle(.secondary)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                if let message = session.message {
                    Label(message, systemImage: "exclamationmark.circle")
                        .font(.caption).foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Connection message: \(message)")
                }
            }
            footer
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(width: 360)
        .modifier(PanelGlassSurface(reduceTransparency: reduceTransparency))
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: session.confirmedConfiguration)
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: session.state)
        .onAppear {
            guard !isVisible else { return }
            isVisible = true
            session.menuPanelDidOpen()
        }
        .onDisappear { isVisible = false }
    }

    private var deviceHeader: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text("MeloBuds N20 Pro")
                    .font(.system(.headline, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                HStack(spacing: 6) {
                    Circle().fill(statusColor).frame(width: 7, height: 7)
                    Text(session.state.rawValue)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Connection status: \(session.state.rawValue)")
            }
            Spacer(minLength: 8)
            connectionButton
                .controlSize(.regular)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .contain)
    }

    private var candidateSelector: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Choose earbuds")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(Array(session.candidates.enumerated()), id: \.element.id) { index, candidate in
                Button {
                    session.select(candidate)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "earbuds")
                            .foregroundStyle(.secondary)
                        Text(candidate.name)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 4)
                        if candidate.signal < 0 {
                            Text("\(candidate.signal) dBm")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Select earbuds: \(candidate.name)")
                .accessibilityHint("Connect to this nearby QCY device")
            }
            if session.candidates.count > 1 {
                Text("Choose the MeloBuds N20 Pro.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder private var batterySection: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                batteryTile(title: "Left", index: 0)
                batteryTile(title: "Right", index: 1)
            }
            if let batteryNotice {
                Text(batteryNotice)
                    .font(.caption2)
                    .foregroundStyle(session.battery == nil ? Color.secondary : Color.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func batteryTile(title: String, index: Int) -> some View {
        let raw = session.battery.flatMap { $0.indices.contains(index) ? $0[index] : nil }
        let isCurrent = session.state == .ready && !batteryIsStale
        let percentage = isCurrent ? raw.flatMap { $0 > 0 && $0 <= 100 ? $0 : nil } : nil
        let value: String = {
            guard session.state == .ready else { return "—" }
            guard !batteryIsStale else { return "—" }
            guard let raw else { return "—" }
            guard raw > 0, raw <= 100 else { return raw == 0 ? "0" : "\(raw) raw" }
            return "\(raw)"
        }()

        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(title).font(.subheadline.weight(.medium))
                Spacer(minLength: 2)
                Text(percentage == nil ? value : value + "%")
                    .font(.system(.title3, design: .rounded, weight: .semibold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Group {
                if let percentage {
                    ProgressView(value: Double(percentage), total: 100)
                        .tint(percentage <= 20 ? .red : .green)
                        .accessibilityLabel("\(title) earbud battery")
                        .accessibilityValue("\(percentage) percent")
                } else {
                    Capsule().fill(Color.primary.opacity(0.1)).frame(height: 7)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .modifier(CardGlassSurface(cornerRadius: 18, reduceTransparency: reduceTransparency))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityBatteryLabel(title: title, value: value, raw: raw, percentage: percentage))
    }

    private var batteryIsStale: Bool {
        guard let updated = session.batteryUpdatedAt else { return session.battery != nil }
        return Date().timeIntervalSince(updated) > 90
    }

    private var batteryNotice: String? {
        guard session.state == .ready else {
            return session.state == .idle ? "Connect to view battery" : nil
        }
        if batteryIsStale { return "Battery reading is stale" }
        if session.battery == nil { return session.busy ? "Reading battery…" : "Waiting for battery reading" }
        if session.battery?.prefix(2).contains(0) == true { return "A raw 0 may mean 0% or unavailable" }
        return nil
    }

    private func accessibilityBatteryLabel(title: String, value: String, raw: UInt8?, percentage: UInt8?) -> String {
        if let percentage { return "\(title) earbud, \(percentage) percent battery" }
        if batteryIsStale { return "\(title) earbud, last battery reading is stale" }
        if raw == 0 { return "\(title) earbud, raw value zero; zero percent or unavailable" }
        if let raw { return "\(title) earbud, unverified raw value \(raw)" }
        return "\(title) earbud battery unavailable"
    }

    private var noiseSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Noise control")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 2)
            glassContainer {
                HStack(spacing: 3) {
                    modeButton("Normal", symbol: "speaker.wave.2", active: isConfirmed(.normal)) {
                        session.setNoiseConfiguration(.normal)
                    }
                    modeButton("ANC", symbol: "waveform", active: isANC) {
                        session.activateANC()
                    }
                    modeButton("Transparency", symbol: "ear", active: isConfirmed(.transparency)) {
                        session.setNoiseConfiguration(.transparency)
                    }
                }
                .padding(5)
                .background(Color.primary.opacity(reduceTransparency ? 0.13 : 0.055), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    private func modeButton(_ title: String, symbol: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: active ? .semibold : .regular))
                    .frame(height: 19)
                    .foregroundStyle(active ? Color.white : Color.secondary)
                Text(title)
                    .font(.system(.subheadline, weight: active ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .modifier(SelectionGlassSurface(active: active, cornerRadius: 14, reduceTransparency: reduceTransparency))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(session.state != .ready || session.busy)
        .accessibilityValue(active ? "Confirmed" : "")
    }

    private var sceneSelector: some View {
        glassContainer {
            HStack(spacing: 3) {
                sceneButton("Adaptive", active: isAdaptive) { session.setNoiseConfiguration(.adaptive) }
                sceneButton("Noisy", active: isNoisy) {
                    session.setNoiseConfiguration(.noisy(session.lastConfirmedNoisyLevel ?? .one))
                }
                sceneButton("Commuting", active: isCommuting) {
                    session.setNoiseConfiguration(.commuting(session.lastConfirmedCommutingLevel ?? .one))
                }
            }
            .padding(4)
            .background(Color.primary.opacity(reduceTransparency ? 0.13 : 0.055), in: Capsule())
        }

    }

    private func sceneButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(.subheadline, weight: active ? .semibold : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, minHeight: 34)
                .modifier(SelectionGlassSurface(active: active, cornerRadius: 14, reduceTransparency: reduceTransparency))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(session.state != .ready || session.busy)
        .accessibilityValue(active ? "Confirmed" : "")
    }

    private func strengthSelector(level: NoiseLevel) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("ANC level")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            glassContainer {
                HStack(spacing: 3) {
                    ForEach(NoiseLevel.allCases, id: \.self) { candidate in
                        Button {
                            switch session.confirmedConfiguration {
                            case .known(.noisy): session.setNoiseConfiguration(.noisy(candidate))
                            case .known(.commuting): session.setNoiseConfiguration(.commuting(candidate))
                            default: break
                            }
                        } label: {
                            Text("\(candidate.rawValue)")
                                .font(.system(.subheadline, weight: candidate == level ? .semibold : .regular).monospacedDigit())
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .modifier(SelectionGlassSurface(active: candidate == level, cornerRadius: 13, reduceTransparency: reduceTransparency))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(session.state != .ready || session.busy)
                        .accessibilityLabel("ANC level \(candidate.rawValue)")
                        .accessibilityValue(candidate == level ? "Confirmed" : "")
                    }
                }
                .padding(4)
                .background(Color.primary.opacity(reduceTransparency ? 0.13 : 0.055), in: Capsule())
            }
        }
    }

    private var preferencesHeader: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().aspectRatio(contentMode: .fit)
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text("Settings").font(.headline)
            Spacer()
            Button { withAnimation(reduceMotion ? nil : .snappy(duration: 0.18)) { preferences = false } } label: {
                Image(systemName: "chevron.backward")
            }
            .help("Back to earbuds")
            .accessibilityLabel("Back to earbuds")
        }
    }

    private var menuBarPreference: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Menu bar battery").font(.subheadline.weight(.semibold))
            Picker("Display", selection: $menuBarBatteryDisplay) {
                ForEach(MenuBarBatteryDisplay.allCases) { option in
                    Text(option.title).tag(option.rawValue)
                }
            }
            Text("Raw 0 may mean 0% or unavailable; not yet resolved.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .modifier(CardGlassSurface(cornerRadius: 18, reduceTransparency: reduceTransparency))
    }

    @AppStorage("menuBarBatteryDisplay") private var menuBarBatteryDisplay = MenuBarBatteryDisplay.iconOnly.rawValue

    private var footer: some View {
        HStack(spacing: 0) {
            footerButton("Settings", symbol: "gearshape") {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { preferences = true }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            footerButton("Quit", symbol: "xmark") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
                .frame(maxWidth: .infinity)
            footerButton("About", symbol: "info.circle") {
                NSApp.activate(ignoringOtherApps: true)
                if let icon = NSApp.applicationIconImage {
                    NSApp.orderFrontStandardAboutPanel(options: [.applicationIcon: icon])
                } else {
                    NSApp.orderFrontStandardAboutPanel()
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.subheadline)
        .padding(.top, 7)
        .overlay(alignment: .top) { Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 0.5) }
    }

    private func footerButton(_ title: String, symbol: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol) }
                Text(title)
            }
            .foregroundStyle(.primary)
            .padding(4)
            .contentShape(Rectangle())
        }
        .buttonStyle(FooterStyle())
    }

    @ViewBuilder
    private func glassContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if #available(macOS 26.0, *), !reduceTransparency {
            GlassEffectContainer(spacing: 4, content: content)
        } else {
            content()
        }
    }

    private var statusColor: Color {
        switch session.state {
        case .ready: .green
        case .unavailable: .orange
        case .backoff: .yellow
        default: .secondary
        }
    }

    private var isANC: Bool {
        guard case .known(let configuration) = session.confirmedConfiguration else { return false }
        switch configuration {
        case .adaptive, .noisy, .commuting: return true
        default: return false
        }
    }

    private var isAdaptive: Bool { session.confirmedConfiguration == .known(.adaptive) }
    private var isNoisy: Bool { if case .known(.noisy) = session.confirmedConfiguration { return true }; return false }
    private var isCommuting: Bool { if case .known(.commuting) = session.confirmedConfiguration { return true }; return false }

    private var selectedLevel: NoiseLevel? {
        switch session.confirmedConfiguration {
        case .known(.noisy(let level)), .known(.commuting(let level)): level
        default: nil
        }
    }

    private func isConfirmed(_ configuration: NoiseConfiguration) -> Bool {
        session.confirmedConfiguration == .known(configuration)
    }

    @ViewBuilder private var connectionButton: some View {
        switch session.state {
        case .idle:
            Button("Connect") { session.connect() }
                .buttonStyle(.borderedProminent).controlSize(.regular)
        case .backoff:
            Button("Retry") { session.connect() }.buttonStyle(.bordered)
        case .ready:
            Button("Disconnect") { session.disconnect() }.buttonStyle(.bordered)
        case .asleep:
            EmptyView()
        case .scanning, .selecting, .connecting, .subscribing, .starting:
            Button("Cancel") { session.disconnect() }.buttonStyle(.bordered)
        case .unavailable:
            Button("Retry") { session.connect() }.buttonStyle(.bordered)
        }
    }
}

private struct FooterStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color.primary.opacity(configuration.isPressed ? 0.16 : hovering ? 0.08 : 0),
                        in: RoundedRectangle(cornerRadius: 5))
            .onHover { hovering = $0 }
    }
}

private struct PanelGlassSurface: ViewModifier {
    let reduceTransparency: Bool
    private let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *), !reduceTransparency {
            content
                .glassEffect(.regular, in: shape)
        } else {
            content
                .background(reduceTransparency ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor)) : AnyShapeStyle(.ultraThickMaterial), in: shape)
                .overlay(shape.stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
        }
    }
}

private struct CardGlassSurface: ViewModifier {
    let cornerRadius: CGFloat
    let reduceTransparency: Bool
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: cornerRadius, style: .continuous) }

    func body(content: Content) -> some View {
        content
            .background(reduceTransparency ? Color(nsColor: .windowBackgroundColor).opacity(0.98) : Color.primary.opacity(0.055), in: shape)
            .overlay(shape.stroke(Color.primary.opacity(0.08), lineWidth: 0.5))
    }
}

private struct SelectionGlassSurface: ViewModifier {
    let active: Bool
    let cornerRadius: CGFloat
    let reduceTransparency: Bool
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: cornerRadius, style: .continuous) }

    func body(content: Content) -> some View {
        if active {
            content
                .foregroundStyle(.white)
                .background {
                    let blue = Color(red: 0.025, green: 0.20, blue: 0.48)
                    let gradient = LinearGradient(colors: [blue, Color(red: 0.03, green: 0.29, blue: 0.62)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing)
                    shape.fill(gradient)
                }
                .overlay(shape.strokeBorder(LinearGradient(colors: [.cyan, .blue, .cyan],
                                                           startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
                .shadow(color: .blue.opacity(reduceTransparency ? 0 : 0.28), radius: 3)
        } else {
            content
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

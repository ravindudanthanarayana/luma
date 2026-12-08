import LumaKit
import SwiftUI

/// The menu bar panel: the Mac's state at a glance, and a quick review without opening the window.
struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(NavigationState.self) private var navigation
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @State private var lastResult: String?
    @State private var running = false

    var body: some View {
        @Bindable var settings = model.settings
        let scan = model.scan
        let status = SystemStatus.evaluate(scan)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                MemoryRing(memory: scan.memory, backgroundEstimate: scan.estimatedCandidateMemory, lineWidth: 6,
                           showsLabel: false)
                    .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.hasScanned ? status.headline : "Taking a look…")
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(Fmt.bytes(scan.memory.used)) of \(Fmt.bytes(scan.memory.total)) in use · pressure \(scan.memory.pressure.title.lowercased())")
                        .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer(minLength: 0)
            }

            if model.hasScanned {
                if scan.candidates.isEmpty {
                    Text("Nothing needs your attention right now.")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Running in the background").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        ForEach(scan.candidates.prefix(5)) { app in
                            HStack(spacing: 8) {
                                AppIconView(path: app.info.displayPath, size: 18)
                                Text(app.name).lineLimit(1)
                                Spacer()
                                Text(Fmt.bytes(app.memoryFootprint)).monospacedDigit().foregroundStyle(.secondary)
                            }
                            .font(.callout)
                            .opacity(app.preselected ? 1 : 0.55)
                            .help(app.backgroundKind?.reason ?? "")
                        }
                        if scan.candidates.count > 5 {
                            Text("and \(scan.candidates.count - 5) more").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }

            if let lastResult {
                Label(lastResult, systemImage: "checkmark.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            }

            GlassGroup {
                HStack(spacing: 8) {
                    Button {
                        quickReview()
                    } label: {
                        Label(settings.simulationMode ? "Quick Review (What If)" : "Quick Review",
                              systemImage: settings.simulationMode ? "flask" : "checklist")
                            .frame(maxWidth: .infinity)
                    }
                    .prominentGlassButton()
                    .tint(settings.simulationMode ? .indigo : .accentColor)
                    .disabled(running || scan.candidates.filter(\.preselected).isEmpty)
                    .help("Shows the apps first. Nothing closes until you confirm.")

                    Toggle(isOn: $settings.simulationMode) {
                        Image(systemName: "flask")
                    }
                    .toggleStyle(.button)
                    .help("What If: see what would happen without closing anything")
                }
                .controlSize(.large)
            }

            Divider()

            HStack {
                Button("Open Luma") {
                    navigation.selection = .overview
                    openWindow(id: AppEnvironment.mainWindowID)
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Settings…") {
                    openSettings()
                    NSApp.activate(ignoringOtherApps: true)
                }
                Button("Quit") { NSApp.terminate(nil) }
            }
            .buttonStyle(.borderless)
            .font(.callout)
        }
        .padding(16)
        .frame(width: 320)
        .animation(.smooth, value: lastResult)
        .onAppear {
            model.setViewer("menu", visible: true)
        }
        .onDisappear { model.setViewer("menu", visible: false) }
    }

    private func quickReview() {
        running = true
        lastResult = nil
        Task {
            let record = await model.quickPurge { apps, simulation in
                Alerts.confirmQuickPurge(apps, simulation: simulation)
            }
            if let record { lastResult = record.title }
            running = false
        }
    }
}

import LumaKit
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(NavigationState.self) private var navigation
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        @Bindable var navigation = navigation
        NavigationSplitView {
            List(selection: $navigation.selection) {
                ForEach(SidebarItem.allCases) { item in
                    Label(item.title, systemImage: item.symbol)
                        .badge(badge(for: item))
                        .tag(item)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 260)
            .safeAreaInset(edge: .bottom) { SidebarFooter().padding(12) }
        } detail: {
            detail
                .navigationTitle(navigation.selection.title)
                .navigationSubtitle(subtitle)
        }
        .toolbar { MainToolbar() }
        .sheet(isPresented: purgeSheetBinding) {
            PurgeFlowSheet()
                .environment(model)
        }
        .background(WindowVisibilityReader { visible in model.setViewer("window", visible: visible) })
        .onDisappear { model.setViewer("window", visible: false) }
        .onChange(of: model.settings.appearance) { _, value in Appearance.apply(value) }
        .task {
            if !model.hasScanned { await model.refresh() }
            // Launch arguments for UI testing and screenshots, e.g. `-uiSection background -uiOpenPurgeReview YES`.
            let defaults = UserDefaults.standard
            if let section = defaults.string(forKey: "uiSection"), let item = SidebarItem(rawValue: section) {
                navigation.selection = item
            }
            if defaults.bool(forKey: "uiOpenSettings") { openSettings() }
            if defaults.bool(forKey: "uiOpenPurgeReview") {
                await model.beginPurge()
                // Only ever auto-confirms a simulation, so a launch argument can never close an app.
                if defaults.bool(forKey: "uiConfirmSimulation"), model.review?.isSimulation == true {
                    await model.confirmPurge()
                }
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch navigation.selection {
        case .overview: OverviewView()
        case .background: BackgroundAppsView()
        case .protected: ProtectedAppsView()
        case .history: HistoryView()
        }
    }

    private var subtitle: String {
        model.settings.simulationMode ? "What If is on: nothing will be closed" : ""
    }

    private func badge(for item: SidebarItem) -> Int {
        guard model.hasScanned else { return 0 }
        switch item {
        case .background: return model.scan.candidates.count
        default: return 0
        }
    }

    private var purgeSheetBinding: Binding<Bool> {
        Binding(
            get: { (model.review?.origin == .dashboard) || model.report != nil },
            set: { presented in
                guard !presented else { return }
                if case .executing = model.phase { return }
                if model.report != nil { model.dismissReport() } else { model.cancelPurge() }
            })
    }
}

struct MainToolbar: ToolbarContent {
    @Environment(AppModel.self) private var model

    var body: some ToolbarContent {
        @Bindable var settings = model.settings
        ToolbarItemGroup(placement: .primaryAction) {
            Toggle(isOn: $settings.simulationMode) {
                Label("What If", systemImage: "flask")
            }
            .toggleStyle(.button)
            .help("What If: see what would happen without closing anything (⇧⌘W)")

            Button {
                Task { await model.rescan() }
            } label: {
                Label("Check Again", systemImage: "arrow.clockwise")
                    .modifier(SpinWhileActive(isActive: model.isRescanning))
            }
            .help("Check again (⌘R)")
            .disabled(model.isRescanning)

            PurgeButton(compact: true)
        }
    }
}

/// The main call to action. Opens the review; nothing closes until the user confirms there.
struct PurgeButton: View {
    @Environment(AppModel.self) private var model
    var compact = false

    var body: some View {
        Button {
            Task { await model.beginPurge() }
        } label: {
            Label(compact ? "Review" : "Review Background Apps",
                  systemImage: model.settings.simulationMode ? "flask" : "checklist")
                .padding(.horizontal, compact ? 2 : 10)
                .padding(.vertical, compact ? 0 : 4)
                .font(compact ? .body : .headline)
        }
        .prominentGlassButton()
        .tint(model.settings.simulationMode ? .indigo : .accentColor)
        .labelStyle(.titleAndIcon)
        .controlSize(compact ? .regular : .large)
        .disabled((model.phase != .idle && model.phase != .finished)
                  || (model.hasScanned && model.scan.candidates.isEmpty))
        .help(model.settings.simulationMode
              ? "Review background apps. What If is on, so nothing will be closed."
              : "See which background apps could be closed. Nothing closes until you confirm.")
    }
}

/// Brand and a quiet memory summary at the bottom of the sidebar.
struct SidebarFooter: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let memory = model.scan.memory
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 26, height: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(Brand.name).font(.callout.weight(.semibold))
                Text(model.hasScanned ? "\(Fmt.bytes(memory.available)) available" : Brand.tagline)
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
    }
}

/// Reports whether the hosting window is actually visible, so refreshing pauses when it's hidden,
/// minimised or fully covered (saving CPU and battery).
struct WindowVisibilityReader: NSViewRepresentable {
    let onChange: @MainActor (Bool) -> Void

    func makeNSView(context: Context) -> VisibilityView {
        let view = VisibilityView()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: VisibilityView, context: Context) {
        view.onChange = onChange
    }

    final class VisibilityView: NSView {
        var onChange: (@MainActor (Bool) -> Void)?
        private weak var observedWindow: NSWindow?
        private var lastReported: Bool?

        private static let windowNotifications: [Notification.Name] = [
            NSWindow.didChangeOcclusionStateNotification, NSWindow.didMiniaturizeNotification,
            NSWindow.didDeminiaturizeNotification, NSWindow.didBecomeKeyNotification, NSWindow.didChangeScreenNotification,
        ]
        private static let appNotifications: [Notification.Name] = [
            NSApplication.didHideNotification, NSApplication.didUnhideNotification,
        ]

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default
            center.removeObserver(self)
            observedWindow = window
            guard let window else { report(false); return }
            for name in Self.windowNotifications {
                center.addObserver(self, selector: #selector(stateChanged), name: name, object: window)
            }
            for name in Self.appNotifications {
                center.addObserver(self, selector: #selector(stateChanged), name: name, object: nil)
            }
            center.addObserver(self, selector: #selector(windowWillClose), name: NSWindow.willCloseNotification, object: window)
            stateChanged()
            // While a window is first being attached it isn't on screen yet, and nothing may notify us when it
            // appears. Check again shortly after.
            Task { @MainActor [weak self] in
                for delay in [100, 500, 1500] {
                    try? await Task.sleep(for: .milliseconds(delay))
                    self?.stateChanged()
                }
            }
        }

        /// Visible = on screen, not minimised, app not hidden, and not reported as fully covered.
        /// `occlusionState` is used only as a "fully covered" signal (no bits set): some macOS releases report
        /// visible windows with other bits than `.visible`, so requiring that exact bit would stop refreshing.
        static func isShowing(_ window: NSWindow) -> Bool {
            window.isVisible && !window.isMiniaturized && !NSApp.isHidden && window.occlusionState.rawValue != 0
        }

        @objc private func stateChanged() {
            guard let window = observedWindow else { return }
            report(Self.isShowing(window))
        }

        @objc private func windowWillClose() {
            report(false)
        }

        private func report(_ visible: Bool) {
            guard visible != lastReported else { return }
            lastReported = visible
            onChange?(visible)
        }
    }
}

/// Rotates the refresh symbol while scanning (macOS 15+); pulses it on macOS 14.
struct SpinWhileActive: ViewModifier {
    let isActive: Bool
    func body(content: Content) -> some View {
        if #available(macOS 15, *) {
            content.symbolEffect(.rotate, isActive: isActive)
        } else {
            content.symbolEffect(.pulse, isActive: isActive)
        }
    }
}

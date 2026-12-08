import AppKit
import LumaKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    @State private var whitelistSelection: WhitelistEntry.ID?
    @State private var loginItemEnabled = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?
    @State private var confirmingDeleteData = false

    var body: some View {
        TabView {
            general.tabItem { Label("General", systemImage: "gearshape") }
            reviewing.tabItem { Label("Reviewing", systemImage: "checklist") }
            alwaysProtect.tabItem { Label("Always Protect", systemImage: "lock") }
            privacy.tabItem { Label("Privacy", systemImage: "hand.raised") }
            about.tabItem { Label("About", systemImage: "info.circle") }
        }
        .scenePadding()
        .confirmationDialog("Delete history and reset settings?", isPresented: $confirmingDeleteData) {
            Button("Delete History and Reset", role: .destructive) { deleteData() }
        } message: {
            Text("Activity is deleted and settings return to their defaults. Your Always Protect list is kept; remove entries from it one by one if you want.")
        }
    }

    private var general: some View {
        @Bindable var settings = model.settings
        return Form {
            Picker("Appearance", selection: $settings.appearance) {
                ForEach(AppearancePreference.allCases) { Text($0.title).tag($0) }
            }
            Picker("Check for changes every", selection: $settings.refreshInterval) {
                Text("2 seconds").tag(2.0)
                Text("3 seconds").tag(3.0)
                Text("5 seconds").tag(5.0)
                Text("10 seconds").tag(10.0)
                Text("30 seconds").tag(30.0)
            }
            Toggle(isOn: $settings.showMenuBarExtra) {
                Text("Show Luma in the menu bar")
                Text("Your Mac's state at a glance and Quick Review. Closing the window keeps it available.")
            }
            Toggle("Show notifications", isOn: $settings.notificationsEnabled)
            Toggle(isOn: Binding(get: { loginItemEnabled }, set: setLoginItem)) {
                Text("Open at login")
                if let loginItemError { Text(loginItemError).foregroundStyle(.red) }
            }
        }
        .formStyle(.grouped)
    }

    private var reviewing: some View {
        @Bindable var settings = model.settings
        return Form {
            Section {
                Toggle(isOn: $settings.simulationMode) {
                    Text("What If")
                    Text("Reviewing and quitting only show what would happen. Nothing is closed.")
                }
                Toggle(isOn: $settings.preselectMenuBarApps) {
                    Text("Tick menu bar apps by default")
                    Text("macOS doesn't tell other apps which menu bar icon belongs to which app, so one of these may have an icon you use. You always see the list before anything closes.")
                }
                Toggle(isOn: $settings.quickPurgeConfirms) {
                    Text("Ask before Quick Review closes apps")
                    Text(settings.quickPurgeConfirms
                         ? "Quick Review in the menu bar lists the apps and waits for you to confirm."
                         : "Quick Review closes the apps ticked by default straight away. Protected apps are still never touched.")
                }
            }
            Section {
                Toggle(isOn: $settings.allowSIGTERMFallback) {
                    Text("Ask again if an app doesn't quit")
                    Text("Sends one standard termination request (SIGTERM). The app can still save and clean up. Apps are never force quit.")
                }
            } header: {
                Text("Advanced")
            }
        }
        .formStyle(.grouped)
    }

    private var alwaysProtect: some View {
        Form {
            Section {
                if model.whitelist.entries.isEmpty {
                    Text("Apps you add here are never closed, even when they run in the background.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.whitelist.entries) { entry in
                        HStack(spacing: 10) {
                            AppIconView(path: entry.path ?? appPath(for: entry.bundleID), size: 24)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.name)
                                Text(entry.bundleID ?? entry.path ?? "Matched by name")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Remove", systemImage: "minus.circle.fill") {
                                model.whitelist.remove(entry)
                                Task { await model.refresh() }
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .help("Stop always protecting \(entry.name)")
                        }
                    }
                }
                HStack {
                    Button("Add App…", systemImage: "plus") { chooseApps() }
                    Menu("Add Running App") {
                        let options = model.scan.apps
                            .filter { !$0.protectionReasons.contains(.whitelisted) && $0.info.pid != model.ownPID
                                && !$0.protectionReasons.contains(.macOS) && !$0.protectionReasons.contains(.systemManaged) }
                            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                        ForEach(options) { app in
                            Button(app.name) {
                                model.whitelist.add(app.info)
                                Task { await model.refresh() }
                            }
                        }
                    }
                    .fixedSize()
                }
                if let error = model.whitelist.lastError {
                    Text(error).foregroundStyle(.red).font(.callout)
                }
            } footer: {
                Text("Entries stay until you remove them.")
            }
        }
        .formStyle(.grouped)
    }

    private var privacy: some View {
        Form {
            LabeledContent("Permissions") {
                Text("None needed")
            }
            Text("Luma reads which apps are running, how much memory they use and whether they have a window on screen. These are public macOS features that need no Accessibility or Screen Recording permission. Window titles and contents are never read, and Luma only checks while its window or menu is open.")
                .font(.callout).foregroundStyle(.secondary)
            Text("Nothing is sent anywhere. There's no network access and no telemetry. Your Always Protect list and activity are two small files on this Mac.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Button("Show Data in Finder", systemImage: "folder") {
                    let url = AppStorageLocation.defaultDirectory
                    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
                Button("Delete Activity and Settings…", systemImage: "trash", role: .destructive) {
                    confirmingDeleteData = true
                }
            }
        }
        .formStyle(.grouped)
    }

    private var about: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            Text(Brand.name).font(.system(size: 26, weight: .semibold))
            Text(Brand.tagline).font(.title3).foregroundStyle(.secondary)
            Text("Version \(Bundle.main.versionString)")
                .font(.callout).foregroundStyle(.tertiary)
            Text("See what's running in the background, keep what matters, and close what you don't need, always with your say-so.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
                .padding(.top, 6)
            Spacer(minLength: 0)
            LabeledContent("Data folder", value: AppStorageLocation.defaultDirectory.path(percentEncoded: false)
                .replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func appPath(for bundleID: String?) -> String? {
        guard let bundleID else { return nil }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)?.path
    }

    private func chooseApps() {
        let panel = NSOpenPanel()
        panel.title = "Choose Apps to Always Protect"
        panel.prompt = "Always Protect"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK else { return }
        for url in panel.urls { model.whitelist.add(appAt: url) }
        Task { await model.refresh() }
    }

    private func setLoginItem(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginItemError = nil
        } catch {
            loginItemError = "Couldn't change this: \(error.localizedDescription). Move the app to Applications first."
        }
        loginItemEnabled = SMAppService.mainApp.status == .enabled
    }

    private func deleteData() {
        model.history.clear()
        if let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
        }
        let s = model.settings
        s.simulationMode = false
        s.preselectMenuBarApps = true
        s.quickPurgeConfirms = true
        s.allowSIGTERMFallback = false
        s.showMenuBarExtra = true
        s.notificationsEnabled = true
        s.showSystemProcesses = false
        s.refreshInterval = 5
        s.appearance = .dark
    }
}

extension Bundle {
    var versionString: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }
}

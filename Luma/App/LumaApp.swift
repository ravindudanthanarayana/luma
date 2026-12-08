import LumaKit
import SwiftUI

@main
enum Main {
    static func main() {
        // `--what-if` prints a simulation report in Terminal and exits.
        if CommandLine.arguments.contains("--what-if") {
            CommandLineReport.run(json: CommandLine.arguments.contains("--json"))
        }
        LumaApp.main()
    }
}

struct LumaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var environment = AppEnvironment.shared

    var body: some Scene {
        Window("Luma", id: AppEnvironment.mainWindowID) {
            RootView()
                .environment(environment.model)
                .environment(environment.navigation)
                .frame(minWidth: 860, minHeight: 560)
        }
        .defaultSize(width: 1080, height: 720)
        .windowToolbarStyle(.unified)
        .commands { AppCommands(environment: environment) }

        Settings {
            SettingsView()
                .environment(environment.model)
                .frame(width: 600, height: 500)
        }

        MenuBarExtra(isInserted: Binding(get: { environment.model.settings.showMenuBarExtra },
                                         set: { environment.model.settings.showMenuBarExtra = $0 })) {
            MenuBarView()
                .environment(environment.model)
                .environment(environment.navigation)
        } label: {
            Image(nsImage: Brand.menuBarImage)
                .accessibilityLabel(Brand.name)
        }
        .menuBarExtraStyle(.window)
    }
}

struct AppCommands: Commands {
    let environment: AppEnvironment
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Luma") {
                NSApp.orderFrontStandardAboutPanel(options: [
                    .credits: NSAttributedString(string: Brand.tagline, attributes: [
                        .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                        .foregroundColor: NSColor.secondaryLabelColor,
                    ]),
                ])
                NSApp.activate(ignoringOtherApps: true)
            }
        }
        CommandGroup(replacing: .newItem) {}
        CommandMenu("Review") {
            Button("Check Again") { Task { await environment.model.rescan() } }
                .keyboardShortcut("r")
            Button("Review Background Apps…") {
                openWindow(id: AppEnvironment.mainWindowID)
                Task { await environment.model.beginPurge() }
            }
            .keyboardShortcut(.delete, modifiers: [.command, .shift])
            Divider()
            Toggle("What If (Close Nothing)", isOn: Binding(get: { environment.model.settings.simulationMode },
                                                               set: { environment.model.settings.simulationMode = $0 }))
                .keyboardShortcut("w", modifiers: [.command, .shift])
        }
        CommandGroup(after: .sidebar) {
            ForEach(SidebarItem.allCases) { item in
                Button(item.title) {
                    openWindow(id: AppEnvironment.mainWindowID)
                    environment.navigation.selection = item
                }
                .keyboardShortcut(KeyEquivalent(Character("\(item.shortcut)")), modifiers: .command)
            }
            Divider()
        }
    }
}

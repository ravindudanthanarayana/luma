import LumaKit
import SwiftUI

/// Quit button for one background app, with a native confirmation dialog.
struct QuitButton: View {
    @Environment(AppModel.self) private var model
    let app: ClassifiedApp
    @Binding var confirming: Bool
    @State private var failure: ActivityAppResult?

    var body: some View {
        Button {
            confirming = true
        } label: {
            if model.quitting.contains(app.id) {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .symbolRenderingMode(.hierarchical)
            }
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .help(model.settings.simulationMode ? "What If: quit \(app.name)" : "Quit \(app.name)…")
        .accessibilityLabel("Quit \(app.name)")
        .disabled(!app.isCandidate || model.quitting.contains(app.id))
        .modifier(QuitConfirmation(model: model, apps: [app], isPresented: $confirming, failure: $failure))
    }
}

/// Shared confirmation for quitting one or more apps from the lists.
/// Takes the model explicitly: SwiftUI can evaluate modifiers placed after `.searchable` while hoisting the
/// search field into the split view, where environment objects aren't available yet.
struct QuitConfirmation: ViewModifier {
    let model: AppModel
    let apps: [ClassifiedApp]
    @Binding var isPresented: Bool
    @Binding var failure: ActivityAppResult?

    func body(content: Content) -> some View {
        let simulation = model.settings.simulationMode
        let title = apps.count == 1 ? "“\(apps[0].name)”" : "\(apps.count) apps"
        content
            .confirmationDialog(simulation ? "What would happen if \(title) quit?" : "Quit \(title)?",
                                isPresented: $isPresented, titleVisibility: .visible) {
                Button(simulation ? "Show What Would Happen" : "Quit", role: simulation ? nil : .destructive) {
                    Task {
                        for app in apps {
                            let record = await model.quit(app)
                            if let failed = record.apps.first(where: { $0.outcome == .failed || $0.outcome == .nowProtected }) {
                                failure = failed
                            }
                        }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(simulation
                     ? "What If is on, so nothing will be closed. The result is added to Activity History."
                     : "Each app is asked to quit normally; nothing is force quit. If an app has a menu bar icon, the icon disappears until you open the app again.")
            }
            .alert("Couldn't quit \(failure?.name ?? "the app")", isPresented: Binding(get: { failure != nil },
                                                                                       set: { if !$0 { failure = nil } })) {
                Button("OK") { failure = nil }
            } message: {
                Text(failure?.message ?? "")
            }
    }
}

/// Context menu items shared by every app list.
struct AppContextMenu: View {
    @Environment(AppModel.self) private var model
    let app: ClassifiedApp
    var onQuit: (() -> Void)?

    var body: some View {
        if app.isCandidate, let onQuit {
            Button(model.settings.simulationMode ? "Quit (What If)…" : "Quit…", systemImage: "xmark.circle") { onQuit() }
            Divider()
        }
        if model.whitelist.contains(app.info) {
            Button("Stop Always Protecting", systemImage: "star.slash") {
                model.whitelist.remove(matching: app.info)
                Task { await model.refresh() }
            }
        } else if app.info.pid != model.ownPID {
            Button("Always Protect", systemImage: "star") {
                model.whitelist.add(app.info)
                Task { await model.refresh() }
            }
        }
        Divider()
        Button("Show in Finder", systemImage: "folder") { FinderActions.reveal(app.info) }
            .disabled(app.info.displayPath == nil)
        if let id = app.info.bundleID {
            Button("Copy Bundle Identifier", systemImage: "doc.on.doc") { FinderActions.copy(id) }
        }
        Button("Copy Process ID", systemImage: "number") { FinderActions.copy(String(app.info.pid)) }
    }
}

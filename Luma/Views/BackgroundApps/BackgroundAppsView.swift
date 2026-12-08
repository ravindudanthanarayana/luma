import LumaKit
import SwiftUI

struct BackgroundAppsView: View {
    @Environment(AppModel.self) private var model
    @State private var selection = Set<pid_t>()
    @State private var sortOrder = [KeyPathComparator(\ClassifiedApp.memorySortKey, order: .reverse)]
    @State private var search = ""
    @State private var confirmingQuit = false
    @State private var quitTargets: [ClassifiedApp] = []
    @State private var failure: ActivityAppResult?
    /// PID and CPU are technical, so they start hidden; right-click the column header to show them.
    @State private var columns = TableColumnCustomization<ClassifiedApp>()

    private var rows: [ClassifiedApp] {
        let filtered = model.scan.candidates.filter { app in
            search.isEmpty || app.name.localizedCaseInsensitiveContains(search)
                || (app.info.bundleID?.localizedCaseInsensitiveContains(search) ?? false)
        }
        return filtered.sorted(using: sortOrder)
    }

    var body: some View {
        let rows = rows
        Group {
            if model.hasScanned && model.scan.candidates.isEmpty {
                EmptyState(title: "Nothing needs your attention right now.",
                           message: "Every running app is either in use or protected.")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                table(rows)
            }
        }
        .safeAreaInset(edge: .bottom) { selectionBar }
        .modifier(QuitConfirmation(model: model, apps: quitTargets, isPresented: $confirmingQuit, failure: $failure))
        .onChange(of: model.scan.candidates.map(\.id)) { _, ids in
            selection.formIntersection(Set(ids))
        }
        .searchable(text: $search, placement: .toolbar, prompt: "Search background apps")
    }

    private func table(_ rows: [ClassifiedApp]) -> some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder, columnCustomization: $columns) {
            TableColumn("Application", value: \.name) { app in
                HStack(spacing: 10) {
                    AppIconView(path: app.info.displayPath, size: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(app.name).lineLimit(1)
                        Text(app.info.bundleID ?? "No bundle identifier")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .padding(.vertical, 2)
            }
            .width(min: 220, ideal: 300)
            .customizationID("app")
            .disabledCustomizationBehavior(.visibility)

            TableColumn("Why It's Listed") { app in
                if let kind = app.backgroundKind {
                    Text(kind.reason)
                        .help(kind.detail)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .width(min: 150, ideal: 200)

            TableColumn("PID", value: \.pidValue) { app in
                Text(String(app.info.pid)).monospacedDigit().foregroundStyle(.secondary)
            }
            .width(min: 50, ideal: 64)
            .customizationID("pid")
            .defaultVisibility(.hidden)

            TableColumn("Memory", value: \.memorySortKey) { app in
                Text(Fmt.bytes(app.memoryFootprint)).monospacedDigit()
                    .help(app.helperProcessCount > 0 ? "Includes \(app.helperProcessCount) helper processes" : "")
            }
            .width(min: 70, ideal: 90)
            .customizationID("memory")

            TableColumn("CPU", value: \.cpuSortKey) { app in
                Text(Fmt.cpu(app.cpuPercent)).monospacedDigit().foregroundStyle(.secondary)
            }
            .width(min: 50, ideal: 60)
            .customizationID("cpu")
            .defaultVisibility(.hidden)

            TableColumn("Review") { app in
                Text(app.preselected ? "Suggested" : "Your call")
                    .foregroundStyle(app.preselected ? .primary : .secondary)
                    .help(app.preselected ? "Ticked by default when you review background apps"
                                          : "Listed when you review, but not ticked: it may have a menu bar icon you use")
            }
            .width(min: 80, ideal: 90)
            .customizationID("review")

            TableColumn("") { app in
                QuitRowButton(app: app) { quitTargets = [app]; confirmingQuit = true }
            }
            .width(28)
            .customizationID("quit")
            .disabledCustomizationBehavior(.visibility)
        }
        .contextMenu(forSelectionType: pid_t.self) { ids in
            let apps = model.scan.candidates.filter { ids.contains($0.id) }
            if apps.count == 1, let app = apps.first {
                AppContextMenu(app: app) { quitTargets = [app]; confirmingQuit = true }
            } else if !apps.isEmpty {
                Button("Quit \(apps.count) Apps…", systemImage: "xmark.circle") { quitTargets = apps; confirmingQuit = true }
                Button("Always Protect \(apps.count) Apps", systemImage: "star") {
                    apps.forEach { model.whitelist.add($0.info) }
                    Task { await model.refresh() }
                }
            }
        }
    }

    @ViewBuilder
    private var selectionBar: some View {
        let selected = model.scan.candidates.filter { selection.contains($0.id) }
        if !selected.isEmpty {
            GlassGroup {
                HStack(spacing: 12) {
                    Text("\(selected.count) selected · about \(Fmt.bytes(selected.reduce(0) { $0 + ($1.memoryFootprint ?? 0) }))")
                        .monospacedDigit()
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glassPill()
                    Button("Always Protect", systemImage: "star") {
                        selected.forEach { model.whitelist.add($0.info) }
                        selection.removeAll()
                        Task { await model.refresh() }
                    }
                    .glassButton()
                    Button(model.settings.simulationMode ? "Quit (What If)…" : "Quit…", systemImage: "xmark.circle") {
                        quitTargets = selected
                        confirmingQuit = true
                    }
                    .prominentGlassButton()
                    .tint(.red)
                }
                .controlSize(.large)
            }
            .padding(12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

private struct QuitRowButton: View {
    @Environment(AppModel.self) private var model
    let app: ClassifiedApp
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if model.quitting.contains(app.id) {
                ProgressView().controlSize(.mini)
            } else {
                Image(systemName: "xmark.circle.fill").symbolRenderingMode(.hierarchical)
            }
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .help(model.settings.simulationMode ? "What If: quit \(app.name)" : "Quit \(app.name)…")
        .accessibilityLabel("Quit \(app.name)")
    }
}

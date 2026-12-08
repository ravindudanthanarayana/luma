import LumaKit
import SwiftUI

struct ProtectedAppsView: View {
    @Environment(AppModel.self) private var model
    @State private var selection = Set<pid_t>()
    @State private var search = ""
    /// PID and CPU are technical, so they start hidden; right-click the column header to show them.
    @State private var columns = TableColumnCustomization<ClassifiedApp>()

    private var groups: [(ProtectionGroup, [ClassifiedApp])] {
        let visible = model.scan.protectedApps.filter { app in
            if !model.settings.showSystemProcesses, app.primaryReason?.group == .system { return false }
            return search.isEmpty || app.name.localizedCaseInsensitiveContains(search)
                || (app.info.bundleID?.localizedCaseInsensitiveContains(search) ?? false)
        }
        let grouped = Dictionary(grouping: visible) { $0.primaryReason?.group ?? .system }
        return grouped.keys.sorted().map { key in
            (key, grouped[key]!.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending })
        }
    }

    private var hiddenSystemCount: Int {
        model.scan.protectedApps.filter { $0.primaryReason?.group == .system }.count
    }

    var body: some View {
        @Bindable var settings = model.settings
        let groups = groups
        Table(of: ClassifiedApp.self, selection: $selection, columnCustomization: $columns) {
            TableColumn("Application") { app in
                HStack(spacing: 10) {
                    AppIconView(path: app.info.displayPath, size: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(app.name).lineLimit(1)
                        Text(app.info.bundleID ?? app.info.executablePath ?? "")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .padding(.vertical, 2)
            }
            .width(min: 220, ideal: 300)
            .customizationID("app")
            .disabledCustomizationBehavior(.visibility)

            TableColumn("Protected Because") { app in
                if let reason = app.primaryReason {
                    HStack(spacing: 6) {
                        Label(reason.title, systemImage: reason.symbol)
                        if app.protectionReasons.count > 1 {
                            Text("+\(app.protectionReasons.count - 1)")
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(.quaternary, in: Capsule())
                        }
                    }
                    .help(app.protectionReasons.map(\.title).joined(separator: "\n"))
                }
            }
            .width(min: 200, ideal: 260)
            .customizationID("reason")

            TableColumn("PID") { app in
                Text(String(app.info.pid)).monospacedDigit().foregroundStyle(.secondary)
            }
            .width(min: 50, ideal: 64)
            .customizationID("pid")
            .defaultVisibility(.hidden)

            TableColumn("Memory") { app in
                Text(Fmt.bytes(app.memoryFootprint)).monospacedDigit()
            }
            .width(min: 70, ideal: 90)
            .customizationID("memory")

            TableColumn("CPU") { app in
                Text(Fmt.cpu(app.cpuPercent)).monospacedDigit().foregroundStyle(.secondary)
            }
            .width(min: 50, ideal: 60)
            .customizationID("cpu")
            .defaultVisibility(.hidden)
        } rows: {
            ForEach(groups, id: \.0) { group, apps in
                Section("\(group.title) (\(apps.count))") {
                    ForEach(apps) { TableRow($0) }
                }
            }
        }
        .contextMenu(forSelectionType: pid_t.self) { ids in
            if ids.count == 1, let app = model.scan.protectedApps.first(where: { ids.contains($0.id) }) {
                AppContextMenu(app: app, onQuit: nil)
            }
        }
        .searchable(text: $search, placement: .toolbar, prompt: "Search protected apps")
        .safeAreaInset(edge: .bottom) {
            HStack {
                Toggle("Show \(hiddenSystemCount) macOS processes", isOn: $settings.showSystemProcesses)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Spacer()
                Text("Luma never closes protected apps.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }
}

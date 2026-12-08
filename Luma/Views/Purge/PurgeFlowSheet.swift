import LumaKit
import SwiftUI

/// Review → closing → summary, in one sheet.
struct PurgeFlowSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if let report = model.report {
                PurgeReportView(record: report)
                    .transition(.blurReplace)
            } else if case .executing(let completed, let total) = model.phase {
                PurgeProgressView(completed: completed, total: total, simulation: model.review?.isSimulation ?? false)
                    .transition(.blurReplace)
            } else if let review = model.review {
                PurgeReviewView(review: review)
                    .transition(.blurReplace)
            }
        }
        .frame(width: 600, height: 560)
        .animation(.smooth(duration: 0.35), value: model.phase)
        .interactiveDismissDisabled(isExecuting)
    }

    private var isExecuting: Bool {
        if case .executing = model.phase { return true }
        return false
    }
}

private struct PurgeReviewView: View {
    @Environment(AppModel.self) private var model
    let review: PurgeReview

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if review.candidates.isEmpty {
                EmptyState(title: "Nothing needs your attention right now.",
                           message: "Every running app is in use or protected.")
                    .frame(maxHeight: .infinity)
            } else {
                list
            }
            Divider()
            footer
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: review.isSimulation ? "flask" : "checklist")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(review.isSimulation ? Color.indigo : Color.accentColor)
                .frame(width: 44, height: 44)
                .background((review.isSimulation ? Color.indigo : Color.accentColor).opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.title2.weight(.semibold))
                Text(review.isSimulation
                     ? "What If is on, so nothing will be closed. You'll see what would have happened."
                     : "None of these has a window open or a Dock icon. Untick anything you want to keep. Each app you leave ticked is asked to quit normally, so it can save first. Nothing is force quit.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var title: String {
        let n = review.candidates.count
        if n == 0 { return "Nothing needs your attention" }
        return review.isSimulation ? "What would happen?" : "Review \(n) background \(n == 1 ? "app" : "apps")"
    }

    private var list: some View {
        let agents = review.candidates.filter { $0.backgroundKind == .backgroundAgent }
        let menuBar = review.candidates.filter { $0.backgroundKind == .menuBarOrAgent }
        return List {
            if !agents.isEmpty {
                Section {
                    ForEach(agents) { ReviewRow(app: $0, selected: review.selection.contains($0.id)) }
                } header: {
                    SectionHeader(title: "Background helpers", detail: BackgroundKind.backgroundAgent.shortDetail,
                                  apps: agents, review: review)
                }
            }
            if !menuBar.isEmpty {
                Section {
                    ForEach(menuBar) { ReviewRow(app: $0, selected: review.selection.contains($0.id)) }
                } header: {
                    SectionHeader(title: "Menu bar and agent apps", detail: BackgroundKind.menuBarOrAgent.shortDetail,
                                  apps: menuBar, review: review)
                }
            }
        }
        .listStyle(.inset)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                let count = review.selection.count
                Text("\(count) selected").font(.headline).contentTransition(.numericText())
                Text("Using about \(Fmt.bytes(review.selectedFootprint)) right now (an estimate)")
                    .font(.callout).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer()
            Button("Cancel", role: .cancel) { model.cancelPurge() }
                .keyboardShortcut(.cancelAction)
                .controlSize(.large)
            Button {
                Task { await model.confirmPurge() }
            } label: {
                Text(confirmTitle).padding(.horizontal, 6)
            }
            .keyboardShortcut(.defaultAction)
            .prominentGlassButton()
            .tint(review.isSimulation ? .indigo : .red)
            .controlSize(.large)
            .disabled(review.selection.isEmpty)
        }
        .padding(16)
    }

    private var confirmTitle: String {
        let n = review.selection.count
        return review.isSimulation ? "Show What Would Happen" : "Close \(n) \(n == 1 ? "App" : "Apps")"
    }
}

private struct SectionHeader: View {
    @Environment(AppModel.self) private var model
    let title: String
    let detail: String
    let apps: [ClassifiedApp]
    let review: PurgeReview

    var body: some View {
        let ids = Set(apps.map(\.id))
        let allOn = ids.isSubset(of: review.selection)
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Button(allOn ? "Untick All" : "Tick All") {
                    model.setSelection(allOn ? review.selection.subtracting(ids) : review.selection.union(ids))
                }
                .buttonStyle(.link)
                .font(.callout)
            }
            Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .padding(.vertical, 4)
    }
}

private struct ReviewRow: View {
    @Environment(AppModel.self) private var model
    let app: ClassifiedApp
    let selected: Bool

    var body: some View {
        Toggle(isOn: Binding(get: { selected }, set: { _ in model.toggleSelection(app.id) })) {
            HStack(spacing: 10) {
                AppIconView(path: app.info.displayPath, size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(app.name).lineLimit(1)
                    Text(app.backgroundKind?.reason ?? "No window or Dock icon")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Text(Fmt.bytes(app.memoryFootprint)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.checkbox)
        .padding(.vertical, 2)
        .help(details)
    }

    /// Technical details on hover, for people who want them.
    private var details: String {
        var lines = [app.backgroundKind?.detail ?? ""]
        if let id = app.info.bundleID { lines.append("Bundle ID: \(id)") }
        lines.append("Process ID: \(app.info.pid)")
        if app.helperProcessCount > 0 { lines.append("Includes \(app.helperProcessCount) helper process(es)") }
        if let path = app.info.displayPath { lines.append(path) }
        return lines.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

private struct PurgeProgressView: View {
    let completed: Int
    let total: Int
    let simulation: Bool

    var body: some View {
        VStack(spacing: 18) {
            ProgressView(value: Double(completed), total: Double(max(total, 1)))
                .progressViewStyle(.circular)
                .controlSize(.large)
            Text(simulation ? "Working out what would happen…" : "Asking apps to quit…")
                .font(.title3.weight(.semibold))
            Text("\(completed) of \(total) done")
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText())
            Text("Each app gets a few seconds to save and quit on its own.")
                .font(.callout).foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct PurgeReportView: View {
    @Environment(AppModel.self) private var model
    let record: ActivityRecord
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Image(systemName: headlineSymbol)
                    .font(.system(size: 46, weight: .medium))
                    .foregroundStyle(headlineColor)
                    .symbolRenderingMode(.hierarchical)
                    .symbolEffect(.bounce, value: appeared)
                Text(record.isSimulation ? "Here's what would happen" : headline)
                    .font(.title2.weight(.semibold))
                if record.isSimulation {
                    Text("What If: nothing was closed")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(.indigo.opacity(0.16), in: Capsule())
                        .foregroundStyle(.indigo)
                }
                Text(AppModel.summary(of: record))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 480)
            }
            .padding(.top, 24)
            .padding(.horizontal, 20)

            if !record.isSimulation, let before = record.memoryBefore, let after = record.memoryAfter {
                HStack(spacing: 28) {
                    figure("Memory used before", Fmt.bytes(before.used))
                    Image(systemName: "arrow.right").foregroundStyle(.tertiary)
                    figure("About 2 s later", Fmt.bytes(after.used))
                    figure("Available now", Fmt.bytes(after.available))
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 20)
                .glassPanel(cornerRadius: 14)
                .padding(.top, 16)
            }

            List(record.apps) { OutcomeRow(app: $0) }
                .listStyle(.inset)
                .padding(.top, 12)

            Divider()
            HStack {
                Text("Saved to Activity")
                    .font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("Done") { model.dismissReport() }
                    .keyboardShortcut(.defaultAction)
                    .prominentGlassButton()
                    .controlSize(.large)
            }
            .padding(16)
        }
        .onAppear { appeared = true }
    }

    private func figure(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold)).monospacedDigit()
        }
    }

    private var headline: String {
        if record.closedCount == 0 && record.failedCount > 0 { return "Those apps didn't quit" }
        return "Done. \(record.closedCount) \(record.closedCount == 1 ? "app" : "apps") closed."
    }

    private var headlineSymbol: String {
        if record.isSimulation { return "flask" }
        return record.failedCount > 0 ? "exclamationmark.circle" : "checkmark.circle"
    }

    private var headlineColor: Color {
        if record.isSimulation { return .indigo }
        return record.failedCount > 0 ? .orange : .green
    }
}

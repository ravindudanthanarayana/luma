import LumaKit
import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmingClear = false
    @State private var expanded = Set<UUID>()

    private var days: [(Date, [ActivityRecord])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: model.history.records) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0]!) }
    }

    var body: some View {
        Group {
            if model.history.records.isEmpty {
                ContentUnavailableView("No activity yet",
                                       systemImage: "clock",
                                       description: Text("Checks you start, apps you close and What If results appear here. Activity stays on this Mac."))
            } else {
                List {
                    ForEach(days, id: \.0) { day, records in
                        Section(Self.title(for: day)) {
                            ForEach(records) { record in
                                HistoryRow(record: record, isExpanded: binding(for: record.id))
                                    .contextMenu {
                                        Button("Delete Entry", systemImage: "trash", role: .destructive) {
                                            model.history.remove(record)
                                        }
                                    }
                            }
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .toolbar {
            ToolbarItem(placement: .secondaryAction) {
                Button("Clear History…", systemImage: "trash") { confirmingClear = true }
                    .disabled(model.history.records.isEmpty)
            }
        }
        .confirmationDialog("Clear all activity?", isPresented: $confirmingClear) {
            Button("Clear History", role: .destructive) { model.history.clear() }
        } message: {
            Text("This removes every entry from this Mac. Your Always Protect list isn't affected.")
        }
    }

    static func title(for day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(date: .complete, time: .omitted)
    }

    private func binding(for id: UUID) -> Binding<Bool> {
        Binding(get: { expanded.contains(id) },
                set: { if $0 { expanded.insert(id) } else { expanded.remove(id) } })
    }
}

private struct HistoryRow: View {
    let record: ActivityRecord
    @Binding var isExpanded: Bool

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            HistoryDetail(record: record)
                .padding(.vertical, 6)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .symbolRenderingMode(.hierarchical)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(record.title).fontWeight(.medium)
                        if record.isSimulation {
                            Text("WHAT IF")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(.indigo.opacity(0.18), in: Capsule())
                                .foregroundStyle(.indigo)
                        }
                    }
                    Text(subtitle).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Text(record.date.formatted(date: .omitted, time: .shortened))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.vertical, 4)
        }
    }

    private var symbol: String {
        switch record.kind {
        case .scan: "arrow.clockwise"
        case .simulation: "flask"
        case .quickPurge: "menubar.arrow.up.rectangle"
        case .purge: "checklist"
        case .singleQuit: "xmark.circle"
        }
    }

    private var tint: Color {
        if record.failedCount > 0 { return .orange }
        switch record.kind {
        case .scan: return .secondary
        case .simulation: return .indigo
        default: return .accentColor
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        switch record.kind {
        case .scan:
            parts.append("\(record.candidateCount) background, \(record.protectedCount) protected")
            if let memory = record.memoryBefore { parts.append("\(Fmt.bytes(memory.used)) memory used") }
        case .simulation:
            parts.append("Nothing was closed")
            parts.append("about \(Fmt.bytes(record.estimatedFootprint)) in those apps")
        default:
            if record.failedCount > 0 { parts.append("\(record.failedCount) couldn't be closed") }
            let skipped = record.apps(.skippedByUser).count + record.apps(.nowProtected).count
            if skipped > 0 { parts.append("\(skipped) skipped") }
            if let change = record.measuredUsedMemoryChange {
                parts.append(change >= 0 ? "memory used went down by \(Fmt.signedBytes(change))"
                                         : "memory used went up by \(Fmt.signedBytes(-change))")
            }
        }
        return parts.joined(separator: " · ")
    }
}

struct HistoryDetail: View {
    let record: ActivityRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let before = record.memoryBefore {
                HStack(spacing: 24) {
                    MemoryFigure(title: "Memory used before", value: Fmt.bytes(before.used))
                    if let after = record.memoryAfter {
                        MemoryFigure(title: "About 2 s after", value: Fmt.bytes(after.used))
                        MemoryFigure(title: "Available after", value: Fmt.bytes(after.available))
                    }
                    MemoryFigure(title: "Pressure", value: before.pressure.title)
                }
                if record.memoryAfter != nil {
                    Text("Measured, not promised: macOS reuses freed memory for caches straight away, and other apps keep changing.")
                        .font(.caption).foregroundStyle(.tertiary)
                }
            }
            if !record.apps.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(record.apps) { app in
                        OutcomeRow(app: app)
                    }
                }
            }
        }
    }
}

private struct MemoryFigure: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.callout.weight(.medium)).monospacedDigit()
        }
    }
}

struct OutcomeRow: View {
    let app: ActivityAppResult

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: app.outcome.symbol)
                .foregroundStyle(app.outcome.color)
                .frame(width: 18)
            Text(app.name).lineLimit(1)
            Text(app.outcome.title)
                .font(.callout)
                .foregroundStyle(.secondary)
            if let message = app.message, app.outcome == .failed || app.outcome == .nowProtected {
                Text("— \(message)").font(.callout).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer()
            Text(Fmt.bytes(app.memoryFootprint)).font(.callout).monospacedDigit().foregroundStyle(.secondary)
        }
    }
}

extension ActivityAppResult.Outcome {
    var title: String {
        switch self {
        case .closed: "Closed"
        case .wouldClose: "Would be asked to quit"
        case .skippedByUser: "Skipped by you"
        case .nowProtected: "Skipped, now protected"
        case .alreadyGone: "Had already quit"
        case .failed: "Couldn't close"
        }
    }

    var symbol: String {
        switch self {
        case .closed: "checkmark.circle.fill"
        case .wouldClose: "flask.fill"
        case .skippedByUser: "minus.circle"
        case .nowProtected: "checkmark.shield"
        case .alreadyGone: "circle.dashed"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    var color: Color {
        switch self {
        case .closed: .green
        case .wouldClose: .indigo
        case .skippedByUser, .alreadyGone: .secondary
        case .nowProtected: .blue
        case .failed: .orange
        }
    }
}

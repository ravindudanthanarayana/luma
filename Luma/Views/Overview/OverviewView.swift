import LumaKit
import SwiftUI

struct OverviewView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // GeometryReader answers size queries without measuring its content. Without it, AppKit's
        // minimum-size check after every refresh makes SwiftUI measure the whole scroll view's content.
        GeometryReader { _ in
            content
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if model.hasScanned {
                    StatusHero()
                    SummaryTiles()
                    ReviewPreview()
                    MemoryDetails()
                } else {
                    ScanningPlaceholder()
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: 1040)
            .frame(maxWidth: .infinity)
        }
        .animation(.smooth, value: model.hasScanned)
    }
}

private struct ScanningPlaceholder: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView().controlSize(.regular)
            Text("Taking a look at what's running…")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 420)
    }
}

/// The headline: what state the Mac is in, in plain words, and the one action that matters.
private struct StatusHero: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let scan = model.scan
        let status = SystemStatus.evaluate(scan)
        HStack(alignment: .center, spacing: 32) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(status.level.color)
                        .frame(width: 8, height: 8)
                        .padding(5)
                        .background(status.level.color.opacity(0.18), in: Circle())
                        .accessibilityLabel(status.level.accessibilityName)
                    Text(lastChecked(scan.date))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Text(status.headline)
                    .font(.system(size: 28, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(status.message)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 520, alignment: .leading)
                HStack(spacing: 14) {
                    PurgeButton()
                    if model.settings.simulationMode {
                        Label("What If is on: nothing will be closed", systemImage: "flask")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 8)
            }
            Spacer(minLength: 12)
            MemoryRing(memory: scan.memory, backgroundEstimate: scan.estimatedCandidateMemory, lineWidth: 14)
                .frame(width: 168, height: 168)
        }
        .card(padding: 28)
        .contentTransition(.opacity)
        .animation(.smooth, value: status)
    }

    private func lastChecked(_ date: Date) -> String {
        let seconds = Date().timeIntervalSince(date)
        if seconds < 60 { return "Checked just now" }
        let minutes = Int(seconds / 60)
        return minutes < 60 ? "Checked \(minutes) min ago" : "Checked at \(date.formatted(date: .omitted, time: .shortened))"
    }
}

private struct SummaryTiles: View {
    @Environment(AppModel.self) private var model
    @Environment(NavigationState.self) private var navigation

    var body: some View {
        let scan = model.scan
        let memory = scan.memory
        let count = scan.candidates.count
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 4), spacing: 12) {
            StatTile(title: "Memory Pressure", value: memory.pressure.title, symbol: "circle.fill",
                     tint: memory.pressure.color, caption: "As reported by macOS")
            StatTile(title: "Memory in Use", value: Fmt.bytes(memory.used), symbol: "memorychip",
                     caption: "of \(Fmt.bytes(memory.total)) · \(Fmt.bytes(memory.available)) available")
            Button { navigation.selection = .background } label: {
                StatTile(title: "Worth a Review", value: "\(count)", symbol: "eye",
                         caption: count == 0 ? "Nothing in the background" : "Using about \(Fmt.bytes(scan.estimatedCandidateMemory))")
            }
            .buttonStyle(.plain)
            .help("Show background apps")
            Button { navigation.selection = .protected } label: {
                StatTile(title: "Protected", value: "\(scan.protectedApps.count)", symbol: "lock",
                         caption: "In use or essential. Never closed.")
            }
            .buttonStyle(.plain)
            .help("Show protected apps")
        }
    }
}

private struct ReviewPreview: View {
    @Environment(AppModel.self) private var model
    @Environment(NavigationState.self) private var navigation

    var body: some View {
        let candidates = model.scan.candidates
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Running in the Background").font(.headline)
                    Text("No window and no Dock icon. Many are useful; close only what you don't need.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if !candidates.isEmpty {
                    Button("Show All") { navigation.selection = .background }
                        .buttonStyle(.link)
                }
            }
            if candidates.isEmpty {
                EmptyState(title: "Nothing needs your attention right now.",
                           message: "Every running app is either in use or protected.")
                    .frame(minHeight: 140)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(candidates.prefix(5).enumerated()), id: \.element.id) { index, app in
                        if index > 0 { Divider().padding(.leading, 42) }
                        CandidateRow(app: app)
                    }
                }
                .padding(.top, 4)
                if candidates.count > 5 {
                    Text("and \(candidates.count - 5) more")
                        .font(.callout).foregroundStyle(.secondary)
                        .padding(.leading, 42)
                }
            }
        }
        .card()
    }
}

/// The technical breakdown, for people who want it.
private struct MemoryDetails: View {
    @Environment(AppModel.self) private var model
    @AppStorage("overview.showMemoryDetails") private var expanded = false

    var body: some View {
        let memory = model.scan.memory
        let estimate = model.scan.estimatedCandidateMemory
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 12) {
                Grid(alignment: .leading, horizontalSpacing: 32, verticalSpacing: 7) {
                    GridRow {
                        LegendItem(color: MemoryRing.appColor, title: "App Memory", value: Fmt.bytes(memory.appMemory))
                        LegendItem(color: MemoryRing.wiredColor, title: "Wired", value: Fmt.bytes(memory.wired),
                                   help: "Memory macOS keeps in place for the system")
                    }
                    GridRow {
                        LegendItem(color: MemoryRing.compressedColor, title: "Compressed", value: Fmt.bytes(memory.compressed))
                        LegendItem(color: MemoryRing.cachedColor, title: "Cached Files", value: Fmt.bytes(memory.cached),
                                   help: "Recently used files. macOS hands this memory back instantly when needed.")
                    }
                    GridRow {
                        LegendItem(color: MemoryRing.backgroundColor, title: "Background apps (estimate)",
                                   value: "~" + Fmt.bytes(estimate),
                                   help: "Part of App Memory used by apps worth a review")
                        LegendItem(color: .clear, title: "Swap Used", value: Fmt.bytes(memory.swapUsed))
                    }
                }
                .frame(maxWidth: 640)
                Text("Figures come from macOS. The background-app figure is an estimate of what they use right now. macOS may keep, compress or reuse that memory, so closing them doesn't free an exact amount.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 12)
        } label: {
            Text("Memory Details").font(.headline)
        }
        .card(padding: 18)
    }
}

/// A calm, reassuring empty state.
struct EmptyState: View {
    let title: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.green)
            Text(title).font(.headline)
            if let message {
                Text(message).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}

/// A compact row with an inline Quit button that appears on hover.
struct CandidateRow: View {
    @Environment(AppModel.self) private var model
    let app: ClassifiedApp
    @State private var hovering = false
    @State private var confirming = false

    var body: some View {
        HStack(spacing: 12) {
            AppIconView(path: app.info.displayPath, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name).fontWeight(.medium).lineLimit(1)
                if let kind = app.backgroundKind {
                    Text(kind.reason)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(kind.detail)
                }
            }
            Spacer()
            Text(Fmt.bytes(app.memoryFootprint))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            QuitButton(app: app, confirming: $confirming)
                .opacity(hovering || model.quitting.contains(app.id) ? 1 : 0)
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .contextMenu { AppContextMenu(app: app, onQuit: { confirming = true }) }
    }
}

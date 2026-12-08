import LumaKit
import SwiftUI

/// Activity Monitor–style breakdown of memory as a ring.
/// Used memory (app, wired, compressed) is drawn solid; cached files are drawn faintly because macOS
/// gives them back on demand. The part attributed to background apps is marked inside app memory.
struct MemoryRing: View {
    let memory: MemoryStatistics
    let backgroundEstimate: UInt64
    var lineWidth: CGFloat = 18
    var showsLabel = true

    struct Segment: Identifiable {
        let id: String
        let start: Double
        let end: Double
        let color: Color
        let opacity: Double
    }

    // A restrained palette: two tones of the accent for memory in use, neutral grey for the system,
    // and one warm colour for the part background apps use.
    static let appColor = Color.accentColor
    static let compressedColor = Color.accentColor.opacity(0.5)
    static let wiredColor = Color(white: 0.6)
    static let cachedColor = Color(white: 0.5).opacity(0.3)
    static let backgroundColor = Color.orange

    var segments: [Segment] {
        guard memory.total > 0 else { return [] }
        let total = Double(memory.total)
        var cursor = 0.0
        func next(_ id: String, _ value: UInt64, _ color: Color, _ opacity: Double = 1) -> Segment {
            let length = min(Double(value) / total, 1 - cursor)
            defer { cursor += length }
            return Segment(id: id, start: cursor, end: cursor + length, color: color, opacity: opacity)
        }
        let background = min(backgroundEstimate, memory.appMemory)
        return [
            next("app", memory.appMemory - background, Self.appColor),
            next("background", background, Self.backgroundColor),
            next("wired", memory.wired, Self.wiredColor),
            next("compressed", memory.compressed, Self.compressedColor),
            next("cached", memory.cached, Self.cachedColor),
        ]
    }

    private var animationKey: [Int] {
        guard memory.total > 0 else { return [] }
        let step = Double(memory.total) / 200
        return [memory.appMemory, memory.wired, memory.compressed, memory.cached, backgroundEstimate]
            .map { Int(Double($0) / step) }
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: lineWidth)
            ForEach(segments) { segment in
                Circle()
                    .trim(from: segment.start, to: max(segment.start, segment.end - 0.004))
                    .stroke(segment.color.opacity(segment.opacity),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
            if showsLabel {
                VStack(spacing: 2) {
                    Text(Fmt.gigabytes(memory.used))
                        .font(.system(size: lineWidth * 2.4, weight: .medium, design: .rounded))
                        .contentTransition(.numericText())
                        .monospacedDigit()
                    Text("of \(Fmt.gigabytes(memory.total)) GB in use")
                        .font(lineWidth < 16 ? .caption : .callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(lineWidth / 2)
        // Animate only visible changes (0.5% steps). Tiny fluctuations between refreshes update in place,
        // so the window isn't re-laid out for an animation every few seconds.
        .animation(.smooth(duration: 0.6), value: animationKey)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Memory used")
        .accessibilityValue("\(Fmt.bytes(memory.used)) of \(Fmt.bytes(memory.total))")
    }
}

struct LegendItem: View {
    let color: Color
    let title: String
    let value: String
    var opacity: Double = 1
    var help: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(color.opacity(opacity)).frame(width: 9, height: 9)
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value).monospacedDigit().contentTransition(.numericText())
        }
        .font(.callout)
        .help(help ?? "")
    }
}

struct PressureBadge: View {
    let pressure: MemoryPressure

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(pressure.color).frame(width: 8, height: 8)
            Text("Memory pressure: \(pressure.title)")
        }
        .font(.callout.weight(.medium))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(pressure.color.opacity(0.14), in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

struct StatTile: View {
    let title: String
    let value: String
    let symbol: String
    var tint: Color = .secondary
    var caption: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol)
                .font(.callout)
                .foregroundStyle(.secondary)
                .symbolRenderingMode(.hierarchical)
                .labelStyle(TintedIconLabelStyle(tint: tint))
            Text(value)
                .font(.system(.title2, design: .rounded).weight(.medium))
                .monospacedDigit()
                .contentTransition(.numericText())
            if let caption {
                Text(caption).font(.caption).foregroundStyle(.tertiary).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 78, maxHeight: 78, alignment: .topLeading)
        .card(padding: 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct TintedIconLabelStyle: LabelStyle {
    let tint: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.foregroundStyle(tint)
            configuration.title
        }
    }
}

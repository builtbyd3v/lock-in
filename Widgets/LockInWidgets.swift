import SwiftUI
import WidgetKit

// MARK: Palette (local copy: the widget cannot link Shared/)

private extension Color {
    static let alert = Color(red: 1, green: 0.318, blue: 0.188)
    static let ink = Color(red: 0.09, green: 0.043, blue: 0.027)
    static let bone = Color(red: 0.953, green: 0.937, blue: 0.914)
    static let lime = Color(red: 0.776, green: 0.945, blue: 0.208)
    static let night = Color(red: 0.07, green: 0.07, blue: 0.07)
    static let ash = Color(red: 0.6, green: 0.58, blue: 0.56)
}

// MARK: Entry and provider

struct LockInEntry: TimelineEntry {
    let date: Date
    let phase: Phase
    let rewardName: String
    let jarProgress: Int
    let rewardTarget: Int
    let jarFraction: Double
    let isRewardReady: Bool
    let unlocksRemaining: Int
    let requiredReps: Int?
    let totalPushUps: Int
    let totalHoursSaved: Double
    let highRiskEndLabel: String?

    init(store: Store = .shared, at now: Date = .now) {
        let phase = store.phase(at: now)
        date = now
        self.phase = phase
        rewardName = store.rewardName
        jarProgress = store.jarProgress
        rewardTarget = store.rewardTarget
        jarFraction = store.jarFraction
        isRewardReady = store.isRewardReady
        unlocksRemaining = store.unlocksRemaining(on: now)
        requiredReps = store.requiredReps(on: now)
        totalPushUps = store.totalPushUps
        totalHoursSaved = store.totalHoursSaved
        highRiskEndLabel = phase == .highRiskWindow ? store.formattedMinute(store.highRiskEndMinute) : nil
    }

    var isLocked: Bool { phase != .gate && phase != .open }
    var cap: Int { Store.dailyUnlockCap }

    var savedText: String {
        totalHoursSaved < 1 ? "\(Int((totalHoursSaved * 60).rounded()))m" : String(format: "%.1fh", totalHoursSaved)
    }

    var statusText: String {
        if isRewardReady { return "READY!" }
        switch phase {
        case .gate: return "\(unlocksRemaining)/\(cap) LEFT"
        case .open: return "OPEN"
        default: return "LOCKED"
        }
    }
}

struct LockInProvider: TimelineProvider {
    func placeholder(in context: Context) -> LockInEntry { LockInEntry() }

    func getSnapshot(in context: Context, completion: @escaping (LockInEntry) -> Void) {
        completion(LockInEntry())
    }

    /// Refresh when an unlock ends, a high-risk window starts or ends, or the day rolls over.
    func getTimeline(in context: Context, completion: @escaping (Timeline<LockInEntry>) -> Void) {
        let store = Store.shared, now = Date.now, calendar = Calendar.current
        let midnight = calendar.startOfDay(for: now).addingTimeInterval(86_400)
        let candidates = [store.openUntil.flatMap { $0 > now ? $0 : nil }, store.nextHighRiskBoundary(after: now), midnight]
        let next = candidates.compactMap { $0 }.min() ?? midnight
        completion(Timeline(entries: [LockInEntry(store: store, at: now)], policy: .after(next)))
    }
}

// MARK: Views

private struct JarBar: View {
    let fraction: Double
    let fill: Color
    let track: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(fill).frame(width: max(8, geo.size.width * fraction))
            }
        }
        .frame(height: 8)
    }
}

private struct Pill: View {
    let text: String
    let fill: Color
    let ink: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .heavy, design: .rounded))
            .tracking(0.6)
            .foregroundStyle(ink)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(fill, in: Capsule())
    }
}

private struct SmallView: View {
    let entry: LockInEntry

    var body: some View {
        let ready = entry.isRewardReady
        let fg = ready ? Color.ink : Color.bone
        VStack(alignment: .leading, spacing: 6) {
            Pill(text: entry.statusText, fill: ready ? .ink : (entry.isLocked ? .alert : .lime), ink: ready ? .lime : .ink)
            Spacer(minLength: 0)
            Text("\(entry.jarProgress)/\(entry.rewardTarget)")
                .font(.system(size: 34, weight: .black, design: .rounded))
                .minimumScaleFactor(0.6)
                .foregroundStyle(fg)
            Text(entry.rewardName.uppercased())
                .font(.system(size: 11, weight: .bold))
                .lineLimit(1)
                .foregroundStyle(ready ? Color.ink : Color.ash)
            JarBar(fraction: entry.jarFraction, fill: ready ? .ink : .lime, track: ready ? .ink.opacity(0.2) : .white.opacity(0.12))
            Text("\(entry.totalPushUps) reps · \(entry.savedText) saved")
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(ready ? Color.ink.opacity(0.7) : Color.ash)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StatRow: View {
    let label: String
    let value: String
    let detail: String?
    var valueColor: Color = .bone

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label.uppercased()).font(.system(size: 9, weight: .heavy)).tracking(0.6).foregroundStyle(Color.ash)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value).font(.system(size: 18, weight: .black, design: .rounded)).foregroundStyle(valueColor)
                if let detail {
                    Text(detail).font(.system(size: 10, weight: .semibold)).foregroundStyle(Color.ash).lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct MediumView: View {
    let entry: LockInEntry

    var body: some View {
        let ready = entry.isRewardReady
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                if ready { Pill(text: "CLAIM READY", fill: .lime, ink: .ink) }
                Spacer(minLength: 0)
                Text("\(entry.jarProgress)/\(entry.rewardTarget)")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(ready ? Color.lime : Color.bone)
                Text(entry.rewardName.uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .lineLimit(2)
                    .foregroundStyle(Color.ash)
                JarBar(fraction: entry.jarFraction, fill: .lime, track: .white.opacity(0.12))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 6) {
                StatRow(
                    label: "Unlocks left",
                    value: entry.isLocked ? "LOCKED" : "\(entry.unlocksRemaining)/\(entry.cap)",
                    detail: entry.isLocked ? entry.highRiskEndLabel.map { "until \($0)" } : entry.requiredReps.map { "next \($0) reps" },
                    valueColor: entry.isLocked ? .alert : .bone
                )
                StatRow(label: "Push-ups", value: "\(entry.totalPushUps)", detail: nil)
                StatRow(label: "Saved", value: entry.savedText, detail: nil)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

private struct RectangularView: View {
    let entry: LockInEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(entry.rewardName).font(.headline).lineLimit(1)
                Spacer(minLength: 4)
                Text("\(entry.jarProgress)/\(entry.rewardTarget)").font(.headline.monospacedDigit())
            }
            ProgressView(value: entry.jarFraction)
            Text(entry.isLocked ? "Locked · \(entry.totalPushUps) reps" : "\(entry.unlocksRemaining)/\(entry.cap) left · \(entry.totalPushUps) reps")
                .font(.caption)
                .lineLimit(1)
        }
    }
}

private struct CircularView: View {
    let entry: LockInEntry

    var body: some View {
        Gauge(value: entry.jarFraction) {
            Text(entry.isLocked || entry.isRewardReady ? "JAR" : "\(entry.unlocksRemaining)/\(entry.cap)")
        } currentValueLabel: {
            Text("\(entry.jarProgress)")
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }
}

struct LockInWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: LockInEntry

    var body: some View {
        switch family {
        case .systemMedium:
            MediumView(entry: entry).containerBackground(Color.night, for: .widget)
        case .accessoryRectangular:
            RectangularView(entry: entry).containerBackground(.clear, for: .widget)
        case .accessoryCircular:
            CircularView(entry: entry).containerBackground(.clear, for: .widget)
        default:
            SmallView(entry: entry).containerBackground(entry.isRewardReady ? Color.lime : Color.night, for: .widget)
        }
    }
}

// MARK: Widget

struct LockInWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockInWidget", provider: LockInProvider()) { entry in
            LockInWidgetView(entry: entry)
        }
        .configurationDisplayName("Reward Jar")
        .description("Your jar, unlocks left, and push-up stats.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

@main
struct LockInWidgetBundle: WidgetBundle {
    var body: some Widget { LockInWidget() }
}

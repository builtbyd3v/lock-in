import SwiftUI

enum Motion { case reps(Int), lean, hop, sleep, still }

/// The whole look: words that fill the screen, rise in line by line, then move.
struct BigType: View {
    let lines: [String]
    var motion: Motion = .still
    @State private var shown = false
    @State private var squash: CGFloat = 1
    @State private var skew: CGFloat = 0
    @State private var thuds = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let layout = BigLayout(lines, in: geo.size)
            VStack(alignment: .leading, spacing: layout.gap) {
                ForEach(Array(layout.lines.enumerated()), id: \.offset) { index, line in
                    Text(line.text)
                        .font(Font(BigLayout.font(line.size)))
                        .fixedSize()
                        .offset(y: line.baselineShift)
                        .frame(height: line.height)
                        .offset(y: shown ? 0 : line.height * 1.15)
                        // Round letters reach past the capital height, so the clip leaves them room.
                        .padding(.vertical, layout.gap / 2)
                        .clipped()
                        .padding(.vertical, -layout.gap / 2)
                        .animation(reduceMotion ? nil : .spring(duration: 0.65, bounce: 0.22).delay(Double(index) * 0.07), value: shown)
                        .transformEffect(CGAffineTransform(a: 1, b: 0, c: skew, d: 1, tx: -skew * line.height / 2, ty: 0))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .scaleEffect(y: squash, anchor: .bottom)
        }
        .accessibilityElement()
        .accessibilityLabel(lines.joined(separator: " ").capitalized)
        .sensoryFeedback(.impact(weight: .heavy), trigger: thuds)
        .task { await run() }
    }

    private func run() async {
        shown = true
        guard !reduceMotion, await pause(0.9) else { return }
        switch motion {
        case .still:
            break
        case .reps(let count):
            for _ in 0..<count {
                withAnimation(.easeIn(duration: 0.42)) { squash = 0.52 }
                guard await pause(0.46) else { return }
                thuds += 1
                withAnimation(.spring(duration: 0.55, bounce: 0.3)) { squash = 1 }
                guard await pause(0.62) else { return }
            }
        case .hop:
            withAnimation(.easeOut(duration: 0.14)) { squash = 0.8 }
            guard await pause(0.14) else { return }
            thuds += 1
            withAnimation(.spring(duration: 0.6, bounce: 0.6)) { squash = 1 }
        case .lean:
            withAnimation(.easeInOut(duration: 1.2).repeatForever()) { skew = 0.16 }
        case .sleep:
            withAnimation(.easeInOut(duration: 3).repeatForever()) { squash = 0.8 }
        }
    }

    private func pause(_ seconds: Double) async -> Bool {
        (try? await Task.sleep(for: .seconds(seconds))) != nil
    }
}

/// Floods the screen with a new colour from the button you just pressed.
struct Flood: View {
    let color: Color
    @State private var base: Color?
    @State private var grown = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack {
                base ?? color
                Circle()
                    .fill(color)
                    .frame(width: 60, height: 60)
                    .scaleEffect(grown ? geo.size.height / 24 : 0.001)
                    .position(x: geo.size.width / 2, y: geo.size.height - 120)
            }
        }
        .ignoresSafeArea()
        .onChange(of: color) { old, _ in
            guard !reduceMotion else { return }
            base = old
            grown = false
            withAnimation(.timingCurve(0.7, 0, 0.2, 1, duration: 0.7)) { grown = true }
        }
    }
}

struct PillStyle: ButtonStyle {
    let fill: Color?
    let text: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 19, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 60)
            .foregroundStyle(text)
            .background(fill ?? .clear, in: .capsule)
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

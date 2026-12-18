import ManagedSettings
import ManagedSettingsUI
import UIKit

/// Apple lays this screen out. We choose colours, text, two buttons and one picture: the big type.
final class ShieldLook: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        look(for: application.localizedDisplayName)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        look(for: application.localizedDisplayName)
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        look(for: webDomain.domain)
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        look(for: webDomain.domain)
    }

    private func look(for name: String?) -> ShieldConfiguration {
        let store = Store.shared
        let name = name ?? "This"
        switch store.phase() {
        case .night:
            return locked(["GOOD", "NIGHT"], "Locked for the night", "\(name) is back when you turn Sleep off.", button: "Goodnight")
        case .highRiskWindow:
            return locked(["HARD", "LOCK"], "High-risk window",
                          "\(name) is locked until \(store.formattedMinute(store.highRiskEndMinute)).", button: "Close")
        case .dailyCapReached:
            let cap = Store.dailyUnlockCap
            return locked(["0", "LEFT"], "Done for today", "\(cap) of \(cap) unlocks used. \(name) unlocks tomorrow.", button: "Close")
        case .gate, .open:
            let reps = store.requiredReps() ?? 10
            return ShieldConfiguration(
                // iOS mixes about 10% of our colour into a blur, so this is an out-of-range red that lands near Palette.red.
                backgroundBlurStyle: .systemThickMaterialLight,
                backgroundColor: UIColor(red: 1, green: -5.8, blue: -7.1, alpha: 1),
                icon: picture(bigLines("DO \(reps) PUSH-UPS"), Palette.ink),
                title: .init(text: "\(name) costs \(reps) push-ups.", color: Palette.ink),
                subtitle: .init(
                    text: "\(store.unlocksRemaining()) of \(Store.dailyUnlockCap) unlocks left · Jar \(store.jarProgress)/\(store.rewardTarget)",
                    color: Palette.ink
                ),
                primaryButtonLabel: .init(text: "Skip it", color: Palette.bone),
                primaryButtonBackgroundColor: Palette.ink,
                secondaryButtonLabel: .init(text: "Do \(reps) push-ups", color: Palette.ink)
            )
        }
    }

    /// The dark screen with one button and no way through.
    private func locked(_ lines: [String], _ title: String, _ subtitle: String, button: String) -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundColor: Palette.night,
            icon: picture(lines, Palette.ash),
            title: .init(text: title, color: Palette.bone),
            subtitle: .init(text: subtitle, color: Palette.ash),
            primaryButtonLabel: .init(text: button, color: Palette.night),
            primaryButtonBackgroundColor: Palette.ash
        )
    }

    private func picture(_ lines: [String], _ color: UIColor) -> UIImage {
        let box = CGSize(width: 300, height: 300)
        let layout = BigLayout(lines, in: box)
        return UIGraphicsImageRenderer(size: box).image { _ in
            var top = (box.height - layout.height) / 2
            for line in layout.lines {
                let font = BigLayout.font(line.size)
                let text = NSAttributedString(string: line.text, attributes: [.font: font, .foregroundColor: color])
                text.draw(at: CGPoint(x: (box.width - text.size().width) / 2, y: top - (font.ascender - font.capHeight)))
                top += line.height + layout.gap
            }
        }
    }
}

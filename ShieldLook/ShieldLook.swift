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
        if store.phase() == .night {
            return ShieldConfiguration(
                backgroundColor: Palette.night,
                icon: picture(["GOOD", "NIGHT"], Palette.ash),
                title: .init(text: "Locked for the night", color: Palette.bone),
                subtitle: .init(text: "\(name) is back when you turn Sleep off.", color: Palette.ash),
                primaryButtonLabel: .init(text: "Goodnight", color: Palette.night),
                primaryButtonBackgroundColor: Palette.ash
            )
        }
        let push = store.push()
        return ShieldConfiguration(
            // iOS mixes about 10% of our colour into a blur, so this is an out-of-range red that lands near Palette.red.
            backgroundBlurStyle: .systemThickMaterialLight,
            backgroundColor: UIColor(red: 1, green: -5.8, blue: -7.1, alpha: 1),
            icon: picture(bigLines(push), Palette.ink),
            title: .init(text: "\(name) can wait.", color: Palette.ink),
            subtitle: .init(text: "\(push) first.", color: Palette.ink),
            primaryButtonLabel: .init(text: "I’ll do it", color: Palette.bone),
            primaryButtonBackgroundColor: Palette.ink,
            secondaryButtonLabel: .init(text: "I still want it", color: Palette.ink)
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

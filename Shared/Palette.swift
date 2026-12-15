import UIKit

enum Palette {
    static let red = UIColor(red: 1, green: 0.318, blue: 0.188, alpha: 1)
    static let ink = UIColor(red: 0.09, green: 0.043, blue: 0.027, alpha: 1)
    static let bone = UIColor(red: 0.953, green: 0.937, blue: 0.914, alpha: 1)
    static let lime = UIColor(red: 0.776, green: 0.945, blue: 0.208, alpha: 1)
    static let night = UIColor(red: 0.07, green: 0.07, blue: 0.07, alpha: 1)
    static let ash = UIColor(red: 0.6, green: 0.58, blue: 0.56, alpha: 1)
}

/// Sizes each line so its capitals fill the width, then shrinks the stack if it is too tall.
struct BigLayout {
    struct Line { let text: String; let size: CGFloat; let height: CGFloat; let baselineShift: CGFloat }

    let lines: [Line]
    let gap: CGFloat

    static func font(_ size: CGFloat) -> UIFont {
        .systemFont(ofSize: size, weight: .black, width: .compressed)
    }

    init(_ texts: [String], in box: CGSize) {
        let probe = Self.font(100)
        let gap = box.width * 0.04
        let sizes = texts.map { text -> CGFloat in
            let width = (text as NSString).size(withAttributes: [.font: probe]).width
            return min(100 * box.width / max(width, 1), box.width * 0.85)
        }
        let capRatio = probe.capHeight / 100
        let natural = sizes.reduce(0) { $0 + $1 * capRatio }
        let room = max(box.height - gap * CGFloat(max(texts.count - 1, 0)), 1)
        let scale = natural > room ? room / natural : 1
        self.gap = gap
        lines = zip(texts, sizes).map { text, size in
            let font = Self.font(size * scale)
            return Line(
                text: text, size: font.pointSize, height: font.capHeight,
                baselineShift: (-font.descender - font.ascender + font.capHeight) / 2
            )
        }
    }

    var height: CGFloat { lines.reduce(0) { $0 + $1.height } + gap * CGFloat(max(lines.count - 1, 0)) }
}

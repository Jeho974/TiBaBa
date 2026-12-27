import SwiftUI

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { UIColor(hex: $0.userInterfaceStyle == .dark ? dark : light) })
    }
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }
}
extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

/// Couleurs de TiBaBa. Les couples texte / fond respectent un contraste d’au moins 4,5:1 (DESIGN.md).
enum Tint {
    static let paper = Color(light: 0xFBF4EF, dark: 0x1A1118)
    static let surface = Color(light: 0xFFFFFF, dark: 0x281B25)
    static let sunken = Color(light: 0xF5E9E2, dark: 0x221620)
    static let ink = Color(light: 0x3E2338, dark: 0xFBEFEF)
    static let inkSoft = Color(light: 0x755A6C, dark: 0xC9AEBE)
    static let rose = Color(light: 0xA8476A, dark: 0xF2A3BC)
    static let roseFill = Color(light: 0xA8476A, dark: 0xB4557A)
    static let blush = Color(light: 0xF6DCDA, dark: 0x4A2A3A)
    static let mauve = Color(light: 0x7A5796, dark: 0xCDB0E6)
    static let lilac = Color(light: 0xE9DDF1, dark: 0x3A2B47)
    static let sand = Color(light: 0xEEDFD0, dark: 0x3B2D2B)
    static let clay = Color(light: 0x9A5A3C, dark: 0xE9B08F)
    static let sage = Color(light: 0x4E7358, dark: 0xA6D0AF)
    static let sageSoft = Color(light: 0xDDE9DD, dark: 0x25382B)
    static let alert = Color(light: 0xB3261E, dark: 0xFF9C92)
    static let alertFill = Color(light: 0xB3261E, dark: 0xB3403A)
    static let alertSoft = Color(light: 0xFBE0DC, dark: 0x4B2220)
    static let track = Color(light: 0xE9D6CE, dark: 0x4A3344)
    static let line = Color(light: 0xEAD9D2, dark: 0x3D2A38)
}

enum BabyArt {
    static let stages = [6, 8, 9, 10, 12, 16, 20, 24, 28, 32, 36, 40]
    /// Stade illustré le plus proche ; `nil` avant 5 SA, quand il n’y a pas encore de forme à montrer.
    static func stage(for week: Int) -> Int? { week < 5 ? nil : stages.min { (abs($0 - week), $0) < (abs($1 - week), $1) } }
    static func name(for week: Int) -> String? { stage(for: week).map { String(format: "bebe-%02d", $0) } }
}

/// Bébé illustré, ou petite sphère nacrée pour les toutes premières semaines.
struct BabyImage: View {
    let week: Int
    var body: some View {
        if let name = BabyArt.name(for: week) {
            Image(name).resizable().scaledToFit().accessibilityHidden(true)
        } else {
            GeometryReader { g in
                let s = min(g.size.width, g.size.height)
                ZStack {
                    Circle().fill(RadialGradient(colors: [Color(hex: 0xFFE9DF), Color(hex: 0xF0A79C), Color(hex: 0xC76C74)], center: .init(x: 0.36, y: 0.3), startRadius: 0, endRadius: s * 0.32)).frame(width: s * 0.46, height: s * 0.46)
                    ForEach(0..<7, id: \.self) { i in
                        let a = Double(i) * .pi * 2 / 7
                        Circle().fill(RadialGradient(colors: [Color(hex: 0xFFF3EC), Color(hex: 0xE9958C)], center: .topLeading, startRadius: 0, endRadius: s * 0.14))
                            .frame(width: s * 0.15, height: s * 0.15).offset(x: cos(a) * s * 0.11, y: sin(a) * s * 0.11).opacity(0.85)
                    }
                    Circle().stroke(Color.white.opacity(0.55), lineWidth: s * 0.012).frame(width: s * 0.54, height: s * 0.54)
                }.frame(width: g.size.width, height: g.size.height)
            }.aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
        }
    }
}

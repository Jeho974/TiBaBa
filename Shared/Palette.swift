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
    static let rose = Color(light: 0x9E4063, dark: 0xF2A3BC)
    static let roseFill = Color(light: 0xA8476A, dark: 0xB4557A)
    static let blush = Color(light: 0xF6DCDA, dark: 0x4A2A3A)
    static let mauve = Color(light: 0x745190, dark: 0xCDB0E6)
    static let lilac = Color(light: 0xE9DDF1, dark: 0x3A2B47)
    static let sand = Color(light: 0xEEDFD0, dark: 0x3B2D2B)
    static let clay = Color(light: 0x8C5035, dark: 0xE9B08F)
    static let sage = Color(light: 0x476B51, dark: 0xA6D0AF)
    static let sageSoft = Color(light: 0xDDE9DD, dark: 0x25382B)
    static let alert = Color(light: 0xB3261E, dark: 0xFF9C92)
    static let alertFill = Color(light: 0xB3261E, dark: 0xB3403A)
    static let alertSoft = Color(light: 0xFBE0DC, dark: 0x4B2220)
    static let track = Color(light: 0xE9D6CE, dark: 0x4A3344)
    static let line = Color(light: 0xEAD9D2, dark: 0x3D2A38)
}

enum BabyArt {
    /// Un modèle et une illustration pour chacune des 42 semaines de référence.
    static let stages = Array(1...42)
    static func stage(for week: Int) -> Int { min(42, max(1, week)) }
    static func name(for week: Int) -> String { String(format: "bebe-%02d", stage(for: week)) }
}

/// Illustration du bébé, ou des tout premiers stades avant l’embryon.
struct BabyImage: View {
    let week: Int
    var body: some View { Image(BabyArt.name(for: week)).resizable().scaledToFit().accessibilityHidden(true) }
}

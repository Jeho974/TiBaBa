import Foundation

/// Ordres de grandeur moyens par semaine d’aménorrhée. Jamais une mesure du bébé de l’utilisatrice.
public struct Growth: Equatable, Sendable {
    public enum Measure: String, Sendable { case none, crownRump, crownHeel
        public var label: String { switch self { case .none: ""; case .crownRump: "de la tête aux fesses"; case .crownHeel: "de la tête aux talons" } }
    }
    public let week: Int
    public let millimeters: Double?
    public let grams: Double?
    public let measure: Measure
    public let comparison: Comparison?

    public struct Comparison: Equatable, Sendable {
        public let name: String
        /// Nom de l’illustration correspondante.
        public let art: String
    }

    // Longueurs : longueur crânio-caudale jusqu’à 19 SA, puis longueur totale (SOURCES.md, « Croissance »).
    private static let mm: [Int: Double] = [5: 2, 6: 5, 7: 10, 8: 16, 9: 23, 10: 31, 11: 41, 12: 54, 13: 67, 14: 85, 15: 101, 16: 116, 17: 130, 18: 142, 19: 153,
        20: 256, 21: 267, 22: 278, 23: 289, 24: 300, 25: 346, 26: 356, 27: 366, 28: 376, 29: 386, 30: 399, 31: 411, 32: 424, 33: 437, 34: 450, 35: 462, 36: 474, 37: 486, 38: 498, 39: 507, 40: 512, 41: 517, 42: 520]
    // Poids : médianes de la courbe d’estimation de poids fœtal de Hadlock (1991), arrondies.
    private static let g: [Int: Double] = [10: 35, 11: 45, 12: 58, 13: 73, 14: 93, 15: 117, 16: 146, 17: 181, 18: 223, 19: 273, 20: 331, 21: 399, 22: 478, 23: 568, 24: 670, 25: 785,
        26: 913, 27: 1055, 28: 1210, 29: 1379, 30: 1559, 31: 1751, 32: 1953, 33: 2162, 34: 2377, 35: 2595, 36: 2813, 37: 3028, 38: 3236, 39: 3435, 40: 3619, 41: 3700, 42: 3750]
    private static let fruit: [Int: (String, String)] = [4: ("une graine de pavot", "graine"), 5: ("une graine de sésame", "graine"), 6: ("une lentille", "lentille"), 7: ("une myrtille", "myrtille"), 8: ("une framboise", "framboise"),
        9: ("une cerise", "cerise"), 10: ("une fraise", "fraise"), 11: ("une figue", "figue"), 12: ("un citron vert", "citronvert"), 13: ("un abricot", "abricot"), 14: ("un citron", "citron"), 15: ("une pomme", "pomme"),
        16: ("un avocat", "avocat"), 17: ("une poire", "poire"), 18: ("un poivron", "poivron"), 19: ("une mangue", "mangue"), 20: ("une banane", "banane"), 21: ("une carotte", "carotte"), 22: ("un épi de maïs", "mais"), 23: ("une papaye", "papaye"),
        24: ("un épi de maïs", "mais"), 25: ("un chou-fleur", "choufleur"), 26: ("une laitue", "laitue"), 27: ("un chou-fleur", "choufleur"), 28: ("une aubergine", "aubergine"), 29: ("une courge butternut", "butternut"), 30: ("un chou", "chou"),
        31: ("une noix de coco", "coco"), 32: ("une courge butternut", "butternut"), 33: ("un ananas", "ananas"), 34: ("un melon", "melon"), 35: ("un ananas", "ananas"), 36: ("une papaye", "papaye"), 37: ("une laitue romaine", "laitue"),
        38: ("un petit potiron", "potiron"), 39: ("une pastèque", "pasteque"), 40: ("un potiron", "potiron"), 41: ("une pastèque", "pasteque"), 42: ("une belle pastèque", "pasteque")]

    public static func at(week: Int) -> Growth {
        let w = min(42, max(1, week)), f = fruit[w]
        return Growth(week: w, millimeters: mm[w], grams: g[w], measure: mm[w] == nil ? .none : w < 20 ? .crownRump : .crownHeel, comparison: f.map { .init(name: $0.0, art: "fruit-" + $0.1) })
    }
    /// Interpolation entre deux semaines, sans mélanger deux façons de mesurer.
    public static func at(day elapsed: Int) -> Growth {
        let w = max(1, min(42, elapsed / 7)), a = at(week: w)
        guard w < 42 else { return a }
        let b = at(week: w + 1), t = Double(elapsed % 7) / 7
        func mix(_ x: Double?, _ y: Double?) -> Double? { guard let x else { return nil }; guard let y else { return x }; return x + (y - x) * t }
        return Growth(week: w, millimeters: a.measure == b.measure ? mix(a.millimeters, b.millimeters) : a.millimeters, grams: mix(a.grams, b.grams), measure: a.measure, comparison: a.comparison)
    }
    public var lengthText: String? {
        guard let v = millimeters else { return nil }
        return v < 10 ? "\(Int(v.rounded())) mm" : (v < 200 ? Format.decimal(v / 10, 1) : "\(Int((v / 10).rounded()))") + " cm"
    }
    public var weightText: String? {
        guard let v = grams else { return nil }
        return v < 1000 ? "\(Int((v / (v < 100 ? 1 : 5)).rounded()) * (v < 100 ? 1 : 5)) g" : Format.decimal(v / 1000, 1) + " kg"
    }
}

public enum Format {
    /// Nombre décimal à la française, sans zéro inutile.
    public static func decimal(_ v: Double, _ digits: Int) -> String {
        var s = String(format: "%.\(digits)f", v)
        if s.contains(".") { while s.hasSuffix("0") { s.removeLast() }; if s.hasSuffix(".") { s.removeLast() } }
        return s.replacingOccurrences(of: ".", with: ",")
    }
    public static func duration(_ seconds: TimeInterval) -> String {
        let s = Int(max(0, seconds).rounded())
        if s >= 3600 { return "\(s / 3600) h " + String(format: "%02d", s % 3600 / 60) }
        return s >= 60 ? "\(s / 60) min" + (s % 60 == 0 ? "" : String(format: " %02d s", s % 60)) : "\(s) s"
    }
    public static func clock(_ seconds: TimeInterval) -> String {
        let s = Int(max(0, seconds)); return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60) : String(format: "%02d:%02d", s / 60, s % 60)
    }
    public static func plural(_ n: Int, _ one: String, _ many: String? = nil) -> String { "\(n) " + (abs(n) < 2 ? one : many ?? one + "s") }
    /// Forme de recherche : minuscules, sans accents ni ponctuation.
    public static func searchKey(_ s: String) -> String {
        s.replacingOccurrences(of: "œ", with: "oe").replacingOccurrences(of: "Œ", with: "oe").replacingOccurrences(of: "æ", with: "ae")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR")).lowercased()
            .map { $0.isLetter || $0.isNumber ? String($0) : " " }.joined().split(separator: " ").joined(separator: " ")
    }
}

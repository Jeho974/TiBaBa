import Foundation

/// Organe présenté dans l’exploration pédagogique.
public enum Organ: String, Codable, CaseIterable, Sendable, Identifiable {
    case brain = "cerveau", heart = "coeur", lungs = "poumons", digestive = "digestif", kidneys = "reins", skeleton = "squelette", muscles = "muscles", nerves = "nerveux", senses = "sens"
    public var id: String { rawValue }
    public var title: String { switch self { case .brain: "Cerveau"; case .heart: "Cœur"; case .lungs: "Poumons"; case .digestive: "Système digestif"; case .kidneys: "Reins"; case .skeleton: "Squelette"; case .muscles: "Muscles"; case .nerves: "Système nerveux"; case .senses: "Organes des sens" } }
}
public struct OrganStage: Codable, Equatable, Sendable, Identifiable {
    public let organ: Organ, from: Int, title, text, ref: String
    public var id: String { "\(organ.rawValue)-\(from)" }
}
public enum Anatomy {
    public static let stages: [OrganStage] = Library.load("organs")
    /// Première semaine où l’exploration en 3D est proposée : avant, aucune forme n’est assez distincte.
    public static let firstWeek = 8
    public static func stages(_ o: Organ) -> [OrganStage] { stages.filter { $0.organ == o }.sorted { $0.from < $1.from } }
    public static func stage(_ o: Organ, week: Int) -> OrganStage? { stages(o).last { $0.from <= week } }
}

/// Image pédagogique de la galerie d’échographies, entièrement synthétique.
public struct EchoPlate: Codable, Equatable, Sendable, Identifiable {
    public struct Mark: Codable, Equatable, Sendable { public let x, y: Double, label: String }
    public let id: String, week: Int, kind: String, title, text, limits, ref: String, marks: [Mark]
    public var is3D: Bool { kind == "3D" }
    public var trimester: Trimester { Trimester(week: week) }
    public static let all: [EchoPlate] = Library.load("echoes")
}

/// Comparaisons de taille : fruits, légumes ou animaux.
public enum SizeKind: String, CaseIterable, Codable, Sendable, Identifiable { case fruit, vegetable = "legume", animal
    public var id: String { rawValue }
    public var title: String { switch self { case .fruit: "Fruits"; case .vegetable: "Légumes"; case .animal: "Animaux" } }
}
public struct SizeItem: Codable, Equatable, Sendable, Identifiable {
    public let kind: SizeKind, from: Int, to: Int, name, art, length: String
    public var id: String { "\(kind.rawValue)-\(from)" }
}
public enum SizeGuide {
    /// Préférence enregistrée : identifiants séparés par des virgules. Sans choix, les trois familles alternent.
    public static func kinds(_ stored: String) -> [SizeKind] { let k = stored.split(separator: ",").compactMap { SizeKind(rawValue: String($0)) }; return k.isEmpty ? SizeKind.allCases : k }
    static let items: [SizeItem] = Library.load("sizes")
    public static func item(_ kind: SizeKind, week: Int) -> SizeItem? { items.first { $0.kind == kind && $0.from <= week && week <= $0.to } }
    /// Avec plusieurs familles choisies, elles alternent d’une semaine à l’autre.
    public static func pick(_ kinds: [SizeKind], week: Int) -> SizeItem? {
        let order = SizeKind.allCases.filter(kinds.contains); guard !order.isEmpty else { return item(.fruit, week: week) }
        for i in 0..<order.count { if let x = item(order[(week + i) % order.count], week: week) { return x } }
        return item(.fruit, week: week)
    }
}

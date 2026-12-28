import Foundation

public struct WeekGuide: Codable, Identifiable, Sendable, Equatable {
    public let week: Int, title: String
    public let baby, organs, brain, senses, moves, body, symptoms, tip, food, mood, partner: String
    public var id: Int { week }
}
public struct Food: Codable, Identifiable, Sendable, Equatable {
    public enum Level: String, Codable, CaseIterable, Sendable, Identifiable { case ok, care, avoid
        public var id: String { rawValue }
        public var title: String { switch self { case .ok: "Conseillé ou possible"; case .care: "Avec précaution"; case .avoid: "À éviter" } }
        public var short: String { switch self { case .ok: "Oui"; case .care: "Prudence"; case .avoid: "Éviter" } }
    }
    public let name, group: String, level: Level, advice, ref, aliases: String
    public var id: String { name }
}
public struct BabyName: Codable, Identifiable, Sendable, Equatable, Hashable {
    public enum Sex: String, Codable, Sendable { case f, m, x }
    public let name: String, sex: Sex, origin, meaning: String
    public var id: String { name }
}
public struct Article: Codable, Identifiable, Sendable, Equatable, Hashable {
    public let id, section, icon, title, summary, body, ref: String
    public var paragraphs: [String] { body.components(separatedBy: "¶") }
}
public struct ChecklistTemplate: Codable, Sendable, Equatable { public let list, group, title: String }
public struct DailyTip: Codable, Sendable, Equatable { public let from, to, text, ref: String
    func applies(_ week: Int) -> Bool { (Int(from)!...Int(to)!).contains(week) }
}

public enum ChecklistKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case bag, shopping, room, birthplan, admin, questions, people, partner
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .bag: "Valise de maternité"
        case .shopping: "Achats pour bébé"
        case .room: "Chambre de bébé"
        case .birthplan: "Projet de naissance"
        case .admin: "Démarches"
        case .questions: "Questions au médecin"
        case .people: "Personnes à prévenir"
        case .partner: "Ma liste de parent"
        }
    }
}

/// Contenus embarqués : aucune connexion n’est nécessaire.
public enum Library {
    static func load<T: Decodable>(_ name: String) -> [T] {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json"), let data = try? Data(contentsOf: url), let v = try? JSONDecoder().decode([T].self, from: data) else {
            assertionFailure("Contenu illisible : \(name)"); return []
        }
        return v
    }
    public static let weeks: [WeekGuide] = load("weeks")
    public static let foods: [Food] = load("foods")
    public static let names: [BabyName] = load("names")
    public static let articles: [Article] = load("articles")
    public static let checklists: [ChecklistTemplate] = load("checklists")
    public static let tips: [DailyTip] = load("tips")

    public static func week(_ n: Int) -> WeekGuide { weeks[min(42, max(1, n)) - 1] }
    /// Conseil du jour : stable toute la journée, différent le lendemain.
    public static func tip(for status: Pregnancy.Status) -> DailyTip? {
        let pool = tips.filter { $0.applies(status.guideWeek) }
        return pool.isEmpty ? nil : pool[max(0, status.elapsed) % pool.count]
    }

    /// Mots de liaison ignorés : « œufs au plat » se cherche comme « œufs plat ».
    private static let stopWords: Set<String> = ["a", "au", "aux", "d", "de", "des", "du", "en", "et", "l", "la", "le", "les", "un", "une"]
    private static func score(_ query: String, title: String, extra: String) -> Int? {
        let all = Format.searchKey(query).split(separator: " ").map(String.init), useful = all.filter { !stopWords.contains($0) }
        let words = useful.isEmpty ? all : useful
        guard !words.isEmpty else { return 0 }
        let t = Format.searchKey(title).split(separator: " ").map(String.init), e = Format.searchKey(extra).split(separator: " ").map(String.init)
        var total = 0
        for w in words {
            let stem = w.count > 3 && (w.hasSuffix("s") || w.hasSuffix("x")) ? String(w.dropLast()) : w
            if t.contains(w) || t.contains(stem) { total += 10 } else if t.contains(where: { $0.hasPrefix(stem) }) { total += 6 }
            else if e.contains(w) || e.contains(stem) { total += 4 } else if stem.count >= 3, e.contains(where: { $0.hasPrefix(stem) }) { total += 2 }
            else if stem.count >= 5, (t + e).contains(where: { distance1($0, stem) }) { total += 1 } else { return nil }
        }
        return total
    }
    /// Vrai si une seule lettre diffère (faute de frappe courante).
    static func distance1(_ a: String, _ b: String) -> Bool {
        let x = Array(a), y = Array(b)
        guard abs(x.count - y.count) <= 1 else { return false }
        var i = 0; while i < min(x.count, y.count), x[i] == y[i] { i += 1 }
        let rx = x.count > y.count ? x[(i + 1)...] : x.count == y.count ? x.dropFirst(i + 1) : x[i...]
        let ry = y.count > x.count ? y[(i + 1)...] : x.count == y.count ? y.dropFirst(i + 1) : y[i...]
        return Array(rx) == Array(ry)
    }
    private static func rank<T>(_ items: [T], _ q: String, _ f: (T) -> (String, String)) -> [T] {
        items.enumerated().compactMap { i, x in let (t, e) = f(x); return score(q, title: t, extra: e).map { (x, $0, i) } }.sorted { ($1.1, $0.2) < ($0.1, $1.2) }.map(\.0)
    }
    public static func searchFoods(_ q: String) -> [Food] { rank(foods, q) { ($0.name, $0.aliases + " " + $0.group) } }
    public static func searchArticles(_ q: String) -> [Article] { rank(articles, q) { ($0.title, $0.summary + " " + $0.section + " " + $0.body) } }
    public static func searchNames(_ q: String) -> [BabyName] {
        let k = Format.searchKey(q)
        return k.isEmpty ? names : names.filter { Format.searchKey($0.name).hasPrefix(k) } + names.filter { let n = Format.searchKey($0.name); return !n.hasPrefix(k) && (n.contains(k) || Format.searchKey($0.meaning).contains(k) || Format.searchKey($0.origin) == k) }
    }
}

public struct WarningSign: Identifiable, Sendable, Equatable {
    public enum Urgency: Int, Sendable { case emergency, maternity, soon }
    public let id: String, title: String, detail: String, urgency: Urgency, reference: String
    public static let all: [WarningSign] = [
        .init(id: "sang", title: "Saignement abondant ou douleur violente", detail: "Saignement important, douleur brutale du ventre, malaise ou perte de connaissance.", urgency: .emergency, reference: "saignements"),
        .init(id: "convulsion", title: "Convulsions, difficulté à respirer, douleur dans la poitrine", detail: "Appelez immédiatement les secours, à n’importe quel terme.", urgency: .emergency, reference: "preeclampsie"),
        .init(id: "mouvements", title: "Bébé bouge moins, ou plus du tout", detail: "Une baisse nette par rapport à ses habitudes doit être contrôlée le jour même, y compris la nuit.", urgency: .maternity, reference: "has2005"),
        .init(id: "eaux", title: "Perte de liquide", detail: "Un écoulement clair, vert ou brun peut être du liquide amniotique. Rendez-vous à la maternité, même sans contraction.", urgency: .maternity, reference: "accouchement"),
        .init(id: "saignement", title: "Saignement, même léger", detail: "Après le premier trimestre, tout saignement est anormal. Avant, demandez un avis rapidement.", urgency: .maternity, reference: "saignements"),
        .init(id: "tete", title: "Maux de tête, vision trouble, gonflement", detail: "Maux de tête intenses, taches devant les yeux, douleur en haut du ventre, visage ou mains gonflés brusquement, bourdonnements d’oreilles : ces signes peuvent évoquer une pré-éclampsie.", urgency: .maternity, reference: "preeclampsie"),
        .init(id: "contractions", title: "Contractions régulières ou douloureuses avant 37 SA", detail: "Appelez tout de suite, sans attendre qu’elles deviennent régulières.", urgency: .maternity, reference: "has2005"),
        .init(id: "fievre", title: "Fièvre", detail: "Une fièvre pendant la grossesse, surtout au-dessus de 38 °C, demande un avis médical sans attendre.", urgency: .maternity, reference: "infections"),
        .init(id: "choc", title: "Chute, choc ou accident", detail: "Tout choc sur le ventre doit être signalé, même si vous vous sentez bien.", urgency: .maternity, reference: "has2005"),
        .init(id: "vomissements", title: "Vomissements répétés", detail: "Impossible de garder les liquides, urines rares, perte de poids.", urgency: .soon, reference: "nausees"),
        .init(id: "urines", title: "Brûlures en urinant", detail: "Une infection urinaire se soigne facilement, mais ne doit pas attendre.", urgency: .soon, reference: "infections"),
        .init(id: "demangeaisons", title: "Démangeaisons intenses", detail: "Surtout aux paumes et aux plantes des pieds, au troisième trimestre. Une prise de sang permet de rechercher une cholestase.", urgency: .soon, reference: "cholestase"),
        .init(id: "moral", title: "Tristesse ou angoisse qui dure", detail: "Presque chaque jour depuis deux semaines. En cas d’idées suicidaires, appelez le 3114.", urgency: .soon, reference: "psy"),
    ]
}

public struct EmergencyNumber: Identifiable, Sendable, Equatable {
    public let id: String, label: String, detail: String
    public static let national: [EmergencyNumber] = [
        .init(id: "15", label: "SAMU", detail: "Urgence médicale, jour et nuit"),
        .init(id: "112", label: "Urgences européennes", detail: "Valable dans toute l’Union européenne"),
        .init(id: "18", label: "Pompiers", detail: "Secours, accident, malaise"),
        .init(id: "114", label: "Urgences par SMS", detail: "Pour les personnes sourdes, malentendantes, ou dans l’impossibilité de parler"),
        .init(id: "3114", label: "Prévention du suicide", detail: "Écoute gratuite et confidentielle, jour et nuit"),
        .init(id: "3919", label: "Violences Femmes Info", detail: "Écoute anonyme et gratuite"),
        .init(id: "3989", label: "Tabac info service", detail: "Aide à l’arrêt du tabac"),
    ]
}

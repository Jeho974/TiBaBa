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
    public let id, section, icon, title, summary, body: String
    /// Identifiants de `Reference`, la source principale en premier.
    public let refs: [String]
    public let keywords: String
    /// Périodes concernées : « g8-14 » en semaines d’aménorrhée, « n0-12 » en semaines après la naissance.
    public let periods: [String]
    /// Date de contrôle des sources (AAAA-MM-JJ) et état de la relecture médicale.
    public let checked, validation: String
    public var ref: String { refs[0] }
    public var paragraphs: [String] { body.components(separatedBy: "¶") }
    /// Lecture à environ 200 mots par minute.
    public var minutes: Int { max(1, Int((Double(body.split(whereSeparator: \.isWhitespace).count) / 200).rounded(.up))) }
    private func fits(_ kind: Character, _ n: Int) -> Bool {
        periods.contains { p in let r = p.dropFirst().split(separator: "-").compactMap { Int($0) }; return p.first == kind && r.count == 2 && r[0] <= n && n <= r[1] }
    }
    public func fits(week: Int) -> Bool { fits("g", week) }
    public func fits(ageWeeks: Int) -> Bool { fits("n", ageWeeks) }
    public var periodText: String {
        periods.map { p in
            let r = p.dropFirst().split(separator: "-").map(String.init)
            if p.first == "g" { return p == "g1-42" ? "Toute la grossesse" : "\(r[0]) à \(r[1]) SA" }
            let a = Int(r[0])!, b = Int(r[1])!; return a == 0 ? (b < 9 ? "Les \(b) premières semaines" : "Jusqu’à \(b * 12 / 52) mois") : b < 9 ? "\(a) à \(b) semaines après la naissance" : "De \(max(1, a * 12 / 52)) à \(b * 12 / 52) mois"
        }.joined(separator: " · ")
    }
    public var theme: StoryTheme {
        switch section {
        case "Alimentation", "Allaitement", "Biberons": .food
        case "Toxoplasmose et infections", "Vaccination", "Symptômes et inconforts", "Prématurité": .prevention
        case "Sommeil", "Activité physique", "Santé mentale": .wellbeing
        case "Échographies", "Examens médicaux": .care
        case "Accouchement", "Péridurale", "Césarienne", "Préparation", "Grossesses multiples": .prepare
        case "Deuxième parent": .partner
        case "Congés", "CAF, Assurance maladie et CGSS", "La Réunion": .admin
        case "Post-partum": .mother
        case "Santé du nouveau-né": .newborn
        default: .baby
        }
    }
}
public struct ChecklistTemplate: Codable, Sendable, Equatable { public let list, group, title: String }
public struct DailyTip: Codable, Sendable, Equatable {
    public let week, day: Int, theme, text, ref: String
    public var themeTitle: String { switch theme { case "prevention": "Prévention"; case "bienetre": "Bien-être"; case "preparation": "Préparation"; case "alimentation": "Alimentation"; case "organisation": "Organisation"; case "couple": "Couple"; default: "Démarches" } }
    public var storyTheme: StoryTheme { switch theme { case "prevention": .prevention; case "bienetre": .wellbeing; case "alimentation": .food; case "couple": .partner; case "administratif": .admin; default: .prepare } }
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
    /// Conseil du jour : un texte différent pour chacun des 294 jours, indexé sur les jours d’aménorrhée écoulés.
    /// Les jours 0 à 6 (0 SA) partagent la fiche de la semaine 1 ; après 42 SA + 6 j, la semaine 42 recommence.
    public static func tip(for s: Pregnancy.Status) -> DailyTip? { tip(week: s.guideWeek, day: s.days + 1) }
    private static let tipIndex: [Int: DailyTip] = Dictionary(tips.map { ($0.week * 10 + $0.day, $0) }, uniquingKeysWith: { a, _ in a })
    public static func tip(week: Int, day: Int) -> DailyTip? { tipIndex[week * 10 + day] }
    public static func article(_ id: String) -> Article? { articleIndex[id] }
    private static let articleIndex: [String: Article] = Dictionary(articles.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    public static let articleSections: [String] = articles.reduce(into: []) { if !$0.contains($1.section) { $0.append($1.section) } }
    /// Articles proches : même rubrique ou mots-clés communs.
    public static func related(to a: Article, limit: Int = 4) -> [Article] {
        let mine = Set(Format.searchKey(a.keywords + " " + a.title).split(separator: " ").filter { $0.count > 3 })
        let scored: [(Article, Int)] = articles.filter { $0.id != a.id }.map { x in
            let theirs = Set(Format.searchKey(x.keywords + " " + x.title).split(separator: " ").filter { $0.count > 3 })
            return (x, mine.intersection(theirs).count * 3 + (x.section == a.section ? 2 : 0))
        }
        return scored.filter { $0.1 > 0 }.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.id < $1.0.id }.prefix(limit).map(\.0)
    }

    /// Mots de liaison ignorés : « œufs au plat » se cherche comme « œufs plat ».
    private static let stopWords: Set<String> = ["a", "au", "aux", "d", "de", "des", "du", "en", "et", "l", "la", "le", "les", "un", "une"]
    private static func words(_ s: String) -> [String] { Format.searchKey(s).split(separator: " ").map(String.init) }
    private static func score(_ query: String, title: String, extra: String) -> Int? { score(query, words(title), words(extra)) }
    private static func score(_ query: String, _ t: [String], _ e: [String]) -> Int? {
        let all = Format.searchKey(query).split(separator: " ").map(String.init), useful = all.filter { !stopWords.contains($0) }
        let words = useful.isEmpty ? all : useful
        guard !words.isEmpty else { return 0 }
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
    /// Mots des articles, préparés une seule fois : la recherche suit chaque lettre saisie.
    private static let articleKeys: [(title: [String], rest: [String], key: String, section: String, keywords: String)] = articles.map { (words($0.title + " " + $0.keywords), words($0.summary + " " + $0.section + " " + $0.body), Format.searchKey($0.title), Format.searchKey($0.section), Format.searchKey($0.keywords)) }
    /// Le titre et la rubrique passent avant les mots-clés, puis le texte.
    public static func searchArticles(_ q: String) -> [Article] {
        let k = Format.searchKey(q)
        let found = articles.indices.compactMap { i in score(q, articleKeys[i].title, articleKeys[i].rest).map { (i, $0) } }.sorted { ($1.1, $0.0) < ($0.1, $1.0) }.map(\.0)
        guard !k.isEmpty else { return found.map { articles[$0] } }
        func bonus(_ i: Int) -> Int { let a = articleKeys[i]; return (a.key.contains(k) ? 2 : 0) + (a.section.contains(k) ? 2 : 0) + (a.keywords.contains(k) ? 1 : 0) }
        return found.enumerated().map { ($1, bonus($1), $0) }.sorted { ($1.1, $0.2) < ($0.1, $1.2) }.map { articles[$0.0] }
    }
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
        .init(id: "fievre", title: "Fièvre", detail: "Une fièvre pendant la grossesse, surtout au-dessus de 38\u{00A0}°C, demande un avis médical sans attendre.", urgency: .maternity, reference: "infections"),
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

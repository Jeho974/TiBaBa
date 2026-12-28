import Foundation

public enum StoryTheme: String, CaseIterable, Codable, Sendable, Identifiable {
    case baby, mother, wellbeing, prevention, food, care, prepare, partner, admin, newborn
    public var id: String { rawValue }
    public var title: String { switch self { case .baby: "Bébé"; case .mother: "Vous"; case .wellbeing: "Bien-être"; case .prevention: "Prévention"; case .food: "Alimentation"; case .care: "Rendez-vous"; case .prepare: "Préparation"; case .partner: "Deuxième parent"; case .admin: "Démarches"; case .newborn: "Nouveau-né" } }
    public var art: String { switch self { case .baby, .newborn: "tool-pieds"; case .mother: "tool-lotus"; case .wellbeing: "tool-lune"; case .prevention: "tool-cloche"; case .food: "tool-assiette"; case .care: "tool-calendrier"; case .prepare: "tool-valise"; case .partner: "tool-coeurs"; case .admin: "tool-dossier" } }
}
public struct StoryPage: Equatable, Sendable {
    public let title: String, text: String
    /// Nom d’une illustration, ou « semaine » pour le bébé de la semaine.
    public let art: String
}
public struct Story: Equatable, Sendable, Identifiable {
    public let id: String, theme: StoryTheme, title: String, week: Int, pages: [StoryPage], ref: String
    /// Article complet correspondant, s’il existe.
    public let article: String?
    /// Texte partageable : uniquement du contenu général, jamais une donnée personnelle.
    public var shareText: String { ([title] + pages.map { ($0.title.isEmpty || $0.title == title ? "" : $0.title + "\n") + $0.text } + [Reference.get(ref).map { "Source : \($0.publisher), \($0.title)" } ?? "", "TiBaBa informe sans remplacer un professionnel de santé."]).filter { !$0.isEmpty }.joined(separator: "\n\n") }
}

/// Compose les histoires du jour à partir des contenus déjà sourcés de l’app. Un identifiant suffit à retrouver une histoire, même des mois plus tard.
public enum Stories {
    public static func daily(for s: Pregnancy.Status) -> [Story] {
        let w = s.guideWeek, d = s.days, seed = max(0, s.elapsed)
        var ids = ["bebe:\(w):\(d)", "conseil:\(w):\(d + 1)", d % 2 == 0 || Library.tip(for: s)?.theme == "alimentation" ? "maman:\(w)" : "table:\(w)"]
        for (i, t) in [StoryTheme.prevention, .wellbeing, .prepare, .partner, .admin, .care].enumerated() where (seed + i) % 3 != 2 {
            let pool = articles(theme: t, week: w); if !pool.isEmpty { ids.append("art:" + pool[(seed / 2 + i) % pool.count].id) }
        }
        return unique(ids)
    }
    public static func daily(ageDays: Int) -> [Story] {
        let w = max(0, ageDays) / 7
        var ids: [String] = []
        for (i, t) in [StoryTheme.newborn, .mother, .food, .prevention, .partner, .admin, .wellbeing].enumerated() where i < 4 || (ageDays + i) % 2 == 0 {
            let pool = Library.articles.filter { $0.fits(ageWeeks: w) && $0.theme == t }; if !pool.isEmpty { ids.append("art:" + pool[(ageDays + i) % pool.count].id) }
        }
        return unique(ids)
    }
    /// Une histoire par thème et par jour.
    private static func unique(_ ids: [String]) -> [Story] { var seen = Set<String>(); var themes = Set<StoryTheme>(); return ids.filter { seen.insert($0).inserted }.compactMap(resolve).filter { themes.insert($0.theme).inserted } }
    private static func articles(theme: StoryTheme, week: Int) -> [Article] { Library.articles.filter { $0.fits(week: week) && $0.theme == theme } }

    public static func resolve(_ id: String) -> Story? {
        let p = id.split(separator: ":").map(String.init); guard p.count >= 2 else { return nil }
        if p[0] == "art" {
            guard let a = Library.articles.first(where: { $0.id == p[1] }) else { return nil }
            let art = a.theme.art
            return Story(id: id, theme: a.theme, title: a.title, week: 0, pages: [.init(title: a.title, text: a.summary, art: art)] + a.paragraphs.prefix(5).map { .init(title: "", text: $0, art: art) }, ref: a.ref, article: a.id)
        }
        guard let w = Int(p[1]), (1...42).contains(w) else { return nil }
        let g = Library.week(w)
        switch p[0] {
        case "bebe":
            guard p.count == 3, let d = Int(p[2]), (0...6).contains(d) else { return nil }
            let organs: [Organ] = [.heart, .brain, .lungs, .digestive, .kidneys, .skeleton, .senses], o = organs[d]
            let facets = [("Ses organes", g.organs), ("Son cerveau", g.brain), ("Ses sens", g.senses), ("Ses mouvements", g.moves)], f = facets[d % 4]
            var pages = [StoryPage(title: g.title, text: g.baby, art: "semaine"), .init(title: f.0, text: f.1, art: "semaine")]
            if let x = Anatomy.stage(o, week: w) { pages.append(.init(title: o.title, text: x.text, art: "semaine")) }
            let size = Growth.at(week: w); if let l = size.lengthText, let c = SizeGuide.pick(SizeKind.allCases, week: w + d) { pages.append(.init(title: "Sa taille", text: "Environ \(l) \(size.measure.label), en moyenne. Un peu comme \(c.name).", art: c.art)) }
            return Story(id: id, theme: .baby, title: "Bébé à \(w) SA", week: w, pages: pages, ref: "premiersjours", article: nil)
        case "maman":
            return Story(id: id, theme: .mother, title: "Vous, cette semaine", week: w, pages: [.init(title: "Votre corps", text: g.body, art: "tool-lotus"), .init(title: "Ce que vous pouvez ressentir", text: g.symptoms, art: "tool-lune"), .init(title: "Votre moral", text: g.mood, art: "tool-coeurs")], ref: "bienetre", article: nil)
        case "table":
            return Story(id: id, theme: .food, title: "À table", week: w, pages: [.init(title: "Cette semaine", text: g.food, art: "tool-assiette"), .init(title: "Une idée simple", text: g.tip, art: "tool-lotus")], ref: "bienetre", article: nil)
        case "conseil":
            guard p.count == 3, let d = Int(p[2]), let t = Library.tip(week: w, day: d) else { return nil }
            return Story(id: id, theme: t.storyTheme, title: "Le conseil du jour", week: w, pages: [.init(title: t.themeTitle, text: t.text, art: t.storyTheme.art)], ref: t.ref, article: nil)
        default: return nil
        }
    }
}

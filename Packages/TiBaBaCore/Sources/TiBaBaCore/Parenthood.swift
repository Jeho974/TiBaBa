import Foundation

/// Étape de vie suivie par l’app. Elle ne change que sur décision de la personne, jamais d’après une date.
public enum Phase: String, Codable, Sendable { case pregnancy, parent }
public enum BirthMode: String, Codable, CaseIterable, Sendable, Identifiable { case unspecified = "", vaginal, cesarean
    public var id: String { rawValue }
    public var title: String { switch self { case .unspecified: "Non précisé"; case .vaginal: "Voie basse"; case .cesarean: "Césarienne" } }
}
/// Pertes de sang décrites par la mère. Une échelle de mots, sans seuil ni interprétation.
public enum Bleeding: String, Codable, CaseIterable, Sendable, Identifiable { case none, light, medium, heavy
    public var id: String { rawValue }
    public var title: String { switch self { case .none: "Aucune"; case .light: "Légères"; case .medium: "Moyennes"; case .heavy: "Abondantes" } }
}

extension Backup {
    /// Contenu de la version 3 : enfants, soins, récupération et grossesses archivées.
    public struct Parenthood: Codable, Equatable, Sendable {
        public var phase = Phase.pregnancy, activeChild = "", birthMode = BirthMode.unspecified
        public var children: [Child] = [], archives: [Archive] = []
        public var feeds: [Feed] = [], diapers: [Diaper] = [], sleeps: [Sleep] = [], growth: [GrowthPoint] = [], doses: [Dose] = [], recovery: [Recovery] = [], stories: [Viewed] = []
        public init() {}
        public var careCount: Int { feeds.count + diapers.count + sleeps.count + growth.count + doses.count + recovery.count }

        public struct Child: Codable, Equatable, Sendable {
            public var uid: String, name: String, sex: String, birth: Day, birthMinutes: Int?, due: Day?, grams: Int?, millimeters: Int?, headMm: Int?, info: String, archive: String, order: Int, photo: Data?
            public init(uid: String, name: String, sex: String, birth: Day, birthMinutes: Int? = nil, due: Day? = nil, grams: Int? = nil, millimeters: Int? = nil, headMm: Int? = nil, info: String = "", archive: String = "", order: Int = 0, photo: Data? = nil) { self.uid = uid; self.name = name; self.sex = sex; self.birth = birth; self.birthMinutes = birthMinutes; self.due = due; self.grams = grams; self.millimeters = millimeters; self.headMm = headMm; self.info = info; self.archive = archive; self.order = order; self.photo = photo }
        }
        /// Grossesse terminée. Le journal, les photos et les rendez-vous restent à leur place : seules la datation et les listes sont copiées ici.
        public struct Archive: Codable, Equatable, Sendable {
            public var uid: String, pregnancy: Pregnancy, endedOn: Day, babyName: String, checks: [Check]
            public init(uid: String, pregnancy: Pregnancy, endedOn: Day, babyName: String, checks: [Check]) { self.uid = uid; self.pregnancy = pregnancy; self.endedOn = endedOn; self.babyName = babyName; self.checks = checks }
        }
        public struct Feed: Codable, Equatable, Sendable {
            public var child: String, sample: FeedSample, milk: String, note: String
            public init(child: String, sample: FeedSample, milk: String = "", note: String = "") { self.child = child; self.sample = sample; self.milk = milk; self.note = note }
        }
        public struct Diaper: Codable, Equatable, Sendable { public var child: String, sample: DiaperSample, note: String; public init(child: String, sample: DiaperSample, note: String = "") { self.child = child; self.sample = sample; self.note = note } }
        public struct Sleep: Codable, Equatable, Sendable { public var child: String, sample: SleepSample, note: String; public init(child: String, sample: SleepSample, note: String = "") { self.child = child; self.sample = sample; self.note = note } }
        public struct GrowthPoint: Codable, Equatable, Sendable { public var child: String, date: Date, grams: Int?, millimeters: Int?, headMm: Int?, note: String; public init(child: String, date: Date, grams: Int? = nil, millimeters: Int? = nil, headMm: Int? = nil, note: String = "") { self.child = child; self.date = date; self.grams = grams; self.millimeters = millimeters; self.headMm = headMm; self.note = note } }
        /// Dose ou examen noté. `key` suit `VaccineDue.id`, ou « exam:… » pour un examen de l’enfant.
        public struct Dose: Codable, Equatable, Sendable { public var child: String, key: String, date: Date, note: String; public init(child: String, key: String, date: Date, note: String = "") { self.child = child; self.key = key; self.date = date; self.note = note } }
        public struct Recovery: Codable, Equatable, Sendable {
            public var date: Date, mood: Int?, fatigue: Int?, pain: Int?, sleepHours: Double?, bleeding: Bleeding?, discomforts: [String], note: String
            public init(date: Date, mood: Int? = nil, fatigue: Int? = nil, pain: Int? = nil, sleepHours: Double? = nil, bleeding: Bleeding? = nil, discomforts: [String] = [], note: String = "") { self.date = date; self.mood = mood; self.fatigue = fatigue; self.pain = pain; self.sleepHours = sleepHours; self.bleeding = bleeding; self.discomforts = discomforts; self.note = note }
        }
        public struct Viewed: Codable, Equatable, Sendable { public var key: String, date: Date; public init(key: String, date: Date) { self.key = key; self.date = date } }

        func validate() throws {
            func check(_ ok: Bool, _ what: String) throws { if !ok { throw ReadError.invalid(what) } }
            func within(_ v: Int?, _ r: ClosedRange<Int>) -> Bool { v.map(r.contains) ?? true }
            let era = Date(timeIntervalSince1970: 946_684_800)...Date(timeIntervalSince1970: 4_102_444_800)
            let ids = Set(children.map(\.uid))
            try check(ids.count == children.count && !ids.contains(""), "enfants en double")
            try check(phase == .pregnancy || !children.isEmpty, "enfant absent")
            try check(activeChild.isEmpty || ids.contains(activeChild), "enfant actif")
            try check(children.allSatisfy { within($0.birthMinutes, 0...1439) && within($0.grams, InfantBounds.grams) && within($0.millimeters, InfantBounds.millimeters) && within($0.headMm, InfantBounds.headMm) && ($0.photo.map { !$0.isEmpty } ?? true) }, "enfants")
            try check(Set(archives.map(\.uid)).count == archives.count, "grossesses archivées")
            try check((feeds.map(\.child) + diapers.map(\.child) + sleeps.map(\.child) + growth.map(\.child) + doses.map(\.child)).allSatisfy(ids.contains), "soins sans enfant")
            try check(feeds.allSatisfy { era.contains($0.sample.start) && $0.sample.end >= $0.sample.start && $0.sample.left >= 0 && $0.sample.right >= 0 && within($0.sample.ml, InfantBounds.bottleMl) }, "repas")
            try check(diapers.allSatisfy { era.contains($0.sample.date) }, "changes")
            try check(sleeps.allSatisfy { era.contains($0.sample.start) && $0.sample.end >= $0.sample.start && $0.sample.duration <= 86_400 && $0.sample.wakes >= 0 }, "sommeil")
            try check(growth.allSatisfy { era.contains($0.date) && within($0.grams, InfantBounds.grams) && within($0.millimeters, InfantBounds.millimeters) && within($0.headMm, InfantBounds.headMm) }, "croissance")
            try check(doses.allSatisfy { era.contains($0.date) && !$0.key.isEmpty }, "vaccins")
            try check(recovery.allSatisfy { era.contains($0.date) && within($0.mood, 1...5) && within($0.fatigue, 0...5) && within($0.pain, 0...5) && ($0.sleepHours.map(InfantBounds.sleepHours.contains) ?? true) }, "récupération")
        }
    }

    /// Soins au format CSV, un événement par ligne.
    public func careCSV(timeZone: TimeZone = .current) -> String {
        guard let p = parenthood else { return "" }
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.timeZone = timeZone; f.dateFormat = "yyyy-MM-dd HH:mm"
        let names = Dictionary(p.children.map { ($0.uid, $0.name.isEmpty ? "Enfant \($0.order + 1)" : $0.name) }, uniquingKeysWith: { a, _ in a })
        var rows: [(Date, [String])] = []
        for x in p.feeds { let s = x.sample; let what = s.kind == .bottle ? "\(s.ml.map { "\($0) ml" } ?? "")" + (x.milk.isEmpty ? "" : " \(x.milk)") : "gauche \(CareStats.hours(s.left)), droite \(CareStats.hours(s.right))"; rows.append((s.start, [names[x.child] ?? "", s.kind.title, f.string(from: s.start), f.string(from: s.end), what, x.note])) }
        for x in p.diapers { rows.append((x.sample.date, [names[x.child] ?? "", "Change", f.string(from: x.sample.date), "", x.sample.kind.title, x.note])) }
        for x in p.sleeps { rows.append((x.sample.start, [names[x.child] ?? "", x.sample.kind.title, f.string(from: x.sample.start), f.string(from: x.sample.end), CareStats.hours(x.sample.duration), x.note])) }
        for x in p.growth { rows.append((x.date, [names[x.child] ?? "", "Mesure", f.string(from: x.date), "", [x.grams.map { "\($0) g" }, x.millimeters.map { Format.decimal(Double($0) / 10, 1) + " cm" }, x.headMm.map { "tête " + Format.decimal(Double($0) / 10, 1) + " cm" }].compactMap { $0 }.joined(separator: ", "), x.note])) }
        return "\u{FEFF}" + (["Enfant;Type;Début;Fin;Détail;Note"] + rows.sorted { $0.0 < $1.0 }.map { $0.1.map(Self.escape).joined(separator: ";") }).joined(separator: "\r\n") + "\r\n"
    }
}

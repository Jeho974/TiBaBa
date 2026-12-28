import Foundation

/// Données minimales partagées avec les widgets. Aucun prénom ni donnée du journal.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var pregnancy: Pregnancy
    public var nextAppointmentTitle: String?
    public var nextAppointmentDate: Date?
    public var hideDetails: Bool
    /// Après la naissance. Absent pendant la grossesse et dans les fichiers écrits avant la version 2.
    public var baby: BabyGlance?
    /// Familles de comparaison choisies pour le widget de taille.
    public var sizes: [SizeKind]?
    public init(pregnancy: Pregnancy, nextAppointmentTitle: String? = nil, nextAppointmentDate: Date? = nil, hideDetails: Bool = false, baby: BabyGlance? = nil, sizes: [SizeKind]? = nil) {
        self.pregnancy = pregnancy; self.nextAppointmentTitle = nextAppointmentTitle; self.nextAppointmentDate = nextAppointmentDate; self.hideDetails = hideDetails; self.baby = baby; self.sizes = sizes
    }
}
/// Derniers soins montrés par le widget « Bébé ». Le prénom n’y figure jamais, et `showCare` demande un accord explicite.
public struct BabyGlance: Codable, Equatable, Sendable {
    public var birth: Day, showCare: Bool
    public var lastFeed: Date?, nextSide: BreastSide?, lastDiaper: Date?, asleepSince: Date?
    public init(birth: Day, showCare: Bool, lastFeed: Date? = nil, nextSide: BreastSide? = nil, lastDiaper: Date? = nil, asleepSince: Date? = nil) { self.birth = birth; self.showCare = showCare; self.lastFeed = showCare ? lastFeed : nil; self.nextSide = showCare ? nextSide : nil; self.lastDiaper = showCare ? lastDiaper : nil; self.asleepSince = showCare ? asleepSince : nil }
}


/// Fichier d’export et de sauvegarde. `schema` permet de relire les anciennes versions.
/// Tout champ ajouté après la version 1 est facultatif, pour que les anciens fichiers restent lisibles.
public struct Backup: Codable, Equatable, Sendable {
    public static let currentSchema = 3
    public var schema = Backup.currentSchema
    public var exportedAt: Date
    public var pregnancy: Pregnancy?
    public var parentName = "", partnerName = "", babyName = ""
    public var appointments: [Appointment] = []
    public var journal: [Journal] = []
    public var kicks: [Kick] = []
    public var contractions: [ContractionSample] = []
    public var checklists: [Check] = []
    public var favoriteNames: [String] = []
    // Version 2 : sauvegarde complète.
    public var family: Family?
    public var settings: Settings?
    /// Cœurs attribués aux prénoms, dans l’ordre de `favoriteNames`.
    public var nameRatings: [Int]?
    /// Photos qui n’appartiennent à aucune page du journal.
    public var loosePhotos: [Photo]?
    public var scans: [Scan]?
    public var saved: [Saved]?
    // Version 3 : après la naissance.
    public var parenthood: Parenthood?

    public struct Family: Codable, Equatable, Sendable {
        public var babySex: String, childrenAlready: Int, inReunion: Bool, maternityPhone: String, previousDatings: [Pregnancy]
        public init(babySex: String, childrenAlready: Int, inReunion: Bool, maternityPhone: String, previousDatings: [Pregnancy]) { self.babySex = babySex; self.childrenAlready = childrenAlready; self.inReunion = inReunion; self.maternityPhone = maternityPhone; self.previousDatings = previousDatings }
    }
    /// Réglages de l’app. Calendrier et Santé dépendent d’autorisations propres à chaque iPhone et n’en font pas partie.
    public struct Settings: Codable, Equatable, Sendable {
        public var appearance: String, weekly: Bool, discreet: Bool, reminders: Bool, lock: Bool
        /// Personnalisation du bébé 3D et comparaisons de taille : version 3.
        public var extras: [String: String]?
        public init(appearance: String, weekly: Bool, discreet: Bool, reminders: Bool, lock: Bool) { self.appearance = appearance; self.weekly = weekly; self.discreet = discreet; self.reminders = reminders; self.lock = lock }
    }
    public struct Photo: Codable, Equatable, Sendable { public var kind: String, date: Date, caption: String, data: Data; public init(kind: String, date: Date, caption: String, data: Data) { self.kind = kind; self.date = date; self.caption = caption; self.data = data } }
    public struct File: Codable, Equatable, Sendable { public var name: String, isImage: Bool, data: Data; public init(name: String, isImage: Bool, data: Data) { self.name = name; self.isImage = isImage; self.data = data } }
    public struct Scan: Codable, Equatable, Sendable {
        public var date: Date, grams: Int?, headMm: Int?, abdomenMm: Int?, femurMm: Int?, note: String
        public init(date: Date, grams: Int?, headMm: Int?, abdomenMm: Int?, femurMm: Int?, note: String) { self.date = date; self.grams = grams; self.headMm = headMm; self.abdomenMm = abdomenMm; self.femurMm = femurMm; self.note = note }
    }
    public struct Saved: Codable, Equatable, Sendable { public var kind: String, key: String; public init(kind: String, key: String) { self.kind = kind; self.key = key } }

    public struct Appointment: Codable, Equatable, Sendable {
        public var title: String, date: Date, category: String, place: String, notes: String, done: Bool
        /// Étape du suivi, rappel en minutes (`nil` sans rappel), identifiants et documents : version 2.
        public var stepID: String?, reminder: Int?, uid: String?, eventID: String?, files: [File]?
        public init(title: String, date: Date, category: String, place: String, notes: String, done: Bool) { self.title = title; self.date = date; self.category = category; self.place = place; self.notes = notes; self.done = done }
    }
    public struct Journal: Codable, Equatable, Sendable {
        public var date: Date, weightKg: Double?, systolic: Int?, diastolic: Int?, sleepHours: Double?, mood: Int?, energy: Int?, fatigue: Int?, nausea: Int?, pain: Int?, symptoms: [String], note: String, isMemory: Bool
        public var photos: [Photo]?
        public init(date: Date, weightKg: Double? = nil, systolic: Int? = nil, diastolic: Int? = nil, sleepHours: Double? = nil, mood: Int? = nil, energy: Int? = nil, fatigue: Int? = nil, nausea: Int? = nil, pain: Int? = nil, symptoms: [String] = [], note: String = "", isMemory: Bool = false) {
            self.date = date; self.weightKg = weightKg; self.systolic = systolic; self.diastolic = diastolic; self.sleepHours = sleepHours; self.mood = mood; self.energy = energy; self.fatigue = fatigue; self.nausea = nausea; self.pain = pain; self.symptoms = symptoms; self.note = note; self.isMemory = isMemory
        }
    }
    public struct Kick: Codable, Equatable, Sendable { public var start: Date, end: Date, times: [Date]; public init(start: Date, end: Date, times: [Date]) { self.start = start; self.end = end; self.times = times } }
    public struct Check: Codable, Equatable, Sendable { public var list: String, title: String, done: Bool, group: String?, custom: Bool?; public init(list: String, title: String, done: Bool, group: String? = nil, custom: Bool? = nil) { self.list = list; self.title = title; self.done = done; self.group = group; self.custom = custom } }

    public init(exportedAt: Date) { self.exportedAt = exportedAt }

    public enum ReadError: Error, Equatable { case unreadable, newerVersion, invalid(String) }
    public func json() throws -> Data {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]; return try e.encode(self)
    }
    public static func read(_ data: Data) throws -> Backup {
        struct Head: Decodable { let schema: Int }
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        guard let head = try? d.decode(Head.self, from: data) else { throw ReadError.unreadable }
        guard head.schema <= currentSchema else { throw ReadError.newerVersion }
        let b: Backup
        do { b = try d.decode(Backup.self, from: data) } catch { throw ReadError.unreadable }
        try b.validate(); return b
    }

    public var photoCount: Int { (loosePhotos?.count ?? 0) + journal.reduce(0) { $0 + ($1.photos?.count ?? 0) } }
    public var fileCount: Int { appointments.reduce(0) { $0 + ($1.files?.count ?? 0) } }
    /// Les fichiers de la première version ne contiennent ni photos, ni documents, ni réglages.
    public var isPartial: Bool { schema < 2 }
    public var contents: String {
        var parts = [Format.plural(appointments.count, "rendez-vous", "rendez-vous"), Format.plural(journal.count, "page de journal", "pages de journal"), Format.plural(photoCount, "photo"), Format.plural(fileCount, "document")]
        if let p = parenthood, !p.children.isEmpty { parts += [Format.plural(p.children.count, "enfant"), Format.plural(p.careCount, "soin noté", "soins notés")] }
        return parts.joined(separator: ", ")
    }

    /// Contrôle le contenu avant toute modification de la base. Bornes de vraisemblance, sans jugement médical.
    public func validate() throws {
        func check(_ ok: Bool, _ what: String) throws { if !ok { throw ReadError.invalid(what) } }
        func within(_ v: Int?, _ r: ClosedRange<Int>) -> Bool { v.map(r.contains) ?? true }
        let era = Date(timeIntervalSince1970: 946_684_800)...Date(timeIntervalSince1970: 4_102_444_800)
        try check(pregnancy != nil, "datation absente")
        try check(appointments.allSatisfy { era.contains($0.date) && within($0.reminder, 0...100_000) }, "rendez-vous")
        try check(appointments.allSatisfy { ($0.files ?? []).allSatisfy { !$0.data.isEmpty } }, "documents")
        let ids = appointments.compactMap(\.uid); try check(Set(ids).count == ids.count, "rendez-vous en double")
        for j in journal {
            try check(era.contains(j.date) && (j.weightKg.map { (30...250).contains($0) } ?? true) && within(j.systolic, 60...260) && within(j.diastolic, 30...160) && (j.sleepHours.map { (0...24).contains($0) } ?? true), "journal")
            try check([j.mood, j.energy, j.fatigue, j.nausea, j.pain].allSatisfy { within($0, 0...5) }, "journal")
        }
        let photos = (loosePhotos ?? []) + journal.flatMap { $0.photos ?? [] }
        try check(photos.allSatisfy { !$0.data.isEmpty && era.contains($0.date) }, "photos")
        try check(kicks.allSatisfy { $0.end >= $0.start && era.contains($0.start) }, "mouvements")
        try check(contractions.allSatisfy { $0.end >= $0.start && era.contains($0.start) }, "contractions")
        try check(nameRatings.map { $0.count == favoriteNames.count && $0.allSatisfy { (1...3).contains($0) } } ?? true, "prénoms")
        try check((scans ?? []).allSatisfy { era.contains($0.date) && within($0.grams, 1...8000) && within($0.headMm, 1...500) && within($0.abdomenMm, 1...600) && within($0.femurMm, 1...150) }, "échographies")
        try parenthood?.validate()
    }

    /// Journal au format CSV (séparateur « ; », décimales à virgule) lisible par Numbers et Excel en français.
    public func journalCSV(timeZone: TimeZone = .current) -> String {
        func n(_ v: Int?) -> String { v.map(String.init) ?? "" }
        func d(_ v: Double?) -> String { v.map { Format.decimal($0, 1) } ?? "" }
        var rows = ["Date;Poids (kg);Systolique;Diastolique;Sommeil (h);Humeur;Énergie;Fatigue;Nausées;Douleur;Symptômes;Note"]
        for j in journal.sorted(by: { $0.date < $1.date }) {
            rows.append([Day(j.date, timeZone: timeZone).formatted(.iso), d(j.weightKg), n(j.systolic), n(j.diastolic), d(j.sleepHours), n(j.mood), n(j.energy), n(j.fatigue), n(j.nausea), n(j.pain), Self.escape(j.symptoms.joined(separator: ", ")), Self.escape(j.note)].joined(separator: ";"))
        }
        return "\u{FEFF}" + rows.joined(separator: "\r\n") + "\r\n"
    }
    /// Échappe les séparateurs et neutralise les cellules interprétées comme des formules.
    static func escape(_ s: String) -> String {
        var t = s
        if let f = t.first, "=+-@".contains(f) { t = "'" + t }
        return t.contains(where: { ";\"\n\r".contains($0) || $0 == "\r\n" }) ? "\"" + t.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : t
    }
}

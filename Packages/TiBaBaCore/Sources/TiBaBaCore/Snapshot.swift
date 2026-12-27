import Foundation

/// Données minimales partagées avec les widgets. Aucun prénom ni donnée du journal.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var pregnancy: Pregnancy
    public var nextAppointmentTitle: String?
    public var nextAppointmentDate: Date?
    public var hideDetails: Bool
    public init(pregnancy: Pregnancy, nextAppointmentTitle: String? = nil, nextAppointmentDate: Date? = nil, hideDetails: Bool = false) {
        self.pregnancy = pregnancy; self.nextAppointmentTitle = nextAppointmentTitle; self.nextAppointmentDate = nextAppointmentDate; self.hideDetails = hideDetails
    }
}

/// Fichier d’export et de sauvegarde. `schema` permet de relire les anciennes versions.
public struct Backup: Codable, Equatable, Sendable {
    public static let currentSchema = 1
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

    public struct Appointment: Codable, Equatable, Sendable {
        public var title: String, date: Date, category: String, place: String, notes: String, done: Bool
        public init(title: String, date: Date, category: String, place: String, notes: String, done: Bool) { self.title = title; self.date = date; self.category = category; self.place = place; self.notes = notes; self.done = done }
    }
    public struct Journal: Codable, Equatable, Sendable {
        public var date: Date, weightKg: Double?, systolic: Int?, diastolic: Int?, sleepHours: Double?, mood: Int?, energy: Int?, fatigue: Int?, nausea: Int?, pain: Int?, symptoms: [String], note: String, isMemory: Bool
        public init(date: Date, weightKg: Double? = nil, systolic: Int? = nil, diastolic: Int? = nil, sleepHours: Double? = nil, mood: Int? = nil, energy: Int? = nil, fatigue: Int? = nil, nausea: Int? = nil, pain: Int? = nil, symptoms: [String] = [], note: String = "", isMemory: Bool = false) {
            self.date = date; self.weightKg = weightKg; self.systolic = systolic; self.diastolic = diastolic; self.sleepHours = sleepHours; self.mood = mood; self.energy = energy; self.fatigue = fatigue; self.nausea = nausea; self.pain = pain; self.symptoms = symptoms; self.note = note; self.isMemory = isMemory
        }
    }
    public struct Kick: Codable, Equatable, Sendable { public var start: Date, end: Date, times: [Date]; public init(start: Date, end: Date, times: [Date]) { self.start = start; self.end = end; self.times = times } }
    public struct Check: Codable, Equatable, Sendable { public var list: String, title: String, done: Bool; public init(list: String, title: String, done: Bool) { self.list = list; self.title = title; self.done = done } }

    public init(exportedAt: Date) { self.exportedAt = exportedAt }

    public enum ReadError: Error, Equatable { case unreadable, newerVersion }
    public func json() throws -> Data {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.prettyPrinted, .sortedKeys]; return try e.encode(self)
    }
    public static func read(_ data: Data) throws -> Backup {
        struct Head: Decodable { let schema: Int }
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        guard let head = try? d.decode(Head.self, from: data) else { throw ReadError.unreadable }
        guard head.schema <= currentSchema else { throw ReadError.newerVersion }
        do { return try d.decode(Backup.self, from: data) } catch { throw ReadError.unreadable }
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

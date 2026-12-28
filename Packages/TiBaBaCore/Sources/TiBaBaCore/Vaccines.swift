import Foundation

public enum VaccineKind: String, Codable, CaseIterable, Sendable, Identifiable { case required, recommended, special
    public var id: String { rawValue }
    public var title: String { switch self { case .required: "Obligatoire"; case .recommended: "Recommandé"; case .special: "Situations particulières" } }
}
public struct Vaccine: Codable, Identifiable, Sendable, Equatable {
    public let id, name, protects: String, kind: VaccineKind
    /// Âges en mois ; vide quand l’indication dépend d’une situation particulière.
    public let months: [Int]
    public let note, ref: String
}
/// Une dose du calendrier général, à un âge donné.
public struct VaccineDue: Identifiable, Equatable, Sendable, Hashable {
    public let vaccine: String, dose: Int, month: Int
    public var id: String { "\(vaccine)-\(dose)" }
}
public struct ChildExam: Codable, Identifiable, Sendable, Equatable {
    public let id, title, window, detail: String, fromDay: Int, toDay: Int
}

/// Calendrier français des vaccinations, versionné. Il présente le schéma général et ne calcule jamais de rattrapage.
public enum VaccineCalendar {
    public static let version = "2026.09"
    public static let edition = "Calendrier des vaccinations 2026, version simplifiée de Santé publique France mise à jour en septembre 2026. Contrôlé le 28 décembre 2026."
    public static let vaccines: [Vaccine] = Library.load("vaccines")
    public static let exams: [ChildExam] = Library.load("exams")
    public static func vaccine(_ id: String) -> Vaccine? { vaccines.first { $0.id == id } }
    public static let schedule: [VaccineDue] = vaccines.flatMap { v in v.months.enumerated().map { VaccineDue(vaccine: v.id, dose: $0.offset + 1, month: $0.element) } }.sorted { ($0.month, $0.vaccine) < ($1.month, $1.vaccine) }
    public static let months: [Int] = Array(Set(schedule.map(\.month))).sorted()
    public static func due(month: Int) -> [VaccineDue] { schedule.filter { $0.month == month } }
    public static func ageTitle(_ month: Int) -> String { month == 16 ? "16 à 18 mois" : month < 24 ? "\(month) mois" : "\(month / 12) ans" }
    public static func date(_ month: Int, birth: Day) -> Day { birth.adding(months: month) }
    /// Prochain âge du calendrier, ou `nil` après six ans.
    public static func next(birth: Day, on day: Day) -> Int? { months.first { date($0, birth: birth) >= day } }
    public static func exportText(name: String, birth: Day, done: [String: (date: Day, note: String)]) -> String {
        var rows = ["Vaccinations \(name.isEmpty ? "de l’enfant" : name.first.map { "aeiouyhAEIOUYHÉÈÊéèê".contains($0) } == true ? "d’\(name)" : "de \(name)")", "Date de naissance : \(birth.formatted())", ""]
        for m in months { rows.append(ageTitle(m).uppercased()); for d in due(month: m) { let v = vaccine(d.vaccine)!; let x = done[d.id]; rows.append("• \(v.name), dose \(d.dose) : " + (x.map { "noté le \($0.date.formatted())" + ($0.note.isEmpty ? "" : " (\($0.note))") } ?? "non noté")) }; rows.append("") }
        rows.append(edition); rows.append("Ce relevé personnel ne remplace pas le carnet de santé.")
        return rows.joined(separator: "\n")
    }
}

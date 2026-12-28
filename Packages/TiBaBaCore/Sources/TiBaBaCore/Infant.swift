import Foundation

/// Âge d’un enfant, calculé en jours civils : l’heure de naissance ne décale jamais le résultat.
public struct InfantAge: Equatable, Sendable {
    public let days: Int
    public let months: Int
    public init?(birth: Day, on day: Day) { guard day >= birth else { return nil }; days = day - birth; months = day.wholeMonths(since: birth) }
    public var weeks: Int { days / 7 }
    /// Jours jusqu’à deux semaines, semaines jusqu’à trois mois, puis mois et années.
    public var text: String {
        if days == 0 { return "Né aujourd’hui" }
        if days < 14 { return Format.plural(days, "jour") }
        if months < 3 { let d = days % 7; return Format.plural(weeks, "semaine") + (d == 0 ? "" : " et " + Format.plural(d, "jour")) }
        if months < 24 { return "\(months) mois" }
        let y = months / 12, m = months % 12
        return Format.plural(y, "an") + (m == 0 ? "" : " et \(m) mois")
    }
    public var short: String { days < 14 ? "J\(days)" : months < 3 ? "\(weeks) sem." : months < 24 ? "\(months) mois" : Format.plural(months / 12, "an") }

    /// Âge corrigé d’un enfant né avant 37 SA, compté depuis 41 SA (terme français). `nil` s’il n’est pas prématuré, avant le terme prévu ou après deux ans.
    public static func corrected(birth: Day, due: Day, on day: Day) -> InfantAge? {
        guard isPreterm(birth: birth, due: due), day.wholeMonths(since: birth) < 24 else { return nil }
        return InfantAge(birth: due, on: day)
    }
    /// 37 SA tombent quatre semaines avant un terme compté à 41 SA.
    public static func isPreterm(birth: Day, due: Day) -> Bool { due - birth > 28 }
}

/// Fenêtre dans laquelle la naissance peut être déclarée : elle n’est jamais déduite de la date prévue.
public enum BirthRules {
    public static func canDeclare(_ p: Pregnancy, on day: Day) -> Bool { p.status(on: day).elapsed >= 22 * 7 }
    /// La question n’est proposée sur l’accueil qu’à partir de 36 SA.
    public static func suggests(_ p: Pregnancy, on day: Day) -> Bool { p.status(on: day).elapsed >= 36 * 7 }
    public static func accepts(_ birth: Day, pregnancy p: Pregnancy, today: Day) -> Bool { birth <= today && birth - p.origin >= 22 * 7 && birth - p.origin <= 45 * 7 }
    /// Date limite de la déclaration en mairie : cinq jours après le jour de l’accouchement, reportée au premier jour ouvré après un week-end.
    /// Les jours fériés ne sont pas connus de l’app : l’écran le précise.
    public static func registryDeadline(_ birth: Day) -> Day { var d = birth + 5; while d.isoWeekday > 5 { d = d + 1 }; return d }
}

/// Bornes de saisie : elles écartent les fautes de frappe, sans jugement médical.
public enum InfantBounds {
    public static let grams = 300...30_000, millimeters = 200...1300, headMm = 150...600, bottleMl = 1...500
    public static let feedMinutes = 0...240
    public static let sleepHours = 0.0...24.0
}

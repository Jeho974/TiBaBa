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

/// Lecture des mesures d’un enfant. Le poids s’écrit en kilos (3,25) ou en grammes (3250), les tailles en centimètres.
public enum InfantInput {
    private static func number(_ s: String) -> Double? {
        let t = s.replacingOccurrences(of: ",", with: ".").filter { !$0.isWhitespace && $0 != "\u{00A0}" && $0 != "\u{202F}" }
        guard !t.isEmpty, t.allSatisfy({ $0.isNumber || $0 == "." }), let v = Double(t), v.isFinite else { return nil }
        return v
    }
    public static func grams(_ s: String) -> Int? {
        guard let v = number(s), v < 100_000 else { return nil }
        let g = Int((v <= 30 ? v * 1000 : v).rounded()); return InfantBounds.grams.contains(g) ? g : nil
    }
    public static func millimeters(_ s: String, _ range: ClosedRange<Int>) -> Int? {
        guard let v = number(s), v < 1000 else { return nil }
        let m = Int((v * 10).rounded()); return range.contains(m) ? m : nil
    }
    public static func kilos(_ g: Int) -> String { Format.decimal(Double(g) / 1000, 3) }
    public static func centimeters(_ mm: Int) -> String { Format.decimal(Double(mm) / 10, 1) }
}

/// Situe une date dans l’histoire familiale : terme d’une grossesse passée ou en cours, sinon âge de l’enfant.
public struct LifeLine: Equatable, Sendable {
    public struct Past: Equatable, Sendable { public let pregnancy: Pregnancy, ended: Day; public init(pregnancy: Pregnancy, ended: Day) { self.pregnancy = pregnancy; self.ended = ended } }
    public let current: Pregnancy?, past: [Past], births: [Day]
    /// `current` est la grossesse en cours, `nil` après une naissance déclarée.
    public init(current: Pregnancy?, past: [Past] = [], births: [Day] = []) { self.current = current; self.past = past; self.births = births }
    public func pregnancy(on d: Day) -> Pregnancy? {
        if let p = past.first(where: { d >= $0.pregnancy.origin && d < $0.ended }) { return p.pregnancy }
        if let c = current, d >= c.origin || births.allSatisfy({ $0 > d }) { return c }
        return births.isEmpty ? current : nil
    }
    public func label(_ d: Day) -> String {
        if let p = pregnancy(on: d) { return p.status(on: d).amenorrhea }
        guard let b = births.filter({ $0 <= d }).max(), let a = InfantAge(birth: b, on: d) else { return d.formatted(.dayMonth) }
        return a.days == 0 ? "Jour de la naissance" : "\(a.text) après la naissance"
    }
    /// Titre de chapitre pour l’album : la semaine, puis les mois de l’enfant.
    public func chapter(_ d: Day) -> String {
        if let p = pregnancy(on: d) { return "\(p.status(on: d).weeks) SA" }
        guard let b = births.filter({ $0 <= d }).max() else { return d.formatted(.monthYear).capitalized }
        let m = d.wholeMonths(since: b); return m == 0 ? "Le premier mois" : "\(m) mois"
    }
}

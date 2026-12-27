import Foundation

/// Congé maternité des salariées du secteur privé (règles : SOURCES.md, « Congés »).
public struct MaternityLeave: Equatable, Sendable {
    public let prenatalWeeks: Int, postnatalWeeks: Int
    public let start: Day, due: Day, end: Day
    public var totalWeeks: Int { prenatalWeeks + postnatalWeeks }

    /// - Parameters:
    ///   - childrenAlready: enfants déjà à charge ou nés viables avant cette grossesse.
    ///   - shift: semaines déplacées. Positif : reportées après la naissance (3 au plus, accord médical).
    ///     Négatif : prénatal avancé (2 semaines au plus dès le 3e enfant, 4 pour des jumeaux).
    public init(dueDate: Day, childrenAlready: Int, babies: Int, shift: Int = 0) {
        let base: (Int, Int) = babies >= 3 ? (24, 22) : babies == 2 ? (12, 22) : childrenAlready >= 2 ? (8, 18) : (6, 10)
        let r = Self.shiftRange(childrenAlready: childrenAlready, babies: babies)
        let s = min(r.upperBound, max(r.lowerBound, shift))
        prenatalWeeks = base.0 - s; postnatalWeeks = base.1 + s
        due = dueDate; start = dueDate - prenatalWeeks * 7; end = dueDate + postnatalWeeks * 7 - 1
    }
    public static func shiftRange(childrenAlready: Int, babies: Int) -> ClosedRange<Int> {
        babies == 2 ? -4...3 : babies >= 3 ? 0...3 : childrenAlready >= 2 ? -2...3 : 0...3
    }
}

/// Congé de naissance (3 jours ouvrables) puis congé de paternité et d’accueil de l’enfant.
public struct PaternityLeave: Equatable, Sendable {
    public let birthLeaveDays = 3, mandatoryDays = 4
    public let optionalDays: Int
    public let deadline: Day, notifyBy: Day
    public var totalDays: Int { mandatoryDays + optionalDays }
    /// `birth` : date réelle ou prévue de naissance.
    public init(birth: Day, babies: Int) {
        optionalDays = babies > 1 ? 28 : 21
        deadline = birth.adding(months: 6)
        notifyBy = birth.adding(months: -1)
    }
}

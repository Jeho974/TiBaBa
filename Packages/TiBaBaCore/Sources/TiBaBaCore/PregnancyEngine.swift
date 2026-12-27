import Foundation

/// Façon dont la grossesse a été datée.
public enum Dating: Codable, Equatable, Sendable {
    /// Premier jour des dernières règles ; `cycle` corrige l’ovulation des cycles réguliers non standards.
    case lastPeriod(Day, cycle: Int)
    case conception(Day)
    case dueDate(Day)
    /// Terme donné par une échographie : `weeks` SA + `days` le jour de l’examen.
    case ultrasound(Day, weeks: Int, days: Int)
    /// Transfert d’embryon ; `embryoAge` en jours (3 ou 5 le plus souvent, 0 pour une ponction).
    case ivf(transfer: Day, embryoAge: Int)

    public var kind: Kind {
        switch self {
        case .lastPeriod: .lastPeriod
        case .conception: .conception
        case .dueDate: .dueDate
        case .ultrasound: .ultrasound
        case .ivf: .ivf
        }
    }
    public enum Kind: String, CaseIterable, Codable, Sendable, Identifiable {
        case lastPeriod, conception, dueDate, ultrasound, ivf
        public var id: String { rawValue }
        public var title: String {
            switch self {
            case .lastPeriod: "Dernières règles"
            case .conception: "Date de conception"
            case .dueDate: "Date prévue d’accouchement"
            case .ultrasound: "Échographie de datation"
            case .ivf: "FIV ou transfert d’embryon"
            }
        }
    }
}

/// Durée retenue entre le premier jour des règles et le terme.
public enum TermConvention: Int, Codable, CaseIterable, Sendable, Identifiable {
    /// Usage français : 41 semaines d’aménorrhée.
    case french = 287
    /// Usage international : 40 semaines d’aménorrhée.
    case international = 280
    public var id: Int { rawValue }
    public var title: String { self == .french ? "41 SA (usage français)" : "40 SA (usage international)" }
}

public enum DatingError: Error, Equatable, Sendable {
    case cycleOutOfRange, ultrasoundTermOutOfRange, embryoAgeOutOfRange, inFuture, tooOld
    public var message: String {
        switch self {
        case .cycleOutOfRange: "La durée du cycle doit être comprise entre 21 et 45 jours."
        case .ultrasoundTermOutOfRange: "Le terme indiqué par l’échographie doit être compris entre 4 et 42 SA."
        case .embryoAgeOutOfRange: "L’âge de l’embryon doit être compris entre 0 et 7 jours."
        case .inFuture: "Cette date place le début de la grossesse dans le futur. Vérifiez-la."
        case .tooOld: "Cette date correspond à une grossesse de plus de 44 semaines d’aménorrhée. Vérifiez-la."
        }
    }
}

/// Moteur de datation, sans dépendance à l’interface ni à l’horloge du téléphone.
public struct Pregnancy: Codable, Equatable, Sendable {
    /// Premier jour des dernières règles, réel ou reconstitué : origine unique de tous les calculs.
    public let origin: Day
    public let dating: Dating
    public let convention: TermConvention
    public let babies: Int

    public init(dating: Dating, convention: TermConvention = .french, babies: Int = 1) {
        self.dating = dating
        self.convention = convention
        self.babies = max(1, babies)
        switch dating {
        case let .lastPeriod(day, cycle): origin = day + (cycle - 28)
        case let .conception(day): origin = day - 14
        case let .dueDate(day): origin = day - convention.rawValue
        case let .ultrasound(day, weeks, days): origin = day - (weeks * 7 + days)
        case let .ivf(transfer, age): origin = transfer - age - 14
        }
    }

    public func validate(on today: Day) -> DatingError? {
        switch dating {
        case let .lastPeriod(_, cycle) where !(21...45).contains(cycle): return .cycleOutOfRange
        case let .ultrasound(_, weeks, days) where !(4...42).contains(weeks) || !(0...6).contains(days): return .ultrasoundTermOutOfRange
        case let .ivf(_, age) where !(0...7).contains(age): return .embryoAgeOutOfRange
        default: break
        }
        if case let .lastPeriod(day, _) = dating, day > today { return .inFuture }
        if case let .ultrasound(day, _, _) = dating, day > today { return .inFuture }
        if origin > today { return .inFuture }
        if today - origin > 44 * 7 { return .tooOld }
        return nil
    }

    public var conception: Day { origin + 14 }
    public var dueDate: Day { origin + convention.rawValue }
    /// Jour où débute la semaine d’aménorrhée `week` (week SA + 0 jour).
    public func start(ofWeek week: Int) -> Day { origin + week * 7 }
    public func day(weeks: Int, days: Int = 0) -> Day { origin + weeks * 7 + days }
    /// Premier jour du mois de grossesse `month` (1 à 9), compté en mois civils depuis la conception.
    public func start(ofMonth month: Int) -> Day { conception.adding(months: month - 1) }

    public func status(on day: Day) -> Status { Status(self, on: day) }

    public struct Status: Equatable, Sendable {
        public let day: Day
        /// Jours d’aménorrhée écoulés (0 au premier jour des règles).
        public let elapsed: Int
        public let daysRemaining: Int
        public let month: Int
        public let progress: Double

        init(_ p: Pregnancy, on day: Day) {
            self.day = day
            elapsed = day - p.origin
            daysRemaining = p.dueDate - day
            month = min(9, max(1, day.wholeMonths(since: p.conception) + 1))
            progress = min(1, max(0, Double(day - p.origin) / Double(p.convention.rawValue)))
        }
        /// Semaines d’aménorrhée révolues et jours supplémentaires.
        public var weeks: Int { max(0, elapsed) / 7 }
        public var days: Int { max(0, elapsed) % 7 }
        /// Semaines de grossesse (depuis la conception) : SA − 2.
        public var gestationWeeks: Int { max(0, elapsed - 14) / 7 }
        public var gestationDays: Int { max(0, elapsed - 14) % 7 }
        public var trimester: Trimester { Trimester(week: weeks) }
        /// Fiche du guide correspondante (1 à 42).
        public var guideWeek: Int { min(42, max(1, weeks)) }
        public var isPastDue: Bool { daysRemaining < 0 }
        public var amenorrhea: String { days == 0 ? "\(weeks) SA" : "\(weeks) SA + \(days) j" }
        public var gestation: String { gestationDays == 0 ? "\(gestationWeeks) SG" : "\(gestationWeeks) SG + \(gestationDays) j" }
        public var monthLabel: String { month == 1 ? "1er mois" : "\(month)e mois" }
    }
}

public enum Trimester: Int, CaseIterable, Codable, Sendable, Identifiable {
    case first = 1, second, third
    /// Découpage usuel en France : jusqu’à 14 SA révolues, de 15 à 27 SA, puis à partir de 28 SA.
    public init(week: Int) { self = week < 15 ? .first : week < 28 ? .second : .third }
    public var id: Int { rawValue }
    public var title: String { self == .first ? "1er trimestre" : "\(rawValue)e trimestre" }
}

/// Repères chaleureux affichés dans le calendrier et sur l’accueil.
public struct Milestone: Identifiable, Equatable, Sendable {
    public let id: String, title: String, detail: String, day: Day
    public static func all(for p: Pregnancy) -> [Milestone] {
        func m(_ id: String, _ t: String, _ d: String, _ day: Day) -> Milestone { .init(id: id, title: t, detail: d, day: day) }
        return [
            m("conception", "Le tout début", "Date estimée de la conception.", p.conception),
            m("t2", "Début du 2e trimestre", "15 SA : une période souvent plus confortable.", p.day(weeks: 15)),
            m("mi", "Mi-parcours", "La moitié du chemin est faite.", p.origin + p.convention.rawValue / 2),
            m("t3", "Début du 3e trimestre", "28 SA : la dernière ligne droite commence.", p.day(weeks: 28)),
            m("j100", "J−100", "Plus que cent jours avant la date prévue.", p.dueDate - 100),
            m("terme37", "Bébé n’est plus prématuré", "À partir de 37 SA, la naissance n’est plus considérée comme prématurée.", p.day(weeks: 37)),
            m("dpa", "Date prévue d’accouchement", "Une date indicative : peu de bébés naissent exactement ce jour-là.", p.dueDate),
        ].sorted { $0.day < $1.day }
    }
}

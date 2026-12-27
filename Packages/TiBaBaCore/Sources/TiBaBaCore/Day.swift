import Foundation

/// Jour civil, sans heure ni fuseau. Toute l’arithmétique de grossesse se fait sur ce type :
/// les changements d’heure, de fuseau et les années bissextiles ne peuvent donc pas décaler un résultat.
public struct Day: Hashable, Comparable, Codable, Sendable {
    /// Nombre de jours depuis le 1er janvier 1970 (calendrier grégorien).
    public let ordinal: Int
    public init(ordinal: Int) { self.ordinal = ordinal }

    public init(_ year: Int, _ month: Int, _ day: Int) {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        ordinal = era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719_468
    }

    /// Jour affiché par une horloge réglée sur `timeZone` à l’instant `date`.
    public init(_ date: Date, timeZone: TimeZone = .current) {
        let seconds = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
        ordinal = Int((seconds / 86_400).rounded(.down))
    }

    public init(from decoder: Decoder) throws { ordinal = try decoder.singleValueContainer().decode(Int.self) }
    public func encode(to encoder: Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(ordinal) }

    public var components: (year: Int, month: Int, day: Int) {
        let z = ordinal + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let month = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (month <= 2 ? 1 : 0), month, doy - (153 * mp + 2) / 5 + 1)
    }

    /// Midi heure locale : représentation `Date` sûre pour l’affichage et les sélecteurs.
    public func date(hour: Int = 12, minute: Int = 0, timeZone: TimeZone = .current) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let c = components
        return cal.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: hour, minute: minute)) ?? Date(timeIntervalSince1970: Double(ordinal) * 86_400)
    }

    /// 1 = lundi … 7 = dimanche.
    public var isoWeekday: Int { ((ordinal + 3) % 7 + 7) % 7 + 1 }

    public static func isLeap(_ year: Int) -> Bool { (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 }
    public static func daysIn(month: Int, year: Int) -> Int {
        [31, isLeap(year) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]
    }

    /// Ajout de mois civils ; un 31 est ramené au dernier jour du mois d’arrivée.
    public func adding(months: Int) -> Day {
        let c = components
        let total = c.year * 12 + (c.month - 1) + months
        let y = total >= 0 ? total / 12 : (total - 11) / 12
        let m = total - y * 12 + 1
        return Day(y, m, min(c.day, Day.daysIn(month: m, year: y)))
    }

    /// Nombre de mois civils entiers écoulés entre deux jours.
    public func wholeMonths(since start: Day) -> Int {
        let a = start.components, b = components
        var n = (b.year - a.year) * 12 + b.month - a.month
        if start.adding(months: n) > self { n -= 1 }
        return n
    }

    public static func < (l: Day, r: Day) -> Bool { l.ordinal < r.ordinal }
    public static func + (d: Day, n: Int) -> Day { Day(ordinal: d.ordinal + n) }
    public static func - (d: Day, n: Int) -> Day { Day(ordinal: d.ordinal - n) }
    public static func - (l: Day, r: Day) -> Int { l.ordinal - r.ordinal }

    public func formatted(_ style: DayStyle = .long) -> String {
        let c = components
        let months = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
        let short = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
        let days = ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"]
        let n = c.day == 1 ? "1er" : "\(c.day)"
        switch style {
        case .long: return "\(n) \(months[c.month - 1]) \(c.year)"
        case .dayMonth: return "\(n) \(months[c.month - 1])"
        case .short: return "\(n) \(short[c.month - 1])"
        case .full: return "\(days[isoWeekday - 1]) \(n) \(months[c.month - 1])"
        case .monthYear: return "\(months[c.month - 1]) \(c.year)"
        case .iso: return String(format: "%04d-%02d-%02d", c.year, c.month, c.day)
        }
    }
    public enum DayStyle: Sendable { case long, dayMonth, short, full, monthYear, iso }
}

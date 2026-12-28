import Foundation

public enum FeedKind: String, Codable, CaseIterable, Sendable, Identifiable { case breast, bottle
    public var id: String { rawValue }
    public var title: String { self == .breast ? "Tétée" : "Biberon" }
}
public enum BreastSide: String, Codable, CaseIterable, Sendable, Identifiable { case left, right
    public var id: String { rawValue }
    public var title: String { self == .left ? "Gauche" : "Droite" }
    public var other: BreastSide { self == .left ? .right : .left }
}
public enum DiaperKind: String, Codable, CaseIterable, Sendable, Identifiable { case wet, dirty, mixed
    public var id: String { rawValue }
    public var title: String { switch self { case .wet: "Urines"; case .dirty: "Selles"; case .mixed: "Mixte" } }
    public var isWet: Bool { self != .dirty }
    public var isDirty: Bool { self != .wet }
}
public enum SleepKind: String, Codable, CaseIterable, Sendable, Identifiable { case nap, night
    public var id: String { rawValue }
    public var title: String { self == .nap ? "Sieste" : "Nuit" }
    /// Proposition modifiable : un sommeil commencé entre 19 h et 5 h est rangé dans la nuit.
    public static func suggested(hour: Int) -> SleepKind { hour >= 19 || hour < 5 ? .night : .nap }
}

public struct FeedSample: Codable, Equatable, Sendable {
    public var kind: FeedKind, start: Date, end: Date, left: TimeInterval, right: TimeInterval, ml: Int?
    public init(kind: FeedKind, start: Date, end: Date, left: TimeInterval = 0, right: TimeInterval = 0, ml: Int? = nil) { self.kind = kind; self.start = start; self.end = max(start, end); self.left = max(0, left); self.right = max(0, right); self.ml = ml }
    public var breastSeconds: TimeInterval { left + right }
}
public struct SleepSample: Codable, Equatable, Sendable {
    public var start: Date, end: Date, kind: SleepKind, wakes: Int
    public init(start: Date, end: Date, kind: SleepKind, wakes: Int = 0) { self.start = start; self.end = max(start, end); self.kind = kind; self.wakes = max(0, wakes) }
    public var duration: TimeInterval { end.timeIntervalSince(start) }
}
public struct DiaperSample: Codable, Equatable, Sendable {
    public var date: Date, kind: DiaperKind
    public init(date: Date, kind: DiaperKind) { self.date = date; self.kind = kind }
}

/// Chronomètre d’allaitement. Seules des dates absolues sont gardées : la fermeture de l’app,
/// un redémarrage ou un changement de fuseau ne changent pas la durée mesurée.
public struct BreastTimer: Codable, Equatable, Sendable {
    public struct Segment: Codable, Equatable, Sendable { public var side: BreastSide, start: Date, end: Date? }
    public private(set) var segments: [Segment] = []
    /// Une tétée oubliée est arrêtée d’elle-même après quatre heures.
    public static let limit: TimeInterval = 4 * 3600
    public init() {}
    public var isEmpty: Bool { segments.isEmpty }
    public var running: BreastSide? { segments.last.flatMap { $0.end == nil ? $0.side : nil } }
    public var start: Date? { segments.first?.start }
    /// Démarre un côté, ou passe de l’un à l’autre.
    public mutating func start(_ side: BreastSide, at now: Date) {
        if running == side { return }
        pause(at: now); segments.append(.init(side: side, start: max(now, segments.last?.end ?? now), end: nil))
    }
    public mutating func pause(at now: Date) {
        guard let i = segments.indices.last, segments[i].end == nil else { return }
        segments[i].end = min(max(now, segments[i].start), segments[i].start.addingTimeInterval(Self.limit))
    }
    public func seconds(_ side: BreastSide? = nil, at now: Date) -> TimeInterval {
        segments.filter { side == nil || $0.side == side }.reduce(0) { $0 + min(Self.limit, max(0, ($1.end ?? now).timeIntervalSince($1.start))) }
    }
    public func forgotten(at now: Date) -> Bool { segments.last.map { $0.end == nil && now.timeIntervalSince($0.start) >= Self.limit } ?? false }
    public func finish(at now: Date) -> FeedSample? {
        guard let s = start else { return nil }
        var t = self; t.pause(at: now)
        return FeedSample(kind: .breast, start: s, end: t.segments.last?.end ?? now, left: t.seconds(.left, at: now), right: t.seconds(.right, at: now))
    }
}

/// Totaux d’une journée civile. Descriptif : aucun objectif, aucun score.
public struct CareDay: Equatable, Sendable, Identifiable {
    public let day: Day
    public var feeds = 0, bottles = 0, breastSeconds: TimeInterval = 0, ml = 0
    public var wet = 0, dirty = 0, diapers = 0
    public var sleep: TimeInterval = 0, nap: TimeInterval = 0, longest: TimeInterval = 0
    public var id: Int { day.ordinal }
    public init(day: Day) { self.day = day }
}

public enum CareStats {
    /// Découpe un intervalle à chaque minuit local. Les jours de 23 ou 25 heures sont respectés.
    public static func split(_ start: Date, _ end: Date, timeZone: TimeZone = .current) -> [(day: Day, start: Date, end: Date)] {
        guard end > start else { return [] }
        var out: [(day: Day, start: Date, end: Date)] = [], cursor = start
        while cursor < end, out.count < 60 {
            let d = Day(cursor, timeZone: timeZone), midnight = max(cursor.addingTimeInterval(1), (d + 1).date(hour: 0, timeZone: timeZone))
            out.append((d, cursor, min(end, midnight))); cursor = midnight
        }
        return out
    }
    public static func days(_ range: ClosedRange<Day>, feeds: [FeedSample] = [], diapers: [DiaperSample] = [], sleeps: [SleepSample] = [], timeZone: TimeZone = .current) -> [CareDay] {
        var out = (range.lowerBound.ordinal...range.upperBound.ordinal).map { CareDay(day: Day(ordinal: $0)) }
        func at(_ d: Day) -> Int? { range.contains(d) ? d - range.lowerBound : nil }
        for f in feeds { guard let i = at(Day(f.start, timeZone: timeZone)) else { continue }
            if f.kind == .breast { out[i].feeds += 1; out[i].breastSeconds += f.breastSeconds } else { out[i].bottles += 1; out[i].ml += f.ml ?? 0 } }
        for d in diapers { guard let i = at(Day(d.date, timeZone: timeZone)) else { continue }; out[i].diapers += 1; if d.kind.isWet { out[i].wet += 1 }; if d.kind.isDirty { out[i].dirty += 1 } }
        for s in sleeps { for p in split(s.start, s.end, timeZone: timeZone) { guard let i = at(p.day) else { continue }; let t = p.end.timeIntervalSince(p.start); out[i].sleep += t; if s.kind == .nap { out[i].nap += t }; out[i].longest = max(out[i].longest, s.duration) } }
        return out
    }
    /// Dernières 24 heures glissantes. Les intervalles sont coupés au début de la fenêtre.
    public static func last24h(at now: Date, feeds: [FeedSample] = [], diapers: [DiaperSample] = [], sleeps: [SleepSample] = []) -> CareDay {
        let from = now.addingTimeInterval(-86_400); var d = CareDay(day: Day(now))
        for f in feeds where f.start > from && f.start <= now { if f.kind == .breast { d.feeds += 1; d.breastSeconds += f.breastSeconds } else { d.bottles += 1; d.ml += f.ml ?? 0 } }
        for x in diapers where x.date > from && x.date <= now { d.diapers += 1; if x.kind.isWet { d.wet += 1 }; if x.kind.isDirty { d.dirty += 1 } }
        for s in sleeps { let a = max(s.start, from), b = min(s.end, now); if b > a { d.sleep += b.timeIntervalSince(a); if s.kind == .nap { d.nap += b.timeIntervalSince(a) }; d.longest = max(d.longest, s.duration) } }
        return d
    }
    /// Deux sommeils du même enfant ne peuvent pas se chevaucher.
    public static func overlaps(_ s: SleepSample, with others: [SleepSample]) -> Bool { others.contains { $0.start < s.end && s.start < $0.end } }
    public static func ago(_ date: Date, now: Date) -> String {
        let m = Int(max(0, now.timeIntervalSince(date)) / 60)
        if m < 1 { return "à l’instant" }; if m < 60 { return "il y a \(m)\u{00A0}min" }
        if m < 1440 { return "il y a \(m / 60)\u{00A0}h" + (m % 60 == 0 ? "" : String(format: "\u{00A0}%02d", m % 60)) }
        return "il y a " + Format.plural(m / 1440, "jour")
    }
    public static func hours(_ t: TimeInterval) -> String { let m = Int((max(0, t) / 60).rounded()); return m < 60 ? "\(m)\u{00A0}min" : "\(m / 60)\u{00A0}h" + (m % 60 == 0 ? "" : String(format: "\u{00A0}%02d", m % 60)) }
}

/// Signes d’alerte après la naissance (HAS 2014 et fiches Santé.fr).
extension WarningSign {
    public static let mother: [WarningSign] = [
        .init(id: "m-sang", title: "Saignements très abondants", detail: "Plusieurs grandes serviettes complètement imbibées en deux heures, sans diminution. Appelez le 15 ou le 112.", urgency: .emergency, reference: "sortie"),
        .init(id: "m-souffle", title: "Difficulté à respirer ou douleur dans la poitrine", detail: "Appelez immédiatement le 15 ou le 112.", urgency: .emergency, reference: "sortie"),
        .init(id: "m-fievre", title: "Fièvre au-dessus de 38\u{00A0}°C", detail: "Appelez votre médecin, votre sage-femme ou la maternité le jour même.", urgency: .maternity, reference: "sortie"),
        .init(id: "m-jambe", title: "Jambe rouge, gonflée et douloureuse", detail: "Un avis médical rapide est nécessaire, surtout si un seul côté est touché.", urgency: .maternity, reference: "sortie"),
        .init(id: "m-pertes", title: "Pertes malodorantes ou cicatrice qui change", detail: "Rougeur, écoulement ou douleur qui augmente au niveau de la césarienne, de l’épisiotomie ou d’une déchirure.", urgency: .maternity, reference: "sortie"),
        .init(id: "m-sein", title: "Sein rouge et très douloureux", detail: "Demandez conseil rapidement, avec ou sans fièvre.", urgency: .soon, reference: "sortie"),
        .init(id: "m-urines", title: "Douleurs ou brûlures en urinant", detail: "Appelez votre médecin ou votre sage-femme.", urgency: .soon, reference: "sortie"),
        .init(id: "m-moral", title: "Tristesse, angoisse ou vide depuis deux semaines", detail: "Ce n’est ni une faiblesse ni une faute, et cela se soigne. En cas d’idées suicidaires ou de peur de faire du mal à votre bébé, appelez le 3114 ou le 15.", urgency: .soon, reference: "dpp"),
    ]
    public static let newborn: [WarningSign] = [
        .init(id: "b-souffle", title: "Bébé respire mal, devient bleu ou ne réagit pas", detail: "Appelez immédiatement le 15 ou le 112.", urgency: .emergency, reference: "fievreenfant"),
        .init(id: "b-convulsion", title: "Convulsions, ou bébé tout mou", detail: "Appelez le 15 ou le 112 sans attendre.", urgency: .emergency, reference: "fievreenfant"),
        .init(id: "b-fievre", title: "Plus de 38\u{00A0}°C, ou moins de 36,5\u{00A0}°C", detail: "Avant 3 mois, une fièvre impose une consultation le jour même, de préférence aux urgences.", urgency: .maternity, reference: "sortie"),
        .init(id: "b-secoue", title: "Bébé a été secoué, ou a fait une chute", detail: "Appelez le 15. Secouer un bébé peut causer des lésions très graves, même sans trace visible.", urgency: .emergency, reference: "sortie"),
        .init(id: "b-selles", title: "Selles blanches, rouges, ou noires après les premiers jours", detail: "Des selles décolorées ou du sang demandent un avis médical urgent.", urgency: .maternity, reference: "selles"),
        .init(id: "b-jaune", title: "Peau ou yeux jaunes qui s’accentuent", detail: "Surtout si bébé boit mal, dort beaucoup ou si la jaunisse dure plus d’une semaine.", urgency: .maternity, reference: "jaunisse"),
        .init(id: "b-diarrhee", title: "Diarrhée ou vomissements répétés", detail: "Un nourrisson se déshydrate vite : consultez rapidement.", urgency: .maternity, reference: "sortie"),
        .init(id: "b-boire", title: "Bébé refuse de boire ou mouille peu ses couches", detail: "Demandez un avis le jour même.", urgency: .maternity, reference: "allaitement"),
        .init(id: "b-comportement", title: "Comportement inhabituel", detail: "Pleurs que rien ne calme, somnolence ou agitation anormale. Vous connaissez votre bébé : faites confiance à votre impression.", urgency: .soon, reference: "sortie"),
    ]
}
extension EmergencyNumber {
    public static let parents: [EmergencyNumber] = [
        .init(id: "0800003456", label: "Allo parents bébé", detail: "Écoute gratuite et anonyme, pour toute inquiétude avec un tout-petit"),
        .init(id: "119", label: "Allô enfance en danger", detail: "Pour un enfant en danger ou qui risque de l’être"),
    ]
}

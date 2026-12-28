import Foundation

public struct ContractionSample: Codable, Equatable, Sendable {
    public let start: Date; public let end: Date
    public init(start: Date, end: Date) { self.start = start; self.end = max(start, end) }
    public var duration: TimeInterval { end.timeIntervalSince(start) }
}

/// Résumé descriptif d’une série de contractions. Il n’établit jamais de diagnostic de travail.
public struct ContractionSummary: Equatable, Sendable {
    public enum Advice: Equatable, Sendable { case observe, regular, callPreterm, ended }
    public let count: Int
    public let averageDuration: TimeInterval
    /// Intervalle moyen, mesuré du début d’une contraction au début de la suivante.
    public let averageInterval: TimeInterval?
    public let span: TimeInterval
    public let advice: Advice

    /// Au-delà de 30 minutes sans contraction, la série est terminée et la suivante repart de zéro.
    public static let pause: TimeInterval = 1800
    private let preterm: Bool

    /// Découpe l’historique en séries, de la plus ancienne à la plus récente.
    public static func series(_ samples: [ContractionSample]) -> [[ContractionSample]] {
        samples.sorted { $0.start < $1.start }.reduce(into: []) { out, s in
            if let last = out.last?.last, s.start.timeIntervalSince(last.start) <= pause { out[out.count - 1].append(s) } else { out.append([s]) }
        }
    }

    /// Analyse la dernière heure de la série la plus récente. Avec `now`, une série terminée ne déclenche plus aucune alerte.
    public init(_ samples: [ContractionSample], week: Int?, now: Date? = nil) {
        let recent = Self.series(samples).last ?? []
        let run = recent.filter { recent.last!.start.timeIntervalSince($0.start) <= 3600 }
        let over = now.map { n in run.last.map { n.timeIntervalSince($0.end) > Self.pause } ?? false } ?? false
        preterm = week.map { $0 < 37 } ?? false
        count = run.count
        averageDuration = run.isEmpty ? 0 : run.map(\.duration).reduce(0, +) / Double(run.count)
        let gaps = zip(run, run.dropFirst()).map { $1.start.timeIntervalSince($0.start) }
        averageInterval = gaps.isEmpty ? nil : gaps.reduce(0, +) / Double(gaps.count)
        span = run.isEmpty ? 0 : run.last!.end.timeIntervalSince(run.first!.start)
        let steady: Bool = {
            guard gaps.count >= 3, let mean = gaps.isEmpty ? nil : gaps.reduce(0, +) / Double(gaps.count) else { return false }
            return mean <= 600 && gaps.allSatisfy { abs($0 - mean) <= max(90, mean * 0.4) }
        }()
        if over { advice = .ended } else if preterm, steady { advice = .callPreterm } else { advice = steady ? .regular : .observe }
    }

    public var message: String {
        switch advice {
        case .observe where preterm: "Avant 37 SA, des contractions qui se répètent ou qui font mal se signalent tout de suite, même irrégulières. Appelez votre maternité."
        case .observe: "Ces chiffres ne disent pas si le travail a commencé. N’attendez pas un rythme précis : au moindre doute, appelez votre maternité."
        case .ended: "Cette série est terminée. La prochaine contraction en ouvrira une nouvelle."
        case .regular: "Vos contractions semblent régulières. Appelez votre maternité pour savoir quand partir."
        case .callPreterm: "Des contractions régulières avant 37 SA doivent être signalées tout de suite. Appelez votre maternité maintenant."
        }
    }
}

public struct KickSummary: Equatable, Sendable {
    public let count: Int, duration: TimeInterval
    public init(times: [Date], start: Date, end: Date) { count = times.filter { $0 >= start && $0 <= end }.count; duration = max(0, end.timeIntervalSince(start)) }
}

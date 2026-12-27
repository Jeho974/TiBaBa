import Foundation

public struct ContractionSample: Codable, Equatable, Sendable {
    public let start: Date; public let end: Date
    public init(start: Date, end: Date) { self.start = start; self.end = max(start, end) }
    public var duration: TimeInterval { end.timeIntervalSince(start) }
}

/// Résumé descriptif d’une série de contractions. Il n’établit jamais de diagnostic de travail.
public struct ContractionSummary: Equatable, Sendable {
    public enum Advice: Equatable, Sendable { case observe, regular, callPreterm }
    public let count: Int
    public let averageDuration: TimeInterval
    /// Intervalle moyen, mesuré du début d’une contraction au début de la suivante.
    public let averageInterval: TimeInterval?
    public let span: TimeInterval
    public let advice: Advice

    /// Analyse la dernière heure de la série. Un trou de plus de 30 minutes ouvre une nouvelle série.
    public init(_ samples: [ContractionSample], week: Int?) {
        let sorted = samples.sorted { $0.start < $1.start }
        var run: [ContractionSample] = []
        for s in sorted.reversed() {
            if let first = run.first, first.start.timeIntervalSince(s.start) > 1800 { break }
            if let last = sorted.last, last.start.timeIntervalSince(s.start) > 3600 { break }
            run.insert(s, at: 0)
        }
        count = run.count
        averageDuration = run.isEmpty ? 0 : run.map(\.duration).reduce(0, +) / Double(run.count)
        let gaps = zip(run, run.dropFirst()).map { $1.start.timeIntervalSince($0.start) }
        averageInterval = gaps.isEmpty ? nil : gaps.reduce(0, +) / Double(gaps.count)
        span = run.isEmpty ? 0 : run.last!.end.timeIntervalSince(run.first!.start)
        let steady: Bool = {
            guard gaps.count >= 3, let mean = gaps.isEmpty ? nil : gaps.reduce(0, +) / Double(gaps.count) else { return false }
            return mean <= 600 && gaps.allSatisfy { abs($0 - mean) <= max(90, mean * 0.4) }
        }()
        if let week, week < 37, run.count >= 4, steady { advice = .callPreterm } else { advice = steady ? .regular : .observe }
    }

    public var message: String {
        switch advice {
        case .observe: "Rien ne remplace votre ressenti : au moindre doute, appelez votre maternité."
        case .regular: "Vos contractions semblent régulières. Appelez votre maternité pour savoir quand partir."
        case .callPreterm: "Des contractions régulières avant 37 SA doivent être signalées tout de suite. Appelez votre maternité maintenant."
        }
    }
}

public struct KickSummary: Equatable, Sendable {
    public let count: Int, duration: TimeInterval
    public init(times: [Date], start: Date, end: Date) { count = times.filter { $0 >= start && $0 <= end }.count; duration = max(0, end.timeIntervalSince(start)) }
}

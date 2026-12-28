import ActivityKit
import Foundation
import Observation
import TiBaBaCore

/// Chronomètres en cours d’un enfant.
struct LiveCare: Codable, Equatable {
    var breast = BreastTimer()
    var sleepStart: Date?
    var wakes = 0
    var isIdle: Bool { breast.isEmpty && sleepStart == nil }
}

/// Tétée et sommeil en cours. Enregistrés à chaque changement sous forme de dates absolues : fermer l’app ou redémarrer l’iPhone ne fait rien perdre.
@MainActor @Observable final class CareTimers {
    static let key = "liveCare"
    static let shared = CareTimers()
    private(set) var all: [String: LiveCare]
    @ObservationIgnored private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults; all = Self.read(defaults) }
    private static func read(_ d: UserDefaults) -> [String: LiveCare] { d.data(forKey: key).flatMap { try? JSONDecoder().decode([String: LiveCare].self, from: $0) } ?? [:] }

    subscript(child: String) -> LiveCare { all[child] ?? LiveCare() }
    private func change(_ child: String, _ f: (inout LiveCare) -> Void) {
        var c = self[child]; f(&c); all[child] = c.isIdle ? nil : c
        if all.isEmpty { defaults.removeObject(forKey: Self.key) } else if let d = try? JSONEncoder().encode(all) { defaults.set(d, forKey: Self.key) }
        // Sans attendre l’écriture différée : l’app peut être fermée dans la seconde.
        defaults.synchronize()
        CareActivityController.update(self[child])
    }
    func startBreast(_ side: BreastSide, child: String, now: Date = .now) { change(child) { $0.breast.start(side, at: now) } }
    func pauseBreast(child: String, now: Date = .now) { change(child) { $0.breast.pause(at: now) } }
    func clearBreast(child: String) { change(child) { $0.breast = BreastTimer() } }
    func startSleep(child: String, now: Date = .now) { change(child) { if $0.sleepStart == nil { $0.sleepStart = now; $0.wakes = 0 } } }
    func wake(child: String) { change(child) { $0.wakes += 1 } }
    func clearSleep(child: String) { change(child) { $0.sleepStart = nil; $0.wakes = 0 } }
    static func clear(child: String?) { shared.forget(child) }
    func forget(_ child: String?) { for c in child.map({ [$0] }) ?? Array(all.keys) { change(c) { $0 = LiveCare() } }; CareActivityController.end() }
    /// Relit le disque, après un effacement complet des préférences.
    func reload() { all = Self.read(defaults) }
}

@MainActor enum CareActivityController {
    static func update(_ c: LiveCare, now: Date = .now) {
        guard UserDefaults.standard.bool(forKey: Pref.careOnLock) else { end(); return }
        let feed: CareAttributes.ContentState? = c.breast.isEmpty ? nil : {
            let t = c.breast.seconds(at: now), side = c.breast.running
            return .init(since: side == nil ? nil : now.addingTimeInterval(-t), elapsed: t, detail: side.map { $0 == .left ? "Côté gauche" : "Côté droit" } ?? "En pause")
        }()
        let sleep: CareAttributes.ContentState? = c.sleepStart.map { .init(since: $0, elapsed: 0, detail: "") }
        for (kind, state) in [(CareAttributes.Kind.feed, feed), (.sleep, sleep)] {
            let running = Activity<CareAttributes>.activities.first { $0.attributes.kind == kind }
            if let state {
                let content = ActivityContent(state: state, staleDate: now.addingTimeInterval(4 * 3600))
                if let running { Task { await running.update(content) } } else if ActivityAuthorizationInfo().areActivitiesEnabled { _ = try? Activity.request(attributes: CareAttributes(kind: kind), content: content) }
            } else if let running { Task { await running.end(nil, dismissalPolicy: .immediate) } }
        }
    }
    static func end() { Task { for a in Activity<CareAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } } }
}

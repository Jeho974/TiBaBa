#if DEBUG
import Foundation
import os

/// Repères de diagnostic, présents seulement dans les versions de développement lancées par un essai. Aucune donnée, rien n’est envoyé.
enum Trace {
    static let on = ProcessInfo.processInfo.arguments.contains("-uitest")
    private static let log = Logger(subsystem: "TiBaBa", category: "essai"), start = Date()
    nonisolated static func mark(_ s: String) { guard on else { return }; log.notice("TBB \(String(format: "%.2f", Date().timeIntervalSince(start)), privacy: .public) \(s, privacy: .public)") }
    /// Signale chaque arrêt du fil principal de plus d’une demi-seconde.
    static func watch() {
        guard on else { return }; mark("lancement")
        Thread.detachNewThread { while true { let t = Date(), s = DispatchSemaphore(value: 0); DispatchQueue.main.async { s.signal() }
            while s.wait(timeout: .now() + 2) == .timedOut { mark("fil principal occupé depuis \(Int(Date().timeIntervalSince(t))) s") }
            let d = Date().timeIntervalSince(t); if d > 0.5 { mark("fil principal libéré après \(String(format: "%.1f", d)) s") }; Thread.sleep(forTimeInterval: 0.2) } }
    }
}
#endif

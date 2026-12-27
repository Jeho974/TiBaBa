import ActivityKit
import Foundation

/// Activité en direct du chronomètre de contractions (écran verrouillé et Dynamic Island).
struct ContractionAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Début de la contraction en cours, ou `nil` entre deux contractions.
        var runningSince: Date?
        var lastEnd: Date?
        var count: Int
        var averageInterval: TimeInterval?
        var averageDuration: TimeInterval?
    }
    var startedAt: Date
}

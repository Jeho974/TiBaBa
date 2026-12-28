import ActivityKit
import Foundation

/// Activité en direct d’une tétée ou d’un sommeil. Elle ne contient ni prénom ni note, et demande un accord dans les réglages.
struct CareAttributes: ActivityAttributes {
    enum Kind: String, Codable, Hashable { case feed, sleep }
    struct ContentState: Codable, Hashable {
        /// Début fictif du chronomètre : maintenant moins la durée déjà écoulée. `nil` en pause.
        var since: Date?
        var elapsed: TimeInterval
        /// « Côté gauche », « Côté droit » ou vide.
        var detail: String
    }
    var kind: Kind
}

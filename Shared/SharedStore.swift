import Foundation
import TiBaBaCore

/// Espace partagé entre l’app et les widgets. Si le groupe n’est pas signé, l’app fonctionne sans widgets.
enum SharedStore {
    static let group = "group.fr.tibaba.app"
    static var available: Bool { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil }
    private static var url: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appending(path: "widget.json") }

    static func read() -> WidgetSnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
    static func write(_ snapshot: WidgetSnapshot?) {
        guard let url else { return }
        guard let snapshot, let data = try? JSONEncoder().encode(snapshot) else { try? FileManager.default.removeItem(at: url); return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

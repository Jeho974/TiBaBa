import AppIntents
import TiBaBaCore

/// « Où en est ma grossesse ? » La réponse n’est donnée que sur un iPhone déverrouillé.
struct TermIntent: AppIntent {
    static let title: LocalizedStringResource = "Où en est ma grossesse"
    static let description = IntentDescription("Donne le terme du jour et les jours restants.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let s = SharedStore.read()?.pregnancy.status(on: Day(.now)) else { return .result(dialog: "Ouvrez d’abord TiBaBa pour indiquer votre datation.") }
        let left = s.daysRemaining >= 0 ? "Il reste \(Format.plural(s.daysRemaining, "jour")) avant la date prévue." : "La date prévue est dépassée de \(Format.plural(-s.daysRemaining, "jour"))."
        return .result(dialog: "Vous êtes à \(s.weeks) semaines d’aménorrhée et \(Format.plural(s.days, "jour")). \(left)")
    }
}
struct KicksIntent: AppIntent {
    static let title: LocalizedStringResource = "Compter les mouvements"
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { AppModel.current?.show(.kicks); return .result() }
}
struct ContractionsIntent: AppIntent {
    static let title: LocalizedStringResource = "Chronométrer une contraction"
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { AppModel.current?.show(.contractions); return .result() }
}
struct JournalIntent: AppIntent {
    static let title: LocalizedStringResource = "Ouvrir mon journal"
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { AppModel.current?.tab = .journal; return .result() }
}
struct TiBaBaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TermIntent(), phrases: ["Où en est ma grossesse dans \(.applicationName)", "Mon terme dans \(.applicationName)"], shortTitle: "Mon terme", systemImageName: "calendar")
        AppShortcut(intent: KicksIntent(), phrases: ["Compter les mouvements avec \(.applicationName)"], shortTitle: "Mouvements", systemImageName: "hand.tap")
        AppShortcut(intent: ContractionsIntent(), phrases: ["Chronométrer une contraction avec \(.applicationName)"], shortTitle: "Contractions", systemImageName: "timer")
        AppShortcut(intent: JournalIntent(), phrases: ["Ouvrir mon journal \(.applicationName)"], shortTitle: "Journal", systemImageName: "book.closed")
    }
}

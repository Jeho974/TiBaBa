import SwiftData
import SwiftUI
import TiBaBaCore
import WidgetKit

enum AppTab: String, CaseIterable, Hashable { case today, agenda, baby, journal, tools }

/// État de session : jour courant, navigation, verrouillage. Les données durables vivent dans SwiftData.
@MainActor @Observable final class AppModel {
    var today: Day
    var tab: AppTab = .today
    var babyWeek: Int?
    var toolPath = NavigationPath()
    var todayPath = NavigationPath()
    var locked: Bool
    var toast: String?
    /// L’app est au premier plan : le déverrouillage peut être proposé.
    var active = false
    var unlockAsked = false
    /// Change quand le contexte SwiftData doit être abandonné avec ses modifications en attente ; l’interface est alors reconstruite.
    private(set) var contextID = 0
    func renewContext() { toolPath = .init(); todayPath = .init(); contextID += 1 }
    let demo: Bool
    private let fixedDay: Day?
    /// Instance vivante, pour les raccourcis Siri qui ouvrent un écran.
    static weak var current: AppModel?

    init(arguments: [String] = ProcessInfo.processInfo.arguments) {
        demo = arguments.contains("-demo")
        fixedDay = demo ? Day(2026, 9, 14) : nil
        today = fixedDay ?? Day(.now)
        locked = UserDefaults.standard.bool(forKey: Pref.lock) && !arguments.contains("-uitest")
        // Captures d’écran : ouvre directement un écran donné.
        if let i = arguments.firstIndex(of: "-open"), i + 1 < arguments.count, let u = URL(string: "tibaba://" + arguments[i + 1]) { open(u) }
        Self.current = self
    }
    var now: Date { fixedDay?.date(hour: 10) ?? .now }

    func refreshDay() { if fixedDay == nil { let d = Day(.now); if d != today { today = d } } }

    func open(_ url: URL) {
        guard url.scheme == "tibaba" else { return }
        switch url.host() ?? "" {
        case "agenda": tab = .agenda
        case "bebe": tab = .baby
        case "journal": tab = .journal
        case "mouvements": tab = .tools; toolPath = NavigationPath([ToolRoute.kicks])
        case "contractions": tab = .tools; toolPath = NavigationPath([ToolRoute.contractions])
        case "alerte": tab = .tools; toolPath = NavigationPath([ToolRoute.warnings])
        case "outils": tab = .tools; toolPath = .init()
        case "prenoms": show(.names)
        case "alimentation": show(.nutrition)
        case "bienetre": show(.wellbeing)
        case "conges": show(.leave)
        case "parent": show(.partner)
        case "echographies": show(.scans)
        case "consultation": show(.dossier)
        case "valise": show(.checklist(.bag))
        case "rebours": show(.countdown)
        case "semaine": tab = .today; if let w = Int(url.lastPathComponent), (1...42).contains(w) { todayPath = NavigationPath([w]) }
        default: tab = .today; todayPath = NavigationPath()
        }
    }
    func show(_ route: ToolRoute) { toolPath = NavigationPath([route]); tab = .tools }

    func say(_ text: String) {
        withAnimation(.snappy) { toast = text }
        UIAccessibility.post(notification: .announcement, argument: text)
        Task { try? await Task.sleep(for: .seconds(2.4)); if toast == text { withAnimation(.snappy) { toast = nil } } }
    }

    /// Met à jour ce que voient les widgets, puis les rappels.
    func publish(_ context: ModelContext) {
        let profile = try? context.fetch(FetchDescriptor<Profile>()).first
        guard let preg = profile?.pregnancy else { SharedStore.write(nil); WidgetCenter.shared.reloadAllTimelines(); return }
        let ref = now
        var d = FetchDescriptor<Appointment>(predicate: #Predicate { $0.date >= ref && !$0.done }, sortBy: [.init(\.date)]); d.fetchLimit = 1
        let next = try? context.fetch(d).first
        let discreet = UserDefaults.standard.bool(forKey: Pref.discreet)
        SharedStore.write(WidgetSnapshot(pregnancy: preg, nextAppointmentTitle: discreet ? nil : next?.title, nextAppointmentDate: next?.date, hideDetails: discreet))
        WidgetCenter.shared.reloadAllTimelines()
        if !demo { Task { await Reminders.reschedule(context: context, pregnancy: preg) } }
    }
}

enum Pref {
    static let lock = "lock", discreet = "discreetWidgets", appearance = "appearance", reminders = "reminders", weekly = "weeklyNote", calendar = "calendarSync", health = "healthSync"
}

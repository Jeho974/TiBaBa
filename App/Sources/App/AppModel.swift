import SwiftData
import SwiftUI
import TiBaBaCore
import WidgetKit

enum AppTab: String, CaseIterable, Hashable { case today, agenda, baby, care, journal, tools }

/// État de session : jour courant, navigation, verrouillage. Les données durables vivent dans SwiftData.
@MainActor @Observable final class AppModel {
    var today: Day
    var tab: AppTab = .today
    var babyWeek: Int?
    /// Volet demandé par un lien interne : organes, galerie, apparence, taille ou mouvements.
    var babyPanel: String?
    var toolPath = NavigationPath()
    var todayPath = NavigationPath()
    var carePath = NavigationPath()
    /// Écran sombre pendant les soins de nuit, le temps de la session.
    var night = false
    /// Étape de vie connue de la navigation. Change uniquement après une déclaration.
    private(set) var phase = Phase.pregnancy
    private var startURL: URL?
    func enter(_ p: Phase) {
        let changed = p != phase; phase = p; if p == .pregnancy { night = false }
        if p == .parent, tab == .agenda { tab = .today }; if p == .pregnancy, tab == .care { tab = .today }
        if let u = startURL { startURL = nil; if changed { todayPath = .init(); toolPath = .init(); open(u) } }
    }
    var locked: Bool
    var toast: String?
    /// L’app est au premier plan : le déverrouillage peut être proposé.
    var active = false
    var unlockAsked = false
    /// Change quand le contexte SwiftData doit être abandonné avec ses modifications en attente ; l’interface est alors reconstruite.
    private(set) var contextID = 0
    func renewContext() { toolPath = .init(); todayPath = .init(); carePath = .init(); contextID += 1 }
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
        if let i = arguments.firstIndex(of: "-open"), i + 1 < arguments.count, let u = URL(string: "tibaba://" + arguments[i + 1]) { startURL = u; open(u) }
        Self.current = self
    }
    var now: Date { fixedDay?.date(hour: 10) ?? .now }

    func refreshDay() { if fixedDay == nil { let d = Day(.now); if d != today { today = d } } }

    func open(_ url: URL) {
        guard url.scheme == "tibaba" else { return }
        switch url.host() ?? "" {
        case "agenda": if phase == .parent { show(.agenda) } else { tab = .agenda }
        case "bebe": tab = .baby; if phase == .parent { return }; let path = url.pathComponents.filter { $0 != "/" }; babyWeek = path.first.flatMap(Int.init).flatMap { (1...42).contains($0) ? $0 : nil }; babyPanel = path.last.flatMap { Int($0) == nil ? $0 : nil }
        case "journal": tab = .journal
        case "mouvements": tab = .tools; toolPath = NavigationPath([ToolRoute.kicks])
        case "contractions": tab = .tools; toolPath = NavigationPath([ToolRoute.contractions])
        case "alerte": tab = .tools; toolPath = NavigationPath([ToolRoute.warnings])
        case "outils": tab = .tools; toolPath = .init()
        case "prenoms": show(.names)
        case "alimentation": show(.nutrition)
        case "bienetre", "bibliotheque": show(.wellbeing)
        case "article": if let a = Library.article(url.lastPathComponent) { show(.article(a)) }
        case "galerie": show(.gallery)
        case "histoires": show(.stories)
        case "naissance": show(.birth)
        case "souvenirs": show(.memories)
        case "suivi": tab = phase == .parent ? .care : .tools; carePath = .init()
        case "repas": show(.feeds)
        case "changes": show(.diapers)
        case "dodo": show(.sleep)
        case "croissance": show(.growth)
        case "vaccins": show(.vaccines)
        case "retablissement": show(.recovery)
        case "conges": show(.leave)
        case "parent": show(.partner)
        case "echographies": show(.scans)
        case "consultation": show(.dossier)
        case "valise": show(.checklist(.bag))
        case "rebours": show(.countdown)
        case "semaine": tab = .today; if phase == .pregnancy, let w = Int(url.lastPathComponent), (1...42).contains(w) { todayPath = NavigationPath([w]) }
        default: tab = .today; todayPath = NavigationPath()
        }
    }
    func show(_ route: ToolRoute) { if phase == .parent, route.isCare { carePath = NavigationPath([route]); tab = .care; return }; toolPath = NavigationPath([route]); tab = .tools }

    func say(_ text: String) {
        withAnimation(.snappy) { toast = text }
        UIAccessibility.post(notification: .announcement, argument: text)
        Task { try? await Task.sleep(for: .seconds(2.4)); if toast == text { withAnimation(.snappy) { toast = nil } } }
    }

    /// Résumé de l’enfant affiché, pour le widget. Sans accord explicite, seul l’âge est transmis.
    private func glance(_ context: ModelContext) -> BabyGlance? {
        guard let j = try? context.fetch(FetchDescriptor<Journey>()).first, j.stage == .parent else { return nil }
        let uid = j.activeChild; guard let c = try? context.fetch(FetchDescriptor<Child>(predicate: #Predicate { $0.uid == uid })).first else { return nil }
        let show = UserDefaults.standard.bool(forKey: Pref.careOnLock); guard show else { return BabyGlance(birth: c.birth, showCare: false) }
        var f = FetchDescriptor<FeedEntry>(predicate: #Predicate { $0.child == uid }, sortBy: [.init(\.start, order: .reverse)]); f.fetchLimit = 1
        var w = FetchDescriptor<DiaperEntry>(predicate: #Predicate { $0.child == uid }, sortBy: [.init(\.date, order: .reverse)]); w.fetchLimit = 1
        let feed = try? context.fetch(f).first
        return BabyGlance(birth: c.birth, showCare: true, lastFeed: feed?.start, nextSide: feed?.lastSide?.other, lastDiaper: try? context.fetch(w).first?.date, asleepSince: CareTimers.shared[uid].sleepStart)
    }

    /// Met à jour ce que voient les widgets, puis les rappels.
    func publish(_ context: ModelContext) {
        let profile = try? context.fetch(FetchDescriptor<Profile>()).first
        guard let preg = profile?.pregnancy else { SharedStore.write(nil); WidgetCenter.shared.reloadAllTimelines(); return }
        let ref = now, prefs = UserDefaults.standard
        var d = FetchDescriptor<Appointment>(predicate: #Predicate { $0.date >= ref && !$0.done }, sortBy: [.init(\.date)]); d.fetchLimit = 1
        let next = try? context.fetch(d).first
        let discreet = prefs.bool(forKey: Pref.discreet)
        SharedStore.write(WidgetSnapshot(pregnancy: preg, nextAppointmentTitle: discreet ? nil : next?.title, nextAppointmentDate: next?.date, hideDetails: discreet, baby: glance(context), sizes: SizeGuide.kinds(prefs.string(forKey: Pref.sizes) ?? "")))
        WidgetCenter.shared.reloadAllTimelines()
        if !demo { Task { await Reminders.reschedule(context: context, pregnancy: preg) } }
    }
}

enum Pref {
    static let lock = "lock", discreet = "discreetWidgets", appearance = "appearance", reminders = "reminders", weekly = "weeklyNote", calendar = "calendarSync", health = "healthSync"
    /// Apparence du bébé 3D et comparaisons de taille. Choix esthétiques, jamais une prédiction.
    static let skin = "look.skin", iris = "look.iris", hair = "look.hair", light = "look.light", motion = "look.motion", sizes = "sizes"
    static let extras = [skin, iris, hair, light, motion, sizes]
    /// Accord explicite pour montrer les derniers soins de bébé dans un widget ou une activité en direct.
    static let careOnLock = "careOnLock", careReminders = "careReminders"
}

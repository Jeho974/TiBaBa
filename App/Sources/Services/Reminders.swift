import Foundation
import SwiftData
import TiBaBaCore
import UserNotifications

/// Rappels locaux. Le contenu reste neutre pour ne rien révéler sur l’écran verrouillé.
enum Reminders {
    struct Planned: Equatable { let id: String, title: String, body: String, date: Date }

    static func requestAccess() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false }
    static func isAuthorized() async -> Bool { [.authorized, .provisional].contains(await UNUserNotificationCenter.current().notificationSettings().authorizationStatus) }

    static func removeAll() { UNUserNotificationCenter.current().removeAllPendingNotificationRequests(); UNUserNotificationCenter.current().removeAllDeliveredNotifications() }

    /// Fonction pure, testée séparément. iOS limite une app à 64 notifications en attente.
    static func plan(appointments: [(uid: String, title: String, date: Date, reminder: Int?, done: Bool)], pregnancy: Pregnancy, weekly: Bool, now: Date) -> [Planned] {
        var out = appointments.compactMap { a -> Planned? in
            guard let m = a.reminder, !a.done else { return nil }
            let d = a.date.addingTimeInterval(-Double(m) * 60); guard d > now else { return nil }
            let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "EEEE d MMMM 'à' HH:mm"
            return .init(id: "rdv-" + a.uid, title: "Rendez-vous à venir", body: f.string(from: a.date).capitalizedFirst, date: d)
        }
        if weekly {
            for w in 4...42 { let d = pregnancy.start(ofWeek: w).date(hour: 9); if d > now { out.append(.init(id: "semaine-\(w)", title: "Une nouvelle semaine commence", body: "Un nouveau chapitre vous attend dans TiBaBa.", date: d)) } }
        }
        return Array(out.sorted { $0.date < $1.date }.prefix(60))
    }

    /// Après la naissance : une semaine avant chaque étape de vaccination et d’examen, et un mot hebdomadaire pour la mère pendant deux mois. Textes neutres.
    static func planParent(children: [(uid: String, birth: Day)], mother: Bool, now: Date) -> [Planned] {
        var out: [Planned] = []
        for c in children {
            for m in VaccineCalendar.months { let d = (VaccineCalendar.date(m, birth: c.birth) - 7).date(hour: 9, minute: 30); if d > now { out.append(.init(id: "enfant-\(c.uid)-\(m)", title: "Un repère du calendrier de l’enfant", body: "Une étape approche. Ouvrez TiBaBa pour la retrouver.", date: d)) } }
        }
        if mother, let b = children.map(\.birth).max() { for w in 1...8 { let d = (b + w * 7).date(hour: 10); if d > now { out.append(.init(id: "maman-\(w)", title: "Et vous, comment allez-vous ?", body: "Quelques secondes suffisent pour le noter dans TiBaBa.", date: d)) } } }
        return Array(out.sorted { $0.date < $1.date }.prefix(30))
    }

    @MainActor static func reschedule(context: ModelContext, pregnancy: Pregnancy) async {
        let center = UNUserNotificationCenter.current(), prefs = UserDefaults.standard
        guard prefs.bool(forKey: Pref.reminders) else { center.removeAllPendingNotificationRequests(); return }
        let all = (try? context.fetch(FetchDescriptor<Appointment>())) ?? []
        let parent = (try? context.fetch(FetchDescriptor<Journey>()).first)?.stage == .parent
        var planned = plan(appointments: all.map { ($0.uid, $0.title, $0.date, $0.reminder, $0.done) }, pregnancy: pregnancy, weekly: !parent && prefs.object(forKey: Pref.weekly) as? Bool ?? true, now: .now)
        if parent, prefs.bool(forKey: Pref.careReminders) {
            let kids = ((try? context.fetch(FetchDescriptor<Child>())) ?? []).map { ($0.uid, $0.birth) }
            planned = Array((planned + planParent(children: kids, mother: true, now: .now)).sorted { $0.date < $1.date }.prefix(60))
        }
        guard await isAuthorized() else { return }
        center.removeAllPendingNotificationRequests()
        for p in planned {
            let c = UNMutableNotificationContent(); c.title = p.title; c.body = p.body; c.sound = .default
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: p.date)
            try? await center.add(UNNotificationRequest(identifier: p.id, content: c, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
}

extension String {
    /// « de Camille », « d’Alex ».
    var withDe: String { "aeiouyh".contains(folding(options: .diacriticInsensitive, locale: nil).lowercased().prefix(1)) && !isEmpty ? "d’" + self : "de " + self }
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() } }

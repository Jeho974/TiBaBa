import EventKit
import TiBaBaCore

/// Copie facultative des rendez-vous vers le calendrier Apple. TiBaBa ne modifie que les événements qu’elle a créés.
@MainActor final class CalendarSync {
    static let shared = CalendarSync()
    private let store = EKEventStore()

    func requestAccess() async -> Bool { (try? await store.requestFullAccessToEvents()) ?? false }
    var authorized: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    func save(_ a: Appointment) throws {
        guard authorized, UserDefaults.standard.bool(forKey: Pref.calendar) else { return }
        let e = a.eventID.flatMap { store.event(withIdentifier: $0) } ?? EKEvent(eventStore: store)
        e.title = a.title; e.startDate = a.date; e.endDate = a.date.addingTimeInterval(3600); e.location = a.place.isEmpty ? nil : a.place
        if e.calendar == nil { e.calendar = store.defaultCalendarForNewEvents }
        try store.save(e, span: .thisEvent); a.eventID = e.eventIdentifier
    }
    func remove(_ a: Appointment) {
        guard authorized, let id = a.eventID, let e = store.event(withIdentifier: id) else { return }
        try? store.remove(e, span: .thisEvent); a.eventID = nil
    }
}

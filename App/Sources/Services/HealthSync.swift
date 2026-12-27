import HealthKit

/// Échanges avec l’app Santé, uniquement après activation dans les réglages et accord dans la fenêtre iOS.
enum HealthSync {
    private static let store = HKHealthStore()
    private static let weight = HKQuantityType(.bodyMass), sys = HKQuantityType(.bloodPressureSystolic), dia = HKQuantityType(.bloodPressureDiastolic)
    static var available: Bool { HKHealthStore.isHealthDataAvailable() }
    static var enabled: Bool { available && UserDefaults.standard.bool(forKey: Pref.health) }

    static func requestAccess() async -> Bool {
        guard available else { return false }
        do { try await store.requestAuthorization(toShare: [weight, sys, dia], read: [weight, sys, dia]); return true } catch { return false }
    }
    static func latestWeight() async -> (kg: Double, date: Date)? {
        guard enabled else { return nil }
        let q = HKSampleQueryDescriptor(predicates: [.quantitySample(type: weight)], sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 1)
        guard let s = try? await q.result(for: store).first else { return nil }
        return (s.quantity.doubleValue(for: .gramUnit(with: .kilo)), s.startDate)
    }
    static func save(weightKg: Double?, systolic: Int?, diastolic: Int?, date: Date) async throws {
        guard enabled else { return }
        var out: [HKObject] = []
        if let weightKg, store.authorizationStatus(for: weight) == .sharingAuthorized { out.append(HKQuantitySample(type: weight, quantity: .init(unit: .gramUnit(with: .kilo), doubleValue: weightKg), start: date, end: date)) }
        if let systolic, let diastolic, store.authorizationStatus(for: sys) == .sharingAuthorized, store.authorizationStatus(for: dia) == .sharingAuthorized {
            let mm = HKUnit.millimeterOfMercury()
            let set: Set<HKSample> = [HKQuantitySample(type: sys, quantity: .init(unit: mm, doubleValue: Double(systolic)), start: date, end: date), HKQuantitySample(type: dia, quantity: .init(unit: mm, doubleValue: Double(diastolic)), start: date, end: date)]
            out.append(HKCorrelation(type: HKCorrelationType(.bloodPressure), start: date, end: date, objects: set))
        }
        if !out.isEmpty { try await store.save(out) }
    }
}

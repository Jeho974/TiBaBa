import Foundation
import SwiftData
import TiBaBaCore

/// Passage de la grossesse à la parentalité. Rien n’est effacé : la grossesse est archivée, le journal, les photos et les rendez-vous restent en place.
@MainActor enum Birth {
    struct Newborn: Identifiable, Equatable { let id = UUID(); var name = "", sex = "", grams: Int?, millimeters: Int?, headMm: Int?, minutes: Int?, info = "", photo: Data? }
    enum Problem: LocalizedError { case date, nobody
        var errorDescription: String? { switch self { case .date: "La date de naissance n’est pas possible avec le terme enregistré."; case .nobody: "Ajoutez au moins un bébé." } }
    }

    static func journey(_ context: ModelContext) throws -> Journey {
        if let j = try context.fetch(FetchDescriptor<Journey>()).first { return j }
        let j = Journey(); context.insert(j); return j
    }
    /// Prépare toutes les modifications sans enregistrer : l’appelant enregistre une seule fois.
    @discardableResult static func declare(_ babies: [Newborn], on day: Day, mode: BirthMode, profile: Profile, today: Day, context: ModelContext) throws -> [Child] {
        guard !babies.isEmpty else { throw Problem.nobody }
        guard let p = profile.pregnancy, BirthRules.accepts(day, pregnancy: p, today: today) else { throw Problem.date }
        let archive = PregnancyArchive(pregnancy: p, endedOn: day, babyName: profile.babyName)
        archive.list = try context.fetch(FetchDescriptor<CheckItem>(sortBy: [.init(\.order)])).map { .init(list: $0.list, title: $0.title, done: $0.done, group: $0.group, custom: $0.custom) }
        context.insert(archive)
        let children = babies.enumerated().map { i, b in
            let c = Child(name: b.name.trimmingCharacters(in: .whitespacesAndNewlines), birth: day); c.sex = b.sex; c.birthMinutes = b.minutes; c.due = p.dueDate; c.grams = b.grams; c.millimeters = b.millimeters; c.headMm = b.headMm
            c.info = b.info; c.photo = b.photo; c.order = i; c.archive = archive.uid; context.insert(c); return c
        }
        let j = try journey(context); j.stage = .parent; j.activeChild = children[0].uid; j.birthMode = mode.rawValue
        return children
    }
    /// Dernière naissance déclarée dans l’app. Un enfant ajouté à la main n’a pas d’archive.
    static func lastArchive(_ children: [Child]) -> String? { children.filter { !$0.archive.isEmpty }.max { $0.birthOrdinal < $1.birthOrdinal }?.archive }
    /// Annule une déclaration faite par erreur : l’app revient à la grossesse. Les soins déjà notés pour ces enfants sont supprimés, l’écran le demande avant.
    static func undo(_ context: ModelContext) throws {
        let j = try journey(context), children = try context.fetch(FetchDescriptor<Child>())
        guard let uid = lastArchive(children) else { return }
        for c in children where c.archive == uid { try deleteCare(context, child: c.uid); context.delete(c) }
        for a in try context.fetch(FetchDescriptor<PregnancyArchive>()) where a.uid == uid { context.delete(a) }
        j.stage = .pregnancy; j.activeChild = ""; j.birthMode = ""
    }
    /// Nouvelle grossesse : les enfants et la grossesse précédente sont conservés, les listes repartent de zéro (les anciennes sont dans l’archive).
    static func startPregnancy(_ p: Pregnancy, profile: Profile, context: ModelContext) throws {
        profile.pregnancy = p; profile.previousDatings = []; profile.babyName = ""; profile.babySex = ""
        for c in try context.fetch(FetchDescriptor<CheckItem>()) { context.delete(c) }
        Database.insertChecklists(context)
        try journey(context).stage = .pregnancy
    }
    static func remove(_ child: Child, context: ModelContext) throws {
        let uid = child.uid, others = try context.fetch(FetchDescriptor<Child>(sortBy: [.init(\.birthOrdinal, order: .reverse), .init(\.order)])).filter { $0.uid != uid }
        try deleteCare(context, child: uid); context.delete(child)
        let j = try journey(context); if j.activeChild == uid { j.activeChild = others.first?.uid ?? "" }
        if others.isEmpty { j.stage = .pregnancy }
    }
    static func careCount(_ context: ModelContext, child uid: String) throws -> Int {
        try context.fetchCount(FetchDescriptor<FeedEntry>(predicate: #Predicate { $0.child == uid })) + context.fetchCount(FetchDescriptor<DiaperEntry>(predicate: #Predicate { $0.child == uid }))
            + context.fetchCount(FetchDescriptor<SleepEntry>(predicate: #Predicate { $0.child == uid })) + context.fetchCount(FetchDescriptor<GrowthEntry>(predicate: #Predicate { $0.child == uid })) + context.fetchCount(FetchDescriptor<VaccineDose>(predicate: #Predicate { $0.child == uid }))
    }
    /// Sans enfant précisé, supprime les soins de tous.
    static func deleteCare(_ context: ModelContext, child uid: String? = nil) throws {
        for x in try context.fetch(FetchDescriptor<FeedEntry>()) where uid == nil || x.child == uid { context.delete(x) }
        for x in try context.fetch(FetchDescriptor<DiaperEntry>()) where uid == nil || x.child == uid { context.delete(x) }
        for x in try context.fetch(FetchDescriptor<SleepEntry>()) where uid == nil || x.child == uid { context.delete(x) }
        for x in try context.fetch(FetchDescriptor<GrowthEntry>()) where uid == nil || x.child == uid { context.delete(x) }
        for x in try context.fetch(FetchDescriptor<VaccineDose>()) where uid == nil || x.child == uid { context.delete(x) }
        CareTimers.clear(child: uid)
    }
}

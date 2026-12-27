import Foundation
import SwiftData
import TiBaBaCore

enum Database {
    static func container(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let config: ModelConfiguration
        if inMemory { config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none) }
        else {
            let file = try url ?? folder().appending(path: "TiBaBa.store")
            config = ModelConfiguration(schema: schema, url: file, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, migrationPlan: TiBaBaMigrations.self, configurations: config)
    }
    /// Dossier chiffré par iOS et exclu des sauvegardes non chiffrées de contenus temporaires.
    static func folder() throws -> URL {
        let dir = URL.applicationSupportDirectory.appending(path: "Donnees", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.completeUnlessOpen])
        return dir
    }

    @MainActor static func seedChecklists(_ context: ModelContext) throws {
        guard try context.fetchCount(FetchDescriptor<CheckItem>()) == 0 else { return }
        for (i, t) in Library.checklists.enumerated() { context.insert(CheckItem(list: t.list, group: t.group, title: t.title, order: i)) }
        try context.save()
    }

    @MainActor static func eraseAll(_ context: ModelContext) throws {
        for p in try context.fetch(FetchDescriptor<Profile>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<Appointment>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<Attachment>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<JournalEntry>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<Photo>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<KickSession>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<Contraction>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<CheckItem>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<FavoriteName>()) { context.delete(p) }
        try context.save()
    }

    @MainActor static func backup(_ context: ModelContext, now: Date = .now) throws -> Backup {
        var b = Backup(exportedAt: Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded()))
        if let p = try context.fetch(FetchDescriptor<Profile>()).first {
            b.pregnancy = p.pregnancy; b.parentName = p.parentName; b.partnerName = p.partnerName; b.babyName = p.babyName
        }
        b.appointments = try context.fetch(FetchDescriptor<Appointment>(sortBy: [.init(\.date)])).map { .init(title: $0.title, date: $0.date, category: $0.category, place: $0.place, notes: $0.notes, done: $0.done) }
        b.journal = try context.fetch(FetchDescriptor<JournalEntry>(sortBy: [.init(\.date)])).map { .init(date: $0.date, weightKg: $0.weightKg, systolic: $0.systolic, diastolic: $0.diastolic, sleepHours: $0.sleepHours, mood: $0.mood, energy: $0.energy, fatigue: $0.fatigue, nausea: $0.nausea, pain: $0.pain, symptoms: $0.symptoms, note: $0.note, isMemory: $0.isMemory) }
        b.kicks = try context.fetch(FetchDescriptor<KickSession>(sortBy: [.init(\.start)])).map { .init(start: $0.start, end: $0.end, times: $0.times) }
        b.contractions = try context.fetch(FetchDescriptor<Contraction>(sortBy: [.init(\.start)])).map(\.sample)
        b.checklists = try context.fetch(FetchDescriptor<CheckItem>(sortBy: [.init(\.order)])).map { .init(list: $0.list, title: $0.title, done: $0.done) }
        b.favoriteNames = try context.fetch(FetchDescriptor<FavoriteName>(sortBy: [.init(\.addedAt)])).map(\.name)
        return b
    }

    /// Restaure un export. Les photos et documents ne font pas partie du fichier.
    @MainActor static func restore(_ b: Backup, into context: ModelContext) throws {
        try eraseAll(context)
        let p = Profile(); p.parentName = b.parentName; p.partnerName = b.partnerName; p.babyName = b.babyName; p.pregnancy = b.pregnancy; context.insert(p)
        for a in b.appointments { let x = Appointment(title: a.title, date: a.date, category: CareCategory(rawValue: a.category) ?? .personal, place: a.place, notes: a.notes); x.done = a.done; context.insert(x) }
        for j in b.journal {
            let e = JournalEntry(date: j.date); e.weightKg = j.weightKg; e.systolic = j.systolic; e.diastolic = j.diastolic; e.sleepHours = j.sleepHours; e.mood = j.mood; e.energy = j.energy
            e.fatigue = j.fatigue; e.nausea = j.nausea; e.pain = j.pain; e.symptoms = j.symptoms; e.note = j.note; e.isMemory = j.isMemory; context.insert(e)
        }
        for k in b.kicks { context.insert(KickSession(start: k.start, end: k.end, times: k.times)) }
        for c in b.contractions { context.insert(Contraction(start: c.start, end: c.end)) }
        let known = Dictionary(Library.checklists.map { ($0.list + $0.title, $0.group) }, uniquingKeysWith: { a, _ in a })
        for (i, c) in b.checklists.enumerated() { let g = known[c.list + c.title]; let x = CheckItem(list: c.list, group: g ?? "Mes ajouts", title: c.title, order: i, custom: g == nil); x.done = c.done; context.insert(x) }
        for n in b.favoriteNames { context.insert(FavoriteName(name: n, custom: !Library.names.contains { $0.name == n })) }
        try context.save()
        try seedChecklists(context)
    }
}

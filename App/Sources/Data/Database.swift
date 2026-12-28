import Foundation
import SwiftData
import TiBaBaCore
import UIKit

enum Database {
    static func container(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV2.self)
        let config: ModelConfiguration
        if inMemory { config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none) }
        else {
            let file = try url ?? folder().appending(path: "TiBaBa.store")
            config = ModelConfiguration(schema: schema, url: file, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, migrationPlan: TiBaBaMigrations.self, configurations: config)
    }
    /// Dossier chiffré par iOS tant que l’iPhone est verrouillé.
    static func folder() throws -> URL {
        let dir = URL.applicationSupportDirectory.appending(path: "Donnees", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.completeUnlessOpen])
        return dir
    }

    @MainActor static func seedChecklists(_ context: ModelContext) throws {
        guard try context.fetchCount(FetchDescriptor<CheckItem>()) == 0 else { return }
        insertChecklists(context); try context.save()
    }
    @MainActor private static func insertChecklists(_ context: ModelContext) { for (i, t) in Library.checklists.enumerated() { context.insert(CheckItem(list: t.list, group: t.group, title: t.title, order: i)) } }

    @MainActor static func eraseAll(_ context: ModelContext) throws { try deleteAll(context); try context.save() }
    /// Marque tout à supprimer, sans enregistrer.
    @MainActor private static func deleteAll(_ context: ModelContext) throws {
        for p in try context.fetch(FetchDescriptor<Profile>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<Appointment>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<Attachment>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<JournalEntry>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<Photo>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<KickSession>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<Contraction>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<CheckItem>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<FavoriteName>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<ScanMeasure>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<SavedItem>()) { context.delete(p) }
    }

    /// Copie complète : données, photos, documents et réglages.
    @MainActor static func backup(_ context: ModelContext, now: Date = .now, defaults: UserDefaults = .standard) throws -> Backup {
        var b = Backup(exportedAt: Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded()))
        if let p = try context.fetch(FetchDescriptor<Profile>()).first {
            b.pregnancy = p.pregnancy; b.parentName = p.parentName; b.partnerName = p.partnerName; b.babyName = p.babyName
            b.family = .init(babySex: p.babySex, childrenAlready: p.childrenAlready, inReunion: p.inReunion, maternityPhone: p.maternityPhone, previousDatings: p.history)
        }
        b.settings = .init(appearance: defaults.string(forKey: Pref.appearance) ?? "system", weekly: defaults.object(forKey: Pref.weekly) as? Bool ?? true, discreet: defaults.bool(forKey: Pref.discreet), reminders: defaults.bool(forKey: Pref.reminders), lock: defaults.bool(forKey: Pref.lock))
        b.appointments = try context.fetch(FetchDescriptor<Appointment>(sortBy: [.init(\.date)])).map { a in
            var x = Backup.Appointment(title: a.title, date: a.date, category: a.category, place: a.place, notes: a.notes, done: a.done)
            x.stepID = a.stepID; x.reminder = a.reminder; x.uid = a.uid; x.eventID = a.eventID; x.files = a.attachments.map { .init(name: $0.name, isImage: $0.isImage, data: $0.data) }.sorted { $0.name < $1.name }; return x
        }
        b.journal = try context.fetch(FetchDescriptor<JournalEntry>(sortBy: [.init(\.date)])).map { j in
            var x = Backup.Journal(date: j.date, weightKg: j.weightKg, systolic: j.systolic, diastolic: j.diastolic, sleepHours: j.sleepHours, mood: j.mood, energy: j.energy, fatigue: j.fatigue, nausea: j.nausea, pain: j.pain, symptoms: j.symptoms, note: j.note, isMemory: j.isMemory)
            x.photos = j.photos.sorted { $0.date < $1.date }.map(copy); return x
        }
        b.loosePhotos = try context.fetch(FetchDescriptor<Photo>(sortBy: [.init(\.date)])).filter { $0.entry == nil }.map(copy)
        b.kicks = try context.fetch(FetchDescriptor<KickSession>(sortBy: [.init(\.start)])).map { .init(start: $0.start, end: $0.end, times: $0.times) }
        b.contractions = try context.fetch(FetchDescriptor<Contraction>(sortBy: [.init(\.start)])).map(\.sample)
        b.checklists = try context.fetch(FetchDescriptor<CheckItem>(sortBy: [.init(\.order)])).map { .init(list: $0.list, title: $0.title, done: $0.done, group: $0.group, custom: $0.custom) }
        let names = try context.fetch(FetchDescriptor<FavoriteName>(sortBy: [.init(\.addedAt)])); b.favoriteNames = names.map(\.name); b.nameRatings = names.map(\.rating)
        b.scans = try context.fetch(FetchDescriptor<ScanMeasure>(sortBy: [.init(\.date)])).map { .init(date: $0.date, grams: $0.grams, headMm: $0.headMm, abdomenMm: $0.abdomenMm, femurMm: $0.femurMm, note: $0.note) }
        b.saved = try context.fetch(FetchDescriptor<SavedItem>(sortBy: [.init(\.addedAt)])).map { .init(kind: $0.kind, key: $0.key) }
        return b
    }
    private static func copy(_ p: Photo) -> Backup.Photo { .init(kind: p.kind, date: p.date, caption: p.caption, data: p.data) }

    /// Remplace les données par celles du fichier, en un seul enregistrement : en cas d’échec, rien ne change.
    /// Après une erreur, le contexte garde des modifications jamais enregistrées et doit être abandonné (`AppModel.renewContext`) :
    /// `rollback()` après des suppressions en cascade fait lui aussi planter SwiftData.
    /// `beforeSave` sert aux tests à simuler une panne.
    @MainActor static func restore(_ b: Backup, into context: ModelContext, defaults: UserDefaults = .standard, beforeSave: () throws -> Void = {}) throws {
        try b.validate()
        for d in b.journal.flatMap({ $0.photos ?? [] }) + (b.loosePhotos ?? []) { guard UIImage(data: d.data) != nil else { throw Backup.ReadError.invalid("photos") } }
        if context.hasChanges { try context.save() }
        // Un seul contexte vivant : modifier la base depuis un second fait planter SwiftData quand le premier relit une photo supprimée (iOS 26.5).
        let auto = context.autosaveEnabled; context.autosaveEnabled = false
        try deleteAll(context); fill(context, b); try beforeSave(); try context.save()
        context.autosaveEnabled = auto
        if let s = b.settings {
            defaults.set(s.appearance, forKey: Pref.appearance); defaults.set(s.weekly, forKey: Pref.weekly); defaults.set(s.discreet, forKey: Pref.discreet); defaults.set(s.reminders, forKey: Pref.reminders)
            // Une sauvegarde peut activer le verrouillage, jamais le retirer.
            if s.lock { defaults.set(true, forKey: Pref.lock) }
        }
    }
    @MainActor private static func fill(_ context: ModelContext, _ b: Backup) {
        let p = Profile(); p.parentName = b.parentName; p.partnerName = b.partnerName; p.babyName = b.babyName; p.pregnancy = b.pregnancy
        if let f = b.family { p.babySex = f.babySex; p.childrenAlready = f.childrenAlready; p.inReunion = f.inReunion; p.maternityPhone = f.maternityPhone; p.previousDatings = f.previousDatings.compactMap { try? JSONEncoder().encode($0) } }
        context.insert(p)
        for a in b.appointments {
            let x = Appointment(title: a.title, date: a.date, category: CareCategory(rawValue: a.category) ?? .personal, place: a.place, notes: a.notes, stepID: a.stepID, reminder: b.isPartial ? 1440 : a.reminder)
            x.done = a.done; x.eventID = a.eventID; if let u = a.uid { x.uid = u }; context.insert(x)
            for f in a.files ?? [] { let y = Attachment(name: f.name, data: f.data, isImage: f.isImage); context.insert(y); y.appointment = x }
        }
        func photo(_ q: Backup.Photo, _ e: JournalEntry?) { let y = Photo(kind: q.kind, date: q.date, data: q.data, caption: q.caption); context.insert(y); y.entry = e }
        for j in b.journal {
            let e = JournalEntry(date: j.date); e.weightKg = j.weightKg; e.systolic = j.systolic; e.diastolic = j.diastolic; e.sleepHours = j.sleepHours; e.mood = j.mood; e.energy = j.energy
            e.fatigue = j.fatigue; e.nausea = j.nausea; e.pain = j.pain; e.symptoms = j.symptoms; e.note = j.note; e.isMemory = j.isMemory; context.insert(e)
            for q in j.photos ?? [] { photo(q, e) }
        }
        for q in b.loosePhotos ?? [] { photo(q, nil) }
        for k in b.kicks { context.insert(KickSession(start: k.start, end: k.end, times: k.times)) }
        for c in b.contractions { context.insert(Contraction(start: c.start, end: c.end)) }
        let known = Dictionary(Library.checklists.map { ($0.list + $0.title, $0.group) }, uniquingKeysWith: { a, _ in a })
        for (i, c) in b.checklists.enumerated() { let g = c.group ?? known[c.list + c.title]; let x = CheckItem(list: c.list, group: g ?? "Mes ajouts", title: c.title, order: i, custom: c.custom ?? (g == nil)); x.done = c.done; context.insert(x) }
        if b.checklists.isEmpty { insertChecklists(context) }
        for (i, n) in b.favoriteNames.enumerated() {
            let f = FavoriteName(name: n, custom: !Library.names.contains { $0.name == n }); f.rating = b.nameRatings?[i] ?? 1; f.addedAt = b.exportedAt.addingTimeInterval(Double(i - b.favoriteNames.count)); context.insert(f)
        }
        for s in b.scans ?? [] { let x = ScanMeasure(date: s.date); x.grams = s.grams; x.headMm = s.headMm; x.abdomenMm = s.abdomenMm; x.femurMm = s.femurMm; x.note = s.note; context.insert(x) }
        for (i, s) in (b.saved ?? []).enumerated() { let x = SavedItem(kind: s.kind, key: s.key); x.addedAt = b.exportedAt.addingTimeInterval(Double(i - (b.saved?.count ?? 0))); context.insert(x) }
    }
}

extension ModelContext {
    /// Enregistre ou, en cas d’échec, annule la modification et le dit. Aucune erreur n’est passée sous silence.
    @MainActor @discardableResult func commit(_ model: AppModel, _ done: String? = nil) -> Bool {
        do { try save(); if let done { model.say(done) }; return true } catch {
            // `rollback()` plante après une suppression en cascade : on repart alors d’un contexte neuf.
            if deletedModelsArray.isEmpty { rollback() } else { autosaveEnabled = false; model.renewContext() }
            model.say("Enregistrement impossible. Vérifiez l’espace disponible."); return false
        }
    }
}

/// Fichiers préparés pour un partage ou un aperçu. Chiffrés, rangés à part et effacés dès que possible.
enum Exports {
    static var folder: URL { URL.temporaryDirectory.appending(path: "Partages", directoryHint: .isDirectory) }
    static func write(_ data: Data, name: String) throws -> URL {
        let dir = folder.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
        let u = dir.appending(path: name.replacingOccurrences(of: "/", with: "-")); try data.write(to: u, options: [.atomic, .completeFileProtection]); return u
    }
    /// Supprime les fichiers plus vieux que `age` secondes.
    static func purge(olderThan age: TimeInterval = 0, now: Date = .now) {
        for u in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? [] {
            let made = (try? u.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
            if now.timeIntervalSince(made) >= age { try? FileManager.default.removeItem(at: u) }
        }
    }
}

import Foundation
import SwiftData
import TiBaBaCore
import UIKit

enum Database {
    static func container(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV3.self)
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
    @MainActor static func insertChecklists(_ context: ModelContext) { for (i, t) in Library.checklists.enumerated() { context.insert(CheckItem(list: t.list, group: t.group, title: t.title, order: i)) } }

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
        for p in try context.fetch(FetchDescriptor<Journey>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<Child>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<PregnancyArchive>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<RecoveryEntry>()) { context.delete(p) }
        for p in try context.fetch(FetchDescriptor<ViewedStory>()) { context.delete(p) }
        try Birth.deleteCare(context)
    }

    /// Copie complète : données, photos, documents et réglages.
    @MainActor static func backup(_ context: ModelContext, now: Date = .now, defaults: UserDefaults = .standard) throws -> Backup {
        var b = Backup(exportedAt: Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded()))
        if let p = try context.fetch(FetchDescriptor<Profile>()).first {
            b.pregnancy = p.pregnancy; b.parentName = p.parentName; b.partnerName = p.partnerName; b.babyName = p.babyName
            b.family = .init(babySex: p.babySex, childrenAlready: p.childrenAlready, inReunion: p.inReunion, maternityPhone: p.maternityPhone, previousDatings: p.history)
        }
        var settings = Backup.Settings(appearance: defaults.string(forKey: Pref.appearance) ?? "system", weekly: defaults.object(forKey: Pref.weekly) as? Bool ?? true, discreet: defaults.bool(forKey: Pref.discreet), reminders: defaults.bool(forKey: Pref.reminders), lock: defaults.bool(forKey: Pref.lock))
        settings.extras = Dictionary(uniqueKeysWithValues: Pref.extras.compactMap { k in defaults.string(forKey: k).map { (k, $0) } }); b.settings = settings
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
        b.parenthood = try parenthood(context)
        return b
    }
    @MainActor private static func parenthood(_ context: ModelContext) throws -> Backup.Parenthood {
        var p = Backup.Parenthood()
        if let j = try context.fetch(FetchDescriptor<Journey>()).first { p.phase = j.stage; p.activeChild = j.activeChild; p.birthMode = BirthMode(rawValue: j.birthMode) ?? .unspecified }
        for c in try context.fetch(FetchDescriptor<Child>(sortBy: [.init(\.birthOrdinal), .init(\.order)])) {
            p.children.append(.init(uid: c.uid, name: c.name, sex: c.sex, birth: c.birth, birthMinutes: c.birthMinutes, due: c.due, grams: c.grams, millimeters: c.millimeters, headMm: c.headMm, info: c.info, archive: c.archive, order: c.order, photo: c.photo))
        }
        for a in try context.fetch(FetchDescriptor<PregnancyArchive>(sortBy: [.init(\.endedOrdinal)])) { if let g = a.pregnancy { p.archives.append(.init(uid: a.uid, pregnancy: g, endedOn: a.ended, babyName: a.babyName, checks: a.list)) } }
        p.feeds = try context.fetch(FetchDescriptor<FeedEntry>(sortBy: [.init(\.start)])).map { .init(child: $0.child, sample: $0.sample, milk: $0.milk, note: $0.note) }
        p.diapers = try context.fetch(FetchDescriptor<DiaperEntry>(sortBy: [.init(\.date)])).map { .init(child: $0.child, sample: $0.sample, note: $0.note) }
        p.sleeps = try context.fetch(FetchDescriptor<SleepEntry>(sortBy: [.init(\.start)])).map { .init(child: $0.child, sample: $0.sample, note: $0.note) }
        p.growth = try context.fetch(FetchDescriptor<GrowthEntry>(sortBy: [.init(\.date)])).map { .init(child: $0.child, date: $0.date, grams: $0.grams, millimeters: $0.millimeters, headMm: $0.headMm, note: $0.note) }
        p.doses = try context.fetch(FetchDescriptor<VaccineDose>(sortBy: [.init(\.date)])).map { .init(child: $0.child, key: $0.key, date: $0.date, note: $0.note) }
        p.recovery = try context.fetch(FetchDescriptor<RecoveryEntry>(sortBy: [.init(\.date)])).map { .init(date: $0.date, mood: $0.mood, fatigue: $0.fatigue, pain: $0.pain, sleepHours: $0.sleepHours, bleeding: $0.flow, discomforts: $0.discomforts, note: $0.note) }
        p.stories = try context.fetch(FetchDescriptor<ViewedStory>(sortBy: [.init(\.date)])).map { .init(key: $0.key, date: $0.date) }
        return p
    }
    private static func copy(_ p: Photo) -> Backup.Photo { .init(kind: p.kind, date: p.date, caption: p.caption, data: p.data) }

    /// Remplace les données par celles du fichier, en un seul enregistrement : en cas d’échec, rien ne change.
    /// Après une erreur, le contexte garde des modifications jamais enregistrées et doit être abandonné (`AppModel.renewContext`) :
    /// `rollback()` après des suppressions en cascade fait lui aussi planter SwiftData.
    /// `beforeSave` sert aux tests à simuler une panne.
    @MainActor static func restore(_ b: Backup, into context: ModelContext, defaults: UserDefaults = .standard, beforeSave: () throws -> Void = {}) throws {
        try b.validate()
        for d in b.journal.flatMap({ $0.photos ?? [] }) + (b.loosePhotos ?? []) { guard UIImage(data: d.data) != nil else { throw Backup.ReadError.invalid("photos") } }
        for d in (b.parenthood?.children ?? []).compactMap(\.photo) { guard UIImage(data: d) != nil else { throw Backup.ReadError.invalid("photos") } }
        if context.hasChanges { try context.save() }
        // Un seul contexte vivant : modifier la base depuis un second fait planter SwiftData quand le premier relit une photo supprimée (iOS 26.5).
        let auto = context.autosaveEnabled; context.autosaveEnabled = false
        try deleteAll(context); fill(context, b); try beforeSave(); try context.save()
        context.autosaveEnabled = auto
        if let s = b.settings {
            defaults.set(s.appearance, forKey: Pref.appearance); defaults.set(s.weekly, forKey: Pref.weekly); defaults.set(s.discreet, forKey: Pref.discreet); defaults.set(s.reminders, forKey: Pref.reminders)
            // Une sauvegarde peut activer le verrouillage, jamais le retirer.
            if s.lock { defaults.set(true, forKey: Pref.lock) }
            for (k, v) in s.extras ?? [:] where Pref.extras.contains(k) { defaults.set(v, forKey: k) }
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
        if let p = b.parenthood { fill(context, p) }
    }
    @MainActor private static func fill(_ context: ModelContext, _ p: Backup.Parenthood) {
        let j = Journey(); j.stage = p.phase; j.activeChild = p.activeChild; j.birthMode = p.birthMode.rawValue; context.insert(j)
        for c in p.children {
            let x = Child(name: c.name, birth: c.birth); x.uid = c.uid; x.sex = c.sex; x.birthMinutes = c.birthMinutes; x.due = c.due; x.grams = c.grams; x.millimeters = c.millimeters; x.headMm = c.headMm
            x.info = c.info; x.archive = c.archive; x.order = c.order; x.photo = c.photo; context.insert(x)
        }
        for a in p.archives { let x = PregnancyArchive(pregnancy: a.pregnancy, endedOn: a.endedOn, babyName: a.babyName); x.uid = a.uid; x.list = a.checks; context.insert(x) }
        for f in p.feeds { context.insert(FeedEntry(child: f.child, sample: f.sample, milk: f.milk, note: f.note)) }
        for d in p.diapers { context.insert(DiaperEntry(child: d.child, sample: d.sample, note: d.note)) }
        for z in p.sleeps { context.insert(SleepEntry(child: z.child, sample: z.sample, note: z.note)) }
        for g in p.growth { let x = GrowthEntry(child: g.child, date: g.date); x.grams = g.grams; x.millimeters = g.millimeters; x.headMm = g.headMm; x.note = g.note; context.insert(x) }
        for d in p.doses { context.insert(VaccineDose(child: d.child, key: d.key, date: d.date, note: d.note)) }
        for r in p.recovery { let x = RecoveryEntry(date: r.date); x.mood = r.mood; x.fatigue = r.fatigue; x.pain = r.pain; x.sleepHours = r.sleepHours; x.flow = r.bleeding; x.discomforts = r.discomforts; x.note = r.note; context.insert(x) }
        for v in p.stories { context.insert(ViewedStory(key: v.key, date: v.date)) }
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

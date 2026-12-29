import RealityKit
import SwiftData
import SwiftUI
import XCTest
@testable import TiBaBa
import TiBaBaCore

@MainActor final class DataTests: XCTestCase {

    private var keep: ModelContainer?
    /// Laisse SwiftData finir son travail différé, pour qu’un arrêt brutal soit attribué au bon test.
    override func tearDown() async throws { try await Task.sleep(for: .milliseconds(150)) }
    private func context() throws -> ModelContext { let c = try Database.container(inMemory: true); keep = c; return ModelContext(c) }
    private func temp() -> URL { URL.temporaryDirectory.appending(path: "test-\(UUID().uuidString).store") }

    func testDataSurvivesReopening() throws {
        let url = temp()
        do {
            let c = try Database.container(url: url), x = c.mainContext
            let p = Profile(); p.parentName = "Camille"; p.pregnancy = Pregnancy(dating: .dueDate(Day(2027, 1, 10))); x.insert(p)
            x.insert(Appointment(title: "Écho", date: Day(2026, 9, 20).date(), category: .ultrasound)); try x.save()
        }
        let c = try Database.container(url: url), p = try XCTUnwrap(c.mainContext.fetch(FetchDescriptor<Profile>()).first)
        XCTAssertEqual(p.parentName, "Camille"); XCTAssertEqual(p.pregnancy?.dueDate, Day(2027, 1, 10))
        XCTAssertEqual(try c.mainContext.fetchCount(FetchDescriptor<Appointment>()), 1)
    }
    /// La première version du schéma doit rester lisible par le plan de migration courant.
    func testMigrationPlanOpensV1Store() throws {
        let url = temp()
        do { let s = Schema(versionedSchema: SchemaV1.self); let c = try ModelContainer(for: s, configurations: ModelConfiguration(schema: s, url: url, cloudKitDatabase: .none)); c.mainContext.insert(JournalEntry(date: .now)); try c.mainContext.save() }
        // Le contexte ne retient pas son conteneur : il faut le garder le temps de la lecture.
        let reopened = try Database.container(url: url)
        XCTAssertEqual(try reopened.mainContext.fetchCount(FetchDescriptor<JournalEntry>()), 1)
        reopened.mainContext.insert(ScanMeasure(date: .now)); try reopened.mainContext.save(); XCTAssertEqual(try reopened.mainContext.fetchCount(FetchDescriptor<ScanMeasure>()), 1)
        withExtendedLifetime(reopened) {}
        XCTAssertEqual(TiBaBaMigrations.stages.count, TiBaBaMigrations.schemas.count - 1)
    }
    /// Une base de la version 1.0.2, remplie, s’ouvre avec le schéma actuel sans rien perdre.
    func testMigrationFrom102KeepsEverything() throws {
        let url = temp(), prefs = suite("v2")
        do {
            let s = Schema(versionedSchema: SchemaV2.self), c = try ModelContainer(for: s, configurations: ModelConfiguration(schema: s, url: url, cloudKitDatabase: .none)), x = c.mainContext
            let p = Profile(); p.parentName = "Camille"; p.pregnancy = Pregnancy(dating: .dueDate(Day(2027, 1, 10))); x.insert(p); x.insert(CheckItem(list: "bag", group: "Bébé", title: "Bonnet", order: 0))
            let e = JournalEntry(date: stamp); e.note = "Une page"; x.insert(e); let ph = Photo(kind: "belly", date: stamp, data: Data([1, 2, 3])); x.insert(ph); ph.entry = e
            let m = ScanMeasure(date: stamp); m.grams = 405; x.insert(m); x.insert(SavedItem(kind: "article", key: "travail")); try x.save(); withExtendedLifetime(c) {}
        }
        let c = try Database.container(url: url), x = c.mainContext, b = try Database.backup(x, now: stamp, defaults: prefs)
        XCTAssertEqual(b.parentName, "Camille"); XCTAssertEqual(b.pregnancy?.dueDate, Day(2027, 1, 10)); XCTAssertEqual(b.journal.first?.note, "Une page"); XCTAssertEqual(b.journal.first?.photos?.first?.data, Data([1, 2, 3])); XCTAssertEqual(b.scans?.first?.grams, 405); XCTAssertEqual(b.saved?.first?.key, "travail"); XCTAssertEqual(b.checklists.count, 1)
        XCTAssertEqual(b.parenthood?.phase, .pregnancy); XCTAssertEqual(b.parenthood?.children.count, 0)
        x.insert(Child(name: "Alix", birth: Day(2027, 1, 8))); try x.save(); XCTAssertEqual(try x.fetchCount(FetchDescriptor<Child>()), 1); withExtendedLifetime(c) {}
    }
    /// Une sauvegarde de la version 1.0.2 (schéma 2) reste lisible et ne fait pas basculer l’app.
    func testBackupFrom102() throws {
        let c = try full(), prefs = suite("b2"); var b = try Database.backup(c, now: stamp, defaults: prefs); b.schema = 2; b.parenthood = nil; b.settings?.extras = nil
        let d = try context(); try Database.restore(Backup.read(b.json()), into: d, defaults: prefs); XCTAssertEqual(try d.fetchCount(FetchDescriptor<JournalEntry>()), b.journal.count); XCTAssertEqual(try d.fetchCount(FetchDescriptor<Child>()), 0)
    }
    private func newborns() -> [Birth.Newborn] { [.init(name: "Alix", sex: "f", grams: 3250, millimeters: 500, headMm: 345, minutes: 615), .init(name: "", sex: "")] }
    /// La naissance archive la grossesse sans rien effacer, puis peut être annulée.
    func testBirthArchivesAndCanBeUndone() throws {
        let c = try full(), p = try XCTUnwrap(c.fetch(FetchDescriptor<Profile>()).first), day = Day(2027, 1, 12), pages = try c.fetchCount(FetchDescriptor<JournalEntry>()), photos = try c.fetchCount(FetchDescriptor<Photo>()), rdv = try c.fetchCount(FetchDescriptor<Appointment>())
        XCTAssertThrowsError(try Birth.declare(newborns(), on: Day(2027, 3, 30), mode: .vaginal, profile: p, today: day, context: c)); XCTAssertThrowsError(try Birth.declare([], on: day, mode: .vaginal, profile: p, today: day, context: c))
        let kids = try Birth.declare(newborns(), on: day, mode: .cesarean, profile: p, today: day, context: c); try c.save()
        let j = try Birth.journey(c); XCTAssertEqual(j.stage, .parent); XCTAssertEqual(j.activeChild, kids[0].uid); XCTAssertEqual(kids.map(\.title), ["Alix", "Bébé 2"])
        let a = try XCTUnwrap(c.fetch(FetchDescriptor<PregnancyArchive>()).first); XCTAssertEqual(a.pregnancy, p.pregnancy); XCTAssertEqual(a.list.count, try c.fetchCount(FetchDescriptor<CheckItem>()))
        XCTAssertEqual(try c.fetchCount(FetchDescriptor<JournalEntry>()), pages); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Photo>()), photos); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Appointment>()), rdv)
        c.insert(FeedEntry(child: kids[1].uid, sample: .init(kind: .bottle, start: stamp, end: stamp, ml: 60))); try c.save(); XCTAssertEqual(try Birth.careCount(c, child: kids[1].uid), 1)
        try Birth.undo(c); try c.save(); XCTAssertEqual(try Birth.journey(c).stage, .pregnancy); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Child>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<FeedEntry>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<JournalEntry>()), pages)
    }
    func testSecondPregnancyKeepsTheFirst() throws {
        let c = try full(), p = try XCTUnwrap(c.fetch(FetchDescriptor<Profile>()).first), first = p.pregnancy
        try Birth.declare(newborns(), on: Day(2027, 1, 12), mode: .vaginal, profile: p, today: Day(2027, 1, 12), context: c); try c.save()
        let new = Pregnancy(dating: .dueDate(Day(2029, 5, 1))); try Birth.startPregnancy(new, profile: p, context: c); try c.save()
        XCTAssertEqual(p.pregnancy, new); XCTAssertEqual(try Birth.journey(c).stage, .pregnancy); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Child>()), 2); XCTAssertEqual(try c.fetch(FetchDescriptor<PregnancyArchive>()).first?.pregnancy, first)
        XCTAssertEqual(try c.fetchCount(FetchDescriptor<CheckItem>()), Library.checklists.count); XCTAssertFalse(try c.fetch(FetchDescriptor<CheckItem>()).contains { $0.done })
        try Birth.declare([.init(name: "Sacha")], on: Day(2029, 4, 20), mode: .vaginal, profile: p, today: Day(2029, 4, 20), context: c); try c.save(); try Birth.undo(c); try c.save()
        XCTAssertEqual(try c.fetchCount(FetchDescriptor<Child>()), 2) // l’annulation ne touche que la dernière naissance
    }
    func testRemovingOneChildKeepsTheOther() throws {
        let c = try full(), p = try XCTUnwrap(c.fetch(FetchDescriptor<Profile>()).first), kids = try Birth.declare(newborns(), on: Day(2027, 1, 12), mode: .vaginal, profile: p, today: Day(2027, 1, 12), context: c)
        for k in kids { c.insert(DiaperEntry(child: k.uid, sample: .init(date: stamp, kind: .wet))) }; try c.save(); let other = kids[1].uid
        try Birth.remove(kids[0], context: c); try c.save(); XCTAssertEqual(try Birth.journey(c).activeChild, other); XCTAssertEqual(try c.fetch(FetchDescriptor<DiaperEntry>()).map(\.child), [other]); XCTAssertEqual(try Birth.journey(c).stage, .parent)
    }
    /// Un enfant ajouté à la main n’a pas de grossesse archivée : annuler une déclaration ne doit pas le toucher.
    func testUndoKeepsAChildAddedByHand() throws {
        let c = try full(), p = try XCTUnwrap(c.fetch(FetchDescriptor<Profile>()).first), elder = Child(name: "Aînée", birth: Day(2027, 1, 13)); c.insert(elder)
        try Birth.declare(newborns(), on: Day(2027, 1, 12), mode: .vaginal, profile: p, today: Day(2027, 1, 13), context: c); try c.save()
        try Birth.undo(c); try c.save(); XCTAssertEqual(try c.fetch(FetchDescriptor<Child>()).map(\.name), ["Aînée"]); XCTAssertEqual(try Birth.journey(c).stage, .pregnancy)
        try Birth.undo(c); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Child>()), 1)
    }
    /// Les écrans d’après la naissance s’affichent avec beaucoup de données, avec un minimum, et sans aucune donnée de soin.
    func testParentScreensRender() throws {
        for days in [0, 3, 18, 400] {
            let c = try context(); try DemoData.fillBorn(c, today: Day(2026, 9, 14), days: days, twins: days == 18); let p = try XCTUnwrap(c.fetch(FetchDescriptor<Profile>()).first), preg = try XCTUnwrap(p.pregnancy)
            if days == 3 { try Birth.deleteCare(c); try c.save() }
            let m = AppModel(arguments: ["-demo"]); m.enter(.parent)
            for r in [ToolRoute.feeds, .diapers, .sleep, .growth, .vaccines, .recovery, .memories, .agenda, .warnings, .numbers, .wellbeing, .stories, .gallery] {
                let h = UIHostingController(rootView: NavigationStack { ToolDestination(route: r, profile: p, pregnancy: preg) }.modelContext(c).environment(m)), w = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844)); w.rootViewController = h; w.isHidden = false; h.view.layoutIfNeeded(); RunLoop.main.run(until: .now + 0.05); w.isHidden = true
            }
        }
    }
    func testCareExportHasOneLinePerEvent() throws {
        let c = try context(); try DemoData.fillBorn(c, today: Day(2026, 9, 14), days: 5); let b = try Database.backup(c, now: stamp), x = try XCTUnwrap(b.parenthood), n = x.feeds.count + x.diapers.count + x.sleeps.count + x.growth.count
        XCTAssertGreaterThan(n, 40); XCTAssertEqual(b.careCSV().components(separatedBy: "\r\n").count, n + 2)
    }
    func testParentBackupIsComplete() throws {
        let c = try full(), prefs = suite("parent"), other = suite("parent2"), p = try XCTUnwrap(c.fetch(FetchDescriptor<Profile>()).first), k = try Birth.declare(newborns(), on: Day(2027, 1, 12), mode: .cesarean, profile: p, today: Day(2027, 1, 12), context: c)[0]
        k.photo = try c.fetch(FetchDescriptor<Photo>()).first?.data; prefs.set("ambre", forKey: Pref.skin); prefs.set("animal", forKey: Pref.sizes)
        c.insert(FeedEntry(child: k.uid, sample: .init(kind: .breast, start: stamp, end: stamp + 900, left: 500, right: 300), note: "Calme")); c.insert(DiaperEntry(child: k.uid, sample: .init(date: stamp, kind: .mixed))); c.insert(SleepEntry(child: k.uid, sample: .init(start: stamp, end: stamp + 3600, kind: .nap, wakes: 1)))
        let g = GrowthEntry(child: k.uid, date: stamp); g.grams = 3400; c.insert(g); c.insert(VaccineDose(child: k.uid, key: "hexa-1", date: stamp)); let r = RecoveryEntry(date: stamp); r.mood = 3; r.flow = .light; r.discomforts = ["Cicatrice"]; c.insert(r); c.insert(ViewedStory(key: "bebe:30:2", date: stamp)); try c.save()
        let one = try Database.backup(c, now: stamp, defaults: prefs), d = try context(); try Database.restore(Backup.read(one.json()), into: d, defaults: other)
        XCTAssertEqual(try Database.backup(d, now: stamp, defaults: other), one); XCTAssertEqual(one.parenthood?.careCount, 6)
        try Database.eraseAll(d); let empty = try XCTUnwrap(Database.backup(d, now: stamp, defaults: other).parenthood); XCTAssertEqual(empty, Backup.Parenthood())
    }
    func testUnreadableStoreFailsWithoutBeingDeleted() throws {
        let url = temp(), junk = Data("pas une base".utf8); try junk.write(to: url)
        XCTAssertThrowsError(try Database.container(url: url)); XCTAssertEqual(try Data(contentsOf: url), junk)
    }
    func testAppointmentCascadeDeletesDocuments() throws {
        let c = try context(), a = Appointment(title: "Bilan", date: .now, category: .lab); c.insert(a)
        let f = Attachment(name: "r.pdf", data: Data([1, 2]), isImage: false); c.insert(f); f.appointment = a; try c.save()
        XCTAssertEqual(a.attachments.count, 1); c.delete(a); try c.save()
        XCTAssertEqual(try c.fetchCount(FetchDescriptor<Attachment>()), 0)
        XCTAssertEqual(try c.fetchCount(FetchDescriptor<ScanMeasure>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<SavedItem>()), 0)
    }
    func testJournalCascadeDeletesPhotos() throws {
        let c = try context(), e = JournalEntry(date: .now); c.insert(e); let p = Photo(kind: "belly", date: .now, data: Data([1])); c.insert(p); p.entry = e; try c.save()
        c.delete(e); try c.save(); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Photo>()), 0)
    }
    private func suite(_ n: String) -> UserDefaults { let d = UserDefaults(suiteName: "test-" + n)!; d.removePersistentDomain(forName: "test-" + n); return d }
    private let stamp = Date(timeIntervalSince1970: 1_790_000_000)
    /// Une base remplie de tout ce que l’app sait enregistrer.
    private func full() throws -> ModelContext {
        let c = try context(); try DemoData.fill(c, today: Day(2026, 9, 14), week: 21)
        let p = try XCTUnwrap(c.fetch(FetchDescriptor<Profile>()).first); p.babySex = "f"; p.childrenAlready = 2; p.inReunion = false; p.redate(to: Pregnancy(dating: .dueDate(Day(2027, 1, 20))))
        let a = try XCTUnwrap(c.fetch(FetchDescriptor<Appointment>(predicate: #Predicate { $0.stepID == "echo2" })).first); a.reminder = 120
        let f = Attachment(name: "compte-rendu.pdf", data: Data((0..<2000).map { UInt8($0 % 251) }), isImage: false); c.insert(f); f.appointment = a
        try c.save(); return c
    }
    /// La restauration doit rendre exactement ce qui a été sauvegardé : photos, documents, rappels et réglages compris.
    func testBackupIsComplete() throws {
        let c = try full(), from = suite("from"); from.set("dark", forKey: Pref.appearance); from.set(false, forKey: Pref.weekly); from.set(true, forKey: Pref.lock)
        let one = try Database.backup(c, now: stamp, defaults: from); XCTAssertGreaterThan(one.photoCount, 0); XCTAssertEqual(one.fileCount, 1); XCTAssertEqual(one.scans?.count, 1); XCTAssertEqual(one.saved?.count, 2)
        let d = try context(), to = suite("to"); try Database.restore(Backup.read(one.json()), into: d, defaults: to)
        XCTAssertEqual(try Database.backup(d, now: stamp, defaults: to), one)
    }
    /// Une panne au dernier moment laisse la base d’origine intacte.
    func testFailedRestoreChangesNothing() throws {
        struct Broken: Error {}
        let c = try full(), prefs = suite("rollback"), before = try Database.backup(c, now: stamp, defaults: prefs)
        var other = Backup(exportedAt: stamp); other.pregnancy = Pregnancy(dating: .dueDate(Day(2027, 5, 1))); other.parentName = "Autre"; other.settings = .init(appearance: "dark", weekly: false, discreet: true, reminders: true, lock: true)
        XCTAssertThrowsError(try Database.restore(other, into: c, defaults: prefs) { throw Broken() })
        // Comme dans l’app : le contexte en échec est abandonné, un neuf relit la base.
        let n = ModelContext(c.container); XCTAssertEqual(try Database.backup(n, now: stamp, defaults: prefs), before); XCTAssertNil(prefs.string(forKey: Pref.appearance))
    }
    /// Sur un vrai fichier : la restauration remplace une base remplie et survit à une réouverture.
    func testRestoreOverFilledStoreOnDisk() throws {
        let url = temp(), prefs = suite("disk"), wanted = try Database.backup(full(), now: stamp, defaults: prefs)
        do { let k = try Database.container(url: url); try DemoData.fill(k.mainContext, today: Day(2026, 9, 14), week: 30); try Database.restore(wanted, into: k.mainContext, defaults: prefs); XCTAssertEqual(try Database.backup(k.mainContext, now: stamp, defaults: prefs), wanted); withExtendedLifetime(k) {} }
        let again = try Database.container(url: url); XCTAssertEqual(try Database.backup(again.mainContext, now: stamp, defaults: prefs), wanted); withExtendedLifetime(again) {}
    }
    func testDamagedPhotoIsRefusedBeforeAnyChange() throws {
        let c = try full(), before = try c.fetchCount(FetchDescriptor<JournalEntry>()); var b = try Database.backup(c, now: stamp); b.loosePhotos = [.init(kind: "belly", date: stamp, caption: "", data: Data("pas une image".utf8))]
        XCTAssertThrowsError(try Database.restore(b, into: c, defaults: suite("photo"))) { XCTAssertEqual($0 as? Backup.ReadError, .invalid("photos")) }; XCTAssertEqual(try c.fetchCount(FetchDescriptor<JournalEntry>()), before)
    }
    /// Un ancien fichier ne retire jamais le verrouillage et remet les listes en place.
    func testRestoreKeepsLockAndRefillsChecklists() throws {
        let c = try full(), prefs = suite("lock"); prefs.set(true, forKey: Pref.lock)
        var b = Backup(exportedAt: stamp); b.pregnancy = Pregnancy(dating: .dueDate(Day(2027, 5, 1))); b.settings = .init(appearance: "system", weekly: true, discreet: false, reminders: false, lock: false)
        try Database.restore(b, into: c, defaults: prefs); XCTAssertTrue(prefs.bool(forKey: Pref.lock)); XCTAssertEqual(try c.fetchCount(FetchDescriptor<CheckItem>()), Library.checklists.count)
    }
    func testExportsArePurged() throws {
        let u = try Exports.write(Data([1]), name: "a/b.pdf"); XCTAssertEqual(u.lastPathComponent, "a-b.pdf"); Exports.purge(olderThan: 3600); XCTAssertTrue(FileManager.default.fileExists(atPath: u.path)); Exports.purge(); XCTAssertFalse(FileManager.default.fileExists(atPath: u.path))
    }
    func testDossierOnlyRepeatsWhatWasEntered() throws {
        let c = try full(), p = try XCTUnwrap(c.fetch(FetchDescriptor<Profile>()).first?.pregnancy)
        let parts = Dossier.parts(pregnancy: p, today: Day(2026, 9, 14), journal: try c.fetch(FetchDescriptor<JournalEntry>()), scans: try c.fetch(FetchDescriptor<ScanMeasure>()), questions: [])
        XCTAssertEqual(parts.map(\.title), ["Grossesse", "Poids, 28 derniers jours", "Tension, 28 derniers jours", "Symptômes notés, 28 derniers jours", "Échographies"]); XCTAssertTrue(Dossier.text(parts).contains("poids estimé 405 g"))
        XCTAssertEqual(Dossier.parts(pregnancy: p, today: Day(2026, 9, 14), journal: [], scans: [], questions: []).count, 1)
    }
    func testEraseRemovesEverything() throws {
        let c = try context(); try DemoData.fill(c, today: Day(2026, 9, 14), week: 21); try Database.eraseAll(c)
        XCTAssertEqual(try c.fetchCount(FetchDescriptor<Profile>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Appointment>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<JournalEntry>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Photo>()), 0)
        XCTAssertEqual(try c.fetchCount(FetchDescriptor<KickSession>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Contraction>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<CheckItem>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<FavoriteName>()), 0); XCTAssertEqual(try c.fetchCount(FetchDescriptor<Attachment>()), 0)
    }
    func testChecklistsAreSeededOnce() throws { let c = try context(); try Database.seedChecklists(c); try Database.seedChecklists(c); XCTAssertEqual(try c.fetchCount(FetchDescriptor<CheckItem>()), Library.checklists.count) }
    func testRedatingKeepsHistory() {
        let p = Profile(), a = Pregnancy(dating: .lastPeriod(Day(2026, 4, 1), cycle: 28)), b = Pregnancy(dating: .ultrasound(Day(2026, 6, 24), weeks: 12, days: 2))
        p.redate(to: a); XCTAssertTrue(p.history.isEmpty); p.redate(to: b); XCTAssertEqual(p.history, [a]); p.redate(to: b); XCTAssertEqual(p.history.count, 1)
    }
    func testAlbumPDF() throws {
        let c = try context(); try DemoData.fill(c, today: Day(2026, 9, 14), week: 21); let p = try XCTUnwrap(c.fetch(FetchDescriptor<Profile>()).first), photo = try XCTUnwrap(c.fetch(FetchDescriptor<Photo>()).first)
        let u = try AlbumPDF.make(profile: p, pages: [.init(day: Day(2026, 9, 1), caption: "Un", note: "Note", image: UIImage(data: photo.data)), .init(day: Day(2026, 9, 2), caption: "", note: "Deux", image: nil)])
        XCTAssertEqual(CGPDFDocument(u as CFURL)?.numberOfPages, 3)
    }
    func testBigJournalStaysFast() throws {
        let c = try context(); for i in 0..<2000 { let e = JournalEntry(date: Date(timeIntervalSince1970: Double(i) * 3600)); e.note = "Page \(i)"; e.weightKg = 60; c.insert(e) }; try c.save()
        let t = ContinuousClock().measure { _ = try? Database.backup(c).json() }
        XCTAssertLessThan(t, .seconds(5))
    }
}

@MainActor final class LogicTests: XCTestCase {
    private let preg = Pregnancy(dating: .lastPeriod(Day(2026, 4, 1), cycle: 28))
    func testRemindersPlan() {
        let now = Day(2026, 9, 14).date(hour: 8), at = Day(2026, 9, 20).date(hour: 9)
        let p = Reminders.plan(appointments: [("a", "Échographie secrète", at, 1440, false), ("b", "Fait", at, 60, true), ("c", "Sans", at, nil, false), ("d", "Passé", now.addingTimeInterval(60), 60, false)], pregnancy: preg, weekly: false, now: now)
        XCTAssertEqual(p.map(\.id), ["rdv-a"]); XCTAssertEqual(p[0].date, at.addingTimeInterval(-86400)); XCTAssertFalse((p[0].title + p[0].body).contains("secrète"))
    }
    func testRemindersNeverExceedSystemLimit() {
        let now = Day(2026, 4, 10).date(), many = (0..<90).map { (uid: "\($0)", title: "x", date: now.addingTimeInterval(Double($0 + 3) * 86400), reminder: Int?.some(60), done: false) }
        let p = Reminders.plan(appointments: many, pregnancy: preg, weekly: true, now: now); XCTAssertEqual(p.count, 60); XCTAssertEqual(p, p.sorted { $0.date < $1.date })
    }
    func testParentRemindersAreNeutralAndBounded() {
        let birth = Day(2027, 1, 8), p = Reminders.planParent(children: [("a", birth), ("b", birth)], mother: true, now: birth.date(hour: 8)); XCTAssertFalse(p.isEmpty); XCTAssertLessThanOrEqual(p.count, 30); XCTAssertEqual(Set(p.map(\.id)).count, p.count)
        for x in p { XCTAssertFalse((x.title + x.body).lowercased().contains("vaccin")) }; XCTAssertTrue(Reminders.planParent(children: [], mother: true, now: .now).isEmpty)
    }
    func testCareTimersSurviveRelaunch() {
        let d = UserDefaults(suiteName: "test-care")!; d.removePersistentDomain(forName: "test-care"); let t = Date(timeIntervalSince1970: 1_800_000_000)
        let a = CareTimers(defaults: d); a.startBreast(.left, child: "x", now: t); a.startSleep(child: "y", now: t); a.wake(child: "y")
        let b = CareTimers(defaults: d); XCTAssertEqual(b["x"].breast.seconds(.left, at: t + 60), 60); XCTAssertEqual(b["y"].sleepStart, t); XCTAssertEqual(b["y"].wakes, 1)
        b.startBreast(.right, child: "x", now: t + 60); b.pauseBreast(child: "x", now: t + 90); XCTAssertEqual(b["x"].breast.seconds(at: t + 900), 90); b.clearBreast(child: "x"); b.clearSleep(child: "y"); XCTAssertNil(d.data(forKey: CareTimers.key))
    }
    /// RealityKit doit retrouver le squelette et les matières des modèles, à tous les stades.
    func testModelsAreAnimated() async throws {
        for w in [1, 5, 6, 8, 9, 10, 14, 20, 26, 28, 34, 42] {
            let s = BabyScene(); await s.load(week: w); XCTAssertFalse(s.failed, "\(w)"); XCTAssertEqual(s.stage, w); let e = try XCTUnwrap(s.spin.children.first), r = BabyScene.rig(in: e)
            if w < 6 { XCTAssertNil(r, "\(w)"); continue }
            let rig = try XCTUnwrap(r, "\(w)"); XCTAssertTrue(rig.names.contains("tete"), rig.names.joined(separator: ",")); XCTAssertEqual(rig.names.contains("paupiere_g"), w >= 26); XCTAssertEqual(rig.model.model?.materials.count, w >= 28 ? 5 : w >= 26 ? 4 : 1, "\(w)")
            XCTAssertNotNil(e.findEntity(named: "placenta")); XCTAssertNotNil(e.findEntity(named: "cordon"))
            XCTAssertEqual(BabyScene.pose(rig, at: 5, week: w, blend: 0), rig.rest); if w > 7 { XCTAssertNotEqual(BabyScene.pose(rig, at: 5, week: w, blend: 1), rig.rest) }
        }
    }
    /// Mesures relevées dans le journal (lignes PERF). Les bornes sont larges : elles n’arrêtent qu’une vraie régression.
    func testPerformanceNumbers() async throws {
        func memory() -> Double { var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4); _ = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }; return Double(i.phys_footprint) / 1_048_576 }
        let clock = ContinuousClock(), scene = BabyScene(), before = memory()
        for w in [6, 12, 24, 40] { let t = await clock.measure { await scene.load(week: w) }; print("PERF modèle \(w) SA : \(t)"); XCTAssertLessThan(t, .seconds(8)) }
        for w in 1...42 { await scene.load(week: w) }
        print("PERF mémoire : \(Int(before)) Mo avant, \(Int(memory())) Mo après les 42 semaines")
        let s = clock.measure { for q in ["allaitement", "fièvre", "couche", "sommeil bébé", "vaccin"] { _ = Library.searchArticles(q) } }; print("PERF cinq recherches dans les articles : \(s)"); XCTAssertLessThan(s, .seconds(2))
    }
    func testMotionStaysWithinLimits() {
        for (j, r) in BabyMotion.reach { for w in [6, 8, 12, 24, 30, 42] { for i in 0..<400 { let a = BabyMotion.angles(j, at: Double(i) * 0.37, week: w); for k in 0..<3 { XCTAssertLessThanOrEqual(abs(a[k]), abs(r[k]) + 0.01); XCTAssertGreaterThanOrEqual(a[k] * r[k], -0.001) } } } }
        for i in 0..<200 { let t = Float(i) * 0.1; XCTAssertEqual(BabyMotion.eyelids(at: t, week: 25), 0) }; XCTAssertTrue((0..<140).contains { BabyMotion.eyelids(at: Float($0) * 0.1, week: 30) > 0.95 }); XCTAssertEqual(BabyMotion.angles("bras_g", at: 3, week: 6), .zero)
    }
    /// Sur iOS 18, RealityKit plantait parfois quand des modèles arrivaient pendant l’affichage d’une scène.
    func testRapidLoadingInALiveScene() async throws {
        let ws = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first), w = UIWindow(windowScene: ws); defer { w.isHidden = true }
        let rounds = ProcessInfo.processInfo.environment["LOAD_ROUNDS"].flatMap(Int.init) ?? 12
        var opened: [() -> BabyScene?] = []; let clock = ContinuousClock.now
        for i in 0..<rounds {
            let s = BabyScene(), week = 8 + (i * 5) % 34; s.organ = Organ.allCases[i % Organ.allCases.count]
            w.rootViewController = UIHostingController(rootView: BabyStage(scene: s, week: week)); w.makeKeyAndVisible()
            for _ in 0..<400 where s.empty || !s.spin.children.contains(where: { $0.name == "organes" }) { try await Task.sleep(for: .milliseconds(25)) }
            XCTAssertFalse(s.empty, "\(week) SA"); XCTAssertEqual(s.spin.children.count, week < (s.organ?.modelFrom ?? 0) ? 1 : 2, "\(week) SA")
            opened.append { [weak s] in s }
        }
        // Une scène fermée ne doit pas rester en mémoire.
        w.rootViewController = UIViewController(); try await Task.sleep(for: .seconds(1))
        let left = opened.count { $0() != nil }; print("PERF scènes : \(rounds) ouvertes en \(ContinuousClock.now - clock), \(left) encore en mémoire"); XCTAssertLessThanOrEqual(left, 1)
    }
    func testStillSceneReturnsToRest() async throws {
        let s = BabyScene(); await s.load(week: 30); let rig = try XCTUnwrap(BabyScene.rig(in: s.spin.children[0]))
        for _ in 0..<200 { s.tick(0.05, still: false) }; XCTAssertNotEqual(rig.model.jointTransforms, rig.rest); for _ in 0..<60 { s.tick(0.05, still: true) }; XCTAssertEqual(rig.model.jointTransforms, rig.rest)
        for _ in 0..<60 { s.tick(0.05, still: false) }; s.moving = false; for _ in 0..<60 { s.tick(0.05, still: false) }; XCTAssertEqual(rig.model.jointTransforms, rig.rest)
    }
    func testOrgansAndLook() async throws {
        let s = BabyScene(); await s.load(week: 24); s.organ = .heart; 
        // Deux demandes simultanées ne doivent pas afficher deux modèles, dont un non filtré.
        async let a: Void = s.loadOrgans(); async let b: Void = s.loadOrgans(); _ = await (a, b); XCTAssertEqual(s.spin.children.count, 2)
        s.dress(); let e = try XCTUnwrap(s.spin.children.first { $0.name == "organes" })
        s.frame(); XCTAssertEqual(s.zoom, Organ.heart.view.zoom); XCTAssertLessThan(abs(s.focus.y), 0.3); XCTAssertNotEqual(s.focus, .zero)
        for o in Organ.allCases { let x = try XCTUnwrap(e.findEntity(named: o.rawValue), o.rawValue); XCTAssertEqual(x.isEnabled, o == .heart) }
        s.isolated = true; s.dress(); XCTAssertFalse(s.spin.children[0].isEnabled); s.organ = nil; s.dress(); XCTAssertTrue(s.spin.children[0].isEnabled); XCTAssertFalse(e.isEnabled)
        let m = try XCTUnwrap(BabyScene.rig(in: s.spin.children[0])?.model); s.look.skin = .brown; s.dress(); // RealityKit rend la teinte en valeurs linéaires.
        func linear(_ c: UIColor) -> [CGFloat] { var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0; c.getRed(&r, green: &g, blue: &b, alpha: &a); return [r, g, b].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) } }
        let read = try XCTUnwrap((m.model?.materials.first as? PhysicallyBasedMaterial)?.baseColor.tint.cgColor.components); for (x, y) in zip(read, linear(BabyLook.Skin.brown.tint)) { XCTAssertEqual(x, y, accuracy: 0.01) }
        for w in [25, 26, 27, 28] { await s.load(week: w) }; XCTAssertLessThanOrEqual(s.cached, BabyScene.cacheSize)
    }
    func testJournalInput() {
        XCTAssertEqual(JournalInput(weight: "62,5", systolic: "", diastolic: "").kg, 62.5); XCTAssertNil(JournalInput(weight: "", systolic: "118", diastolic: "75").problem)
        XCTAssertNotNil(JournalInput(weight: "abc", systolic: "", diastolic: "").problem); XCTAssertNotNil(JournalInput(weight: "6", systolic: "", diastolic: "").problem)
        XCTAssertNotNil(JournalInput(weight: "", systolic: "118", diastolic: "").problem); XCTAssertNotNil(JournalInput(weight: "", systolic: "70", diastolic: "120").problem)
    }
    func testLiveKicksSurvivesRelaunch() {
        let d = UserDefaults(suiteName: "test-kicks")!; d.removePersistentDomain(forName: "test-kicks"); let k = LiveKicks(start: Date(timeIntervalSince1970: 100), times: [Date(timeIntervalSince1970: 110)])
        LiveKicks.store(k, d); XCTAssertEqual(LiveKicks.load(d), k); LiveKicks.store(nil, d); XCTAssertNil(LiveKicks.load(d))
    }
    func testDeepLinks() {
        let m = AppModel(arguments: ["-demo", "-uitest"]); m.open(URL(string: "tibaba://journal")!); XCTAssertEqual(m.tab, .journal)
        m.open(URL(string: "tibaba://contractions")!); XCTAssertEqual(m.tab, .tools); XCTAssertEqual(m.toolPath.count, 1)
        m.open(URL(string: "https://example.com/agenda")!); XCTAssertEqual(m.tab, .tools)
        m.open(URL(string: "tibaba://semaine/99")!); XCTAssertEqual(m.todayPath.count, 0)
    }
    func testNavigationFollowsTheStageOfLife() {
        let m = AppModel(arguments: ["-demo"]); m.tab = .agenda; m.enter(.parent); XCTAssertEqual(m.tab, .today)
        for u in ["repas", "changes", "dodo", "croissance", "vaccins", "retablissement"] { m.tab = .today; m.open(URL(string: "tibaba://" + u)!); XCTAssertEqual(m.tab, .care, u); XCTAssertEqual(m.carePath.count, 1, u) }
        m.open(URL(string: "tibaba://agenda")!); XCTAssertEqual(m.tab, .tools); m.tab = .care; m.night = true; m.enter(.pregnancy); XCTAssertEqual(m.tab, .today); XCTAssertFalse(m.night)
        let cold = AppModel(arguments: ["-demo", "-open", "repas"]); cold.enter(.parent); XCTAssertEqual(cold.tab, .care); XCTAssertEqual(cold.toolPath.count, 0)
    }
    func testEveryIllustrationExists() {
        for w in BabyArt.stages { XCTAssertNotNil(UIImage(named: String(format: "bebe-%02d", w))); XCTAssertNotNil(Bundle.main.url(forResource: String(format: "bebe-%02d", w), withExtension: "usdz"), "\(w)") }
        XCTAssertEqual(BabyArt.stages.count, 42)
        for k in SizeKind.allCases { for w in 5...42 { if let a = SizeGuide.item(k, week: w)?.art { XCTAssertNotNil(UIImage(named: a), a) } } }
        for e in EchoPlate.all { XCTAssertNotNil(UIImage(named: "echo-" + e.id), e.id) }
        for t in StoryTheme.allCases { XCTAssertNotNil(UIImage(named: t.art), t.art) }
        for o in Organ.allCases { XCTAssertNotNil(UIImage(systemName: o.icon), o.icon) }
        for w in 6...42 { XCTAssertNotNil(BabyScene.file("organes", week: w), "\(w)") }
        for k in ChecklistKind.allCases { XCTAssertNotNil(UIImage(named: k.art)) }
        for a in Library.articles { XCTAssertNotNil(UIImage(systemName: a.icon), a.icon) }
        for c in CareCategory.allCases { XCTAssertNotNil(UIImage(systemName: c.icon), c.icon) }
    }
    func testImportedPhotosAreResizedAndStripped() throws {
        let big = UIGraphicsImageRenderer(size: .init(width: 1500, height: 900)).jpegData(withCompressionQuality: 1) { $0.fill(CGRect(x: 0, y: 0, width: 1500, height: 900)) }
        let out = try XCTUnwrap(Images.compress(big, side: 500)), i = try XCTUnwrap(UIImage(data: out)); XCTAssertLessThanOrEqual(max(i.size.width, i.size.height), 500); XCTAssertNil(Images.compress(Data("x".utf8)))
        let src = try XCTUnwrap(CGImageSourceCreateWithData(out as CFData, nil)), props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]; XCTAssertNil(props?[kCGImagePropertyGPSDictionary])
    }
    /// Contraste des textes, en clair et en sombre.
    func testTextContrast() {
        func lum(_ c: UIColor) -> Double { var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0; c.getRed(&r, green: &g, blue: &b, alpha: nil); func f(_ x: CGFloat) -> Double { x <= 0.03928 ? Double(x) / 12.92 : pow((Double(x) + 0.055) / 1.055, 2.4) }; return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b) }
        for style in [UIUserInterfaceStyle.light, .dark] {
            let t = UITraitCollection(userInterfaceStyle: style)
            func ratio(_ a: Color, _ b: Color) -> Double { let x = lum(UIColor(a).resolvedColor(with: t)), y = lum(UIColor(b).resolvedColor(with: t)); return (max(x, y) + 0.05) / (min(x, y) + 0.05) }
            let pairs: [(String, Color, Color)] = [("ink", Tint.ink, Tint.paper), ("soft/paper", Tint.inkSoft, Tint.paper), ("soft/surface", Tint.inkSoft, Tint.surface), ("soft/sunken", Tint.inkSoft, Tint.sunken), ("soft/blush", Tint.inkSoft, Tint.blush), ("soft/lilac", Tint.inkSoft, Tint.lilac), ("soft/sand", Tint.inkSoft, Tint.sand), ("soft/alert", Tint.inkSoft, Tint.alertSoft), ("rose/paper", Tint.rose, Tint.paper), ("rose/blush", Tint.rose, Tint.blush), ("mauve/lilac", Tint.mauve, Tint.lilac), ("clay/sand", Tint.clay, Tint.sand), ("sage/sageSoft", Tint.sage, Tint.sageSoft), ("alert/alertSoft", Tint.alert, Tint.alertSoft), ("white/rose", .white, Tint.roseFill), ("white/alert", .white, Tint.alertFill)]
            for (n, a, b) in pairs { XCTAssertGreaterThanOrEqual(ratio(a, b), 4.5, "\(n) \(style == .dark ? "sombre" : "clair")") }
        }
    }
}

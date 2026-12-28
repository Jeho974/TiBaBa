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
    func testEveryIllustrationExists() {
        for w in BabyArt.stages { XCTAssertNotNil(UIImage(named: String(format: "bebe-%02d", w))); XCTAssertNotNil(Bundle.main.url(forResource: String(format: "bebe-%02d", w), withExtension: "usdz"), "\(w)") }
        for w in 4...42 { if let a = Growth.at(week: w).comparison?.art { XCTAssertNotNil(UIImage(named: a), a) } }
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

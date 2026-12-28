import XCTest
@testable import TiBaBaCore

private let paris = TimeZone(identifier: "Europe/Paris")!, reunion = TimeZone(identifier: "Indian/Reunion")!
private func at(_ d: Day, _ h: Int, _ m: Int = 0, _ z: TimeZone = reunion) -> Date { d.date(hour: h, timeZone: z).addingTimeInterval(Double(m) * 60) }

final class InfantTests: XCTestCase {
    func testAge() {
        XCTAssertNil(InfantAge(birth: Day(2027, 1, 2), on: Day(2027, 1, 1)))
        func t(_ d: Day) -> String? { InfantAge(birth: Day(2027, 1, 1), on: d)?.text }
        XCTAssertEqual(t(Day(2027, 1, 1)), "Né aujourd’hui"); XCTAssertEqual(t(Day(2027, 1, 2)), "1 jour"); XCTAssertEqual(t(Day(2027, 1, 23)), "3 semaines et 1 jour")
        XCTAssertEqual(t(Day(2027, 6, 1)), "5 mois"); XCTAssertEqual(t(Day(2029, 3, 1)), "2 ans et 2 mois")
        XCTAssertEqual(InfantAge(birth: Day(2027, 1, 31), on: Day(2027, 2, 28))?.months, InfantAge(birth: Day(2027, 1, 31), on: Day(2027, 2, 28)).map { $0.months })
    }
    func testCorrectedAge() {
        let due = Day(2027, 3, 1)
        XCTAssertFalse(InfantAge.isPreterm(birth: due - 28, due: due)); XCTAssertTrue(InfantAge.isPreterm(birth: due - 29, due: due))
        XCTAssertNil(InfantAge.corrected(birth: due - 10, due: due, on: due + 30)); XCTAssertEqual(InfantAge.corrected(birth: due - 60, due: due, on: due + 30)?.days, 30); XCTAssertNil(InfantAge.corrected(birth: due - 60, due: due, on: due - 1))
    }
    func testBirthIsNeverDeduced() {
        let p = Pregnancy(dating: .dueDate(Day(2027, 1, 10)))
        XCTAssertFalse(BirthRules.canDeclare(p, on: p.origin + 100)); XCTAssertTrue(BirthRules.canDeclare(p, on: p.dueDate)); XCTAssertTrue(BirthRules.suggests(p, on: p.origin + 36 * 7)); XCTAssertFalse(BirthRules.suggests(p, on: p.origin + 36 * 7 - 1))
        XCTAssertFalse(BirthRules.accepts(p.dueDate + 1, pregnancy: p, today: p.dueDate)); XCTAssertTrue(BirthRules.accepts(p.dueDate, pregnancy: p, today: p.dueDate))
        XCTAssertEqual(BirthRules.registryDeadline(Day(2026, 12, 21)), Day(2026, 12, 28)) // lundi + 5 = samedi, reporté au lundi
        XCTAssertEqual(BirthRules.registryDeadline(Day(2026, 12, 23)), Day(2026, 12, 28))
    }
}

final class CareTests: XCTestCase {
    let d = Day(2027, 2, 10)
    func testBreastTimerSurvivesClosing() throws {
        var t = BreastTimer(); let s = at(d, 22, 50); XCTAssertNil(t.finish(at: s))
        t.start(.left, at: s); t.start(.left, at: s + 60)
        t = try JSONDecoder().decode(BreastTimer.self, from: JSONEncoder().encode(t)) // fermeture de l’app
        t.start(.right, at: s + 600); XCTAssertEqual(t.running, .right); t.pause(at: s + 900); XCTAssertNil(t.running); t.start(.left, at: s + 1200)
        let f = try XCTUnwrap(t.finish(at: s + 1500)); XCTAssertEqual(f.left, 900); XCTAssertEqual(f.right, 300); XCTAssertEqual(f.end, s + 1500)
    }
    func testForgottenTimerAndClockChange() throws {
        var t = BreastTimer(); let s = at(d, 8); t.start(.left, at: s)
        XCTAssertTrue(t.forgotten(at: s + 90_000)); XCTAssertEqual(try XCTUnwrap(t.finish(at: s + 90_000)).left, BreastTimer.limit)
        XCTAssertEqual(t.seconds(at: s - 500), 0) // horloge reculée
        t.pause(at: s - 500); XCTAssertEqual(t.seconds(at: s), 0)
    }
    func testSleepAcrossMidnightAndDaylightSaving() {
        let night = SleepSample(start: at(d, 21), end: at(d + 1, 6), kind: .night, wakes: 2), days = CareStats.days(d...(d + 1), sleeps: [night], timeZone: reunion)
        XCTAssertEqual(days.map(\.sleep), [10_800.0, 21_600.0]); XCTAssertEqual(days[0].longest, 32_400)
        let spring = Day(2027, 3, 27), s = SleepSample(start: at(spring, 22, 0, paris), end: at(spring + 1, 7, 0, paris), kind: .night)
        XCTAssertEqual(CareStats.days(spring...(spring + 1), sleeps: [s], timeZone: paris).map(\.sleep), [7_200.0, 21_600.0]) // une heure en moins cette nuit-là
        XCTAssertEqual(CareStats.days(d...(d + 1), sleeps: [night], timeZone: paris).reduce(0) { $0 + $1.sleep }, night.duration) // changement de fuseau
    }
    func testTotals() {
        let now = at(d, 12), feeds = [FeedSample(kind: .breast, start: now - 3600, end: now - 3000, left: 400, right: 200), .init(kind: .bottle, start: now - 90_000, end: now - 89_000, ml: 90), .init(kind: .bottle, start: now - 7200, end: now - 7000, ml: 60)]
        let x = CareStats.last24h(at: now, feeds: feeds, diapers: [.init(date: now - 10, kind: .mixed), .init(date: now - 20, kind: .wet), .init(date: now + 20, kind: .wet)], sleeps: [.init(start: now - 90_000, end: now - 80_000, kind: .night)])
        XCTAssertEqual([x.feeds, x.bottles, x.ml, x.wet, x.dirty, x.diapers], [1, 1, 60, 2, 1, 2]); XCTAssertEqual(x.sleep, 6400); XCTAssertEqual(x.breastSeconds, 600)
        XCTAssertEqual(CareStats.days(d...d).count, 1); XCTAssertEqual(CareStats.last24h(at: now).feeds, 0)
        XCTAssertTrue(CareStats.overlaps(.init(start: now, end: now + 60, kind: .nap), with: [.init(start: now + 30, end: now + 90, kind: .nap)])); XCTAssertFalse(CareStats.overlaps(.init(start: now, end: now + 60, kind: .nap), with: [.init(start: now + 60, end: now + 90, kind: .nap)]))
        XCTAssertEqual(CareStats.ago(now - 7500, now: now), "il y a 2\u{00A0}h\u{00A0}05"); XCTAssertEqual(CareStats.hours(3600), "1\u{00A0}h"); XCTAssertEqual(SleepKind.suggested(hour: 21), .night); XCTAssertEqual(SleepKind.suggested(hour: 14), .nap)
    }
}

final class ParenthoodBackupTests: XCTestCase {
    private let t = Date(timeIntervalSince1970: 1_800_000_000)
    private func sample() -> Backup {
        var b = Backup(exportedAt: t); b.pregnancy = Pregnancy(dating: .dueDate(Day(2027, 1, 10)))
        var p = Backup.Parenthood(); p.phase = .parent; p.activeChild = "a"; p.birthMode = .cesarean
        p.children = [.init(uid: "a", name: "Alix", sex: "f", birth: Day(2027, 1, 8), birthMinutes: 615, due: Day(2027, 1, 10), grams: 3250, millimeters: 500, headMm: 345, archive: "g1", photo: Data([1])), .init(uid: "b", name: "=Noé", sex: "m", birth: Day(2027, 1, 8), archive: "g1", order: 1)]
        p.archives = [.init(uid: "g1", pregnancy: b.pregnancy!, endedOn: Day(2027, 1, 8), babyName: "Alix", checks: [.init(list: "bag", title: "Bonnet", done: true)])]
        p.feeds = [.init(child: "a", sample: .init(kind: .breast, start: t, end: t + 900, left: 500, right: 300)), .init(child: "b", sample: .init(kind: .bottle, start: t, end: t, ml: 60), milk: "1er âge")]
        p.diapers = [.init(child: "a", sample: .init(date: t, kind: .mixed))]; p.sleeps = [.init(child: "a", sample: .init(start: t, end: t + 7200, kind: .nap, wakes: 1))]
        p.growth = [.init(child: "a", date: t, grams: 3400)]; p.doses = [.init(child: "a", key: "hexa-1", date: t)]; p.recovery = [.init(date: t, mood: 3, bleeding: .light, discomforts: ["Cicatrice"])]; p.stories = [.init(key: "bebe:30:2", date: t)]
        b.parenthood = p; return b
    }
    func testRoundTrip() throws { let b = sample(); XCTAssertEqual(try Backup.read(b.json()), b); XCTAssertTrue(b.contents.contains("2 enfants")); XCTAssertTrue(b.contents.contains("7 soins notés")) }
    func testReadsVersion2() throws {
        var b = sample(); b.parenthood = nil; b.schema = 2; let r = try Backup.read(b.json()); XCTAssertNil(r.parenthood); XCTAssertFalse(r.isPartial)
    }
    func testInvalidIsRefused() {
        func refuse(_ change: (inout Backup.Parenthood) -> Void, line: UInt = #line) { var b = sample(); change(&b.parenthood!); XCTAssertThrowsError(try Backup.read(b.json()), line: line) { if case .invalid = $0 as? Backup.ReadError {} else { XCTFail("\($0)", line: line) } } }
        refuse { $0.children[1].uid = "a" }; refuse { $0.activeChild = "z" }; refuse { $0.feeds[0].child = "z" }; refuse { $0.feeds[1].sample.ml = 9000 }; refuse { $0.children[0].grams = 5 }; refuse { $0.children = []; $0.activeChild = "" }
        refuse { $0.recovery[0].pain = 9 }; refuse { $0.growth[0].headMm = 5 }; refuse { $0.sleeps[0].sample.end = self.t + 200_000 }; refuse { $0.children[0].birthMinutes = 1440 }
    }
    func testCareCSV() { let c = sample().careCSV(timeZone: TimeZone(secondsFromGMT: 0)!); XCTAssertEqual(c.components(separatedBy: "\r\n").count, 7); XCTAssertTrue(c.contains("60 ml 1er âge")); XCTAssertTrue(c.contains("'=Noé")) }
    func testWidgetNeverCarriesCareWithoutConsent() throws {
        let g = BabyGlance(birth: Day(2027, 1, 8), showCare: false, lastFeed: t, nextSide: .left, lastDiaper: t, asleepSince: t)
        XCTAssertNil(g.lastFeed); XCTAssertNil(g.nextSide); XCTAssertNil(g.lastDiaper); XCTAssertNil(g.asleepSince)
        let old = #"{"pregnancy":\#(String(data: try JSONEncoder().encode(Pregnancy(dating: .dueDate(Day(2027, 1, 10)))), encoding: .utf8)!),"hideDetails":false}"#
        XCTAssertNil(try JSONDecoder().decode(WidgetSnapshot.self, from: Data(old.utf8)).baby)
    }
}

final class DisplayTests: XCTestCase {
    func testPhoneNumbers() { XCTAssertEqual(Format.phone("0262000000"), "02\u{00A0}62\u{00A0}00\u{00A0}00\u{00A0}00"); XCTAssertEqual(Format.phone("0800003456"), "0\u{00A0}800\u{00A0}00\u{00A0}34\u{00A0}56"); XCTAssertEqual(Format.phone("3114"), "3114"); XCTAssertEqual(Format.phone("+262262000000"), "+262262000000") }
    func testOneStoryPerTheme() {
        let p = Pregnancy(dating: .dueDate(Day(2027, 1, 29)))
        for d in 0..<294 { let s = Stories.daily(for: p.status(on: p.origin + d)); XCTAssertEqual(Set(s.map(\.theme)).count, s.count, "\(d)"); XCTAssertGreaterThanOrEqual(s.count, 3, "\(d)") }
        for d in 0..<365 { let s = Stories.daily(ageDays: d); XCTAssertEqual(Set(s.map(\.theme)).count, s.count, "\(d)"); XCTAssertGreaterThanOrEqual(s.count, 2, "\(d)") }
    }
}
final class LifeLineTests: XCTestCase {
    func testLabelsAcrossTwoPregnancies() {
        let a = Pregnancy(dating: .lastPeriod(Day(2026, 1, 1), cycle: 28)), b = Pregnancy(dating: .lastPeriod(Day(2028, 1, 1), cycle: 28)), birth = Day(2026, 10, 1)
        let l = LifeLine(current: b, past: [.init(pregnancy: a, ended: birth)], births: [birth])
        XCTAssertEqual(l.label(Day(2026, 1, 15)), a.status(on: Day(2026, 1, 15)).amenorrhea); XCTAssertEqual(l.label(birth), "Jour de la naissance"); XCTAssertEqual(l.label(birth + 3), "3 jours après la naissance"); XCTAssertEqual(l.label(Day(2028, 2, 1)), b.status(on: Day(2028, 2, 1)).amenorrhea)
        XCTAssertEqual(l.chapter(birth + 5), "Le premier mois"); XCTAssertEqual(l.chapter(birth.adding(months: 3)), "3 mois")
        XCTAssertEqual(LifeLine(current: a).label(Day(2025, 12, 1)), a.status(on: Day(2025, 12, 1)).amenorrhea)
    }
    func testInfantInput() {
        XCTAssertEqual(InfantInput.grams("3,25"), 3250); XCTAssertEqual(InfantInput.grams("3 250"), 3250); XCTAssertEqual(InfantInput.grams("0,9"), 900)
        for bad in ["", "abc", "0", "-3", "3,2,5", "99999999999999999999", "31"] { XCTAssertNil(InfantInput.grams(bad), bad) }
        XCTAssertEqual(InfantInput.millimeters("50,5", InfantBounds.millimeters), 505); XCTAssertNil(InfantInput.millimeters("505", InfantBounds.millimeters)); XCTAssertNil(InfantInput.millimeters("5", InfantBounds.headMm))
        XCTAssertEqual(InfantInput.kilos(3250), "3,25"); XCTAssertEqual(InfantInput.centimeters(505), "50,5")
    }
}

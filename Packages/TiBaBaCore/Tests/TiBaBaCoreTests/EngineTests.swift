import XCTest
@testable import TiBaBaCore

final class DayTests: XCTestCase {
    func testRoundTripOverTwoCenturies() {
        var d = Day(1900, 1, 1), y = 1900, m = 1, j = 1
        while y < 2101 {
            let c = d.components
            XCTAssertTrue(c == (y, m, j), "\(c)")
            j += 1; if j > Day.daysIn(month: m, year: y) { j = 1; m += 1; if m > 12 { m = 1; y += 1 } }
            d = d + 1
        }
    }
    func testKnownValues() {
        XCTAssertEqual(Day(1970, 1, 1).ordinal, 0)
        XCTAssertEqual(Day(2024, 2, 29) + 1, Day(2024, 3, 1))
        XCTAssertEqual(Day(2023, 2, 28) + 1, Day(2023, 3, 1))
        XCTAssertFalse(Day.isLeap(2100)); XCTAssertTrue(Day.isLeap(2000))
        XCTAssertEqual(Day(2026, 12, 27).isoWeekday, 7)
        XCTAssertEqual(Day(1969, 12, 31).isoWeekday, 3)
    }
    func testMonths() {
        XCTAssertEqual(Day(2025, 1, 31).adding(months: 1), Day(2025, 2, 28))
        XCTAssertEqual(Day(2024, 1, 31).adding(months: 1), Day(2024, 2, 29))
        XCTAssertEqual(Day(2025, 1, 15).adding(months: -13), Day(2023, 12, 15))
        XCTAssertEqual(Day(2025, 3, 30).wholeMonths(since: Day(2025, 1, 31)), 1)
        XCTAssertEqual(Day(2025, 2, 27).wholeMonths(since: Day(2025, 1, 31)), 0)
    }
    func testTimeZones() {
        // 26 décembre 2026, 21 h UTC : déjà le 27 à La Réunion, encore le 26 à Paris.
        let instant = Day(2026, 12, 26).date(hour: 21, timeZone: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(Day(instant, timeZone: TimeZone(identifier: "Indian/Reunion")!), Day(2026, 12, 27))
        XCTAssertEqual(Day(instant, timeZone: TimeZone(identifier: "Europe/Paris")!), Day(2026, 12, 26))
        XCTAssertEqual(Day(instant, timeZone: TimeZone(identifier: "Pacific/Honolulu")!), Day(2026, 12, 26))
    }
    func testDaylightSavingNeverShiftsDays() {
        for zone in ["Europe/Paris", "America/Montreal", "Pacific/Auckland", "Indian/Reunion"] {
            let tz = TimeZone(identifier: zone)!
            for i in 0..<730 { let d = Day(2026, 1, 1) + i; XCTAssertEqual(Day(d.date(timeZone: tz), timeZone: tz), d) }
        }
    }
    func testFormatting() {
        XCTAssertEqual(Day(2026, 5, 1).formatted(), "1er mai 2026")
        XCTAssertEqual(Day(2026, 12, 27).formatted(.full), "dimanche 27 décembre")
        XCTAssertEqual(Day(2026, 2, 3).formatted(.iso), "2026-02-03")
    }
}

final class PregnancyTests: XCTestCase {
    let lmp = Day(2026, 1, 1)
    var p: Pregnancy { Pregnancy(dating: .lastPeriod(lmp, cycle: 28)) }

    func testFrenchTerm() {
        XCTAssertEqual(p.dueDate, Day(2026, 10, 15))
        XCTAssertEqual(p.conception, Day(2026, 1, 15))
        XCTAssertEqual(Pregnancy(dating: .lastPeriod(lmp, cycle: 28), convention: .international).dueDate, Day(2026, 10, 8))
    }
    func testCycleLengthMovesOrigin() {
        XCTAssertEqual(Pregnancy(dating: .lastPeriod(lmp, cycle: 32)).dueDate, p.dueDate + 4)
        XCTAssertEqual(Pregnancy(dating: .lastPeriod(lmp, cycle: 25)).dueDate, p.dueDate - 3)
    }
    func testAllMethodsAgree() {
        let methods: [Dating] = [.conception(lmp + 14), .dueDate(p.dueDate), .ultrasound(lmp + 87, weeks: 12, days: 3), .ivf(transfer: lmp + 19, embryoAge: 5), .ivf(transfer: lmp + 17, embryoAge: 3), .ivf(transfer: lmp + 14, embryoAge: 0)]
        for m in methods { XCTAssertEqual(Pregnancy(dating: m).origin, lmp, "\(m)") }
    }
    func testStatus() {
        let s = p.status(on: lmp + 150)
        XCTAssertEqual([s.weeks, s.days, s.gestationWeeks, s.gestationDays], [21, 3, 19, 3])
        XCTAssertEqual(s.amenorrhea, "21 SA + 3 j"); XCTAssertEqual(s.gestation, "19 SG + 3 j")
        XCTAssertEqual(s.daysRemaining, 137); XCTAssertEqual(s.trimester, .second)
        XCTAssertEqual(p.status(on: lmp + 147).amenorrhea, "21 SA")
    }
    func testTrimesterBoundaries() {
        XCTAssertEqual(p.status(on: lmp + 15 * 7 - 1).trimester, .first); XCTAssertEqual(p.status(on: lmp + 15 * 7).trimester, .second)
        XCTAssertEqual(p.status(on: lmp + 28 * 7 - 1).trimester, .second); XCTAssertEqual(p.status(on: lmp + 28 * 7).trimester, .third)
    }
    func testMonths() {
        XCTAssertEqual(p.status(on: lmp).month, 1)
        XCTAssertEqual(p.status(on: Day(2026, 2, 14)).month, 1); XCTAssertEqual(p.status(on: Day(2026, 2, 15)).month, 2)
        XCTAssertEqual(p.status(on: Day(2026, 9, 15)).month, 9); XCTAssertEqual(p.status(on: Day(2026, 11, 1)).month, 9)
        for m in 1...9 { XCTAssertEqual(p.status(on: p.start(ofMonth: m)).month, m) }
    }
    func testLimits() {
        let before = p.status(on: lmp - 5), after = p.status(on: p.dueDate + 9)
        XCTAssertEqual(before.weeks, 0); XCTAssertEqual(before.progress, 0); XCTAssertEqual(before.guideWeek, 1)
        XCTAssertTrue(after.isPastDue); XCTAssertEqual(after.progress, 1); XCTAssertEqual(after.guideWeek, 42); XCTAssertEqual(after.daysRemaining, -9)
        XCTAssertEqual(p.status(on: p.dueDate + 40).guideWeek, 42)
    }
    func testLeapYear() {
        XCTAssertEqual(Pregnancy(dating: .lastPeriod(Day(2023, 12, 1), cycle: 28)).dueDate, Day(2024, 9, 13))
        XCTAssertEqual(Pregnancy(dating: .lastPeriod(Day(2024, 2, 29), cycle: 28)).dueDate, Day(2024, 12, 12))
    }
    func testValidation() {
        let t = lmp + 100
        XCTAssertNil(p.validate(on: t))
        XCTAssertEqual(Pregnancy(dating: .lastPeriod(lmp, cycle: 60)).validate(on: t), .cycleOutOfRange)
        XCTAssertEqual(Pregnancy(dating: .lastPeriod(t + 1, cycle: 28)).validate(on: t), .inFuture)
        XCTAssertEqual(Pregnancy(dating: .ultrasound(t, weeks: 50, days: 0)).validate(on: t), .ultrasoundTermOutOfRange)
        XCTAssertEqual(Pregnancy(dating: .ultrasound(t, weeks: 12, days: 7)).validate(on: t), .ultrasoundTermOutOfRange)
        XCTAssertEqual(Pregnancy(dating: .ivf(transfer: t, embryoAge: 9)).validate(on: t), .embryoAgeOutOfRange)
        XCTAssertEqual(p.validate(on: lmp + 309), .tooOld); XCTAssertNil(p.validate(on: lmp + 308))
        XCTAssertEqual(Pregnancy(dating: .dueDate(t + 400)).validate(on: t), .inFuture)
    }
    func testCodable() throws {
        for d: Dating in [.lastPeriod(lmp, cycle: 30), .conception(lmp), .dueDate(lmp), .ultrasound(lmp, weeks: 12, days: 2), .ivf(transfer: lmp, embryoAge: 5)] {
            let a = Pregnancy(dating: d, babies: 2)
            XCTAssertEqual(try JSONDecoder().decode(Pregnancy.self, from: JSONEncoder().encode(a)), a)
        }
    }
}

final class CarePlanTests: XCTestCase {
    let p = Pregnancy(dating: .lastPeriod(Day(2026, 1, 1), cycle: 28))
    func step(_ id: String) -> CareStep { CarePlan.steps(for: p, reunion: true).first { $0.id == id }! }
    func testWindows() {
        XCTAssertEqual(step("echo1").window, p.day(weeks: 11)...p.day(weeks: 13, days: 6))
        XCTAssertEqual(step("hgpo").window.lowerBound, p.day(weeks: 24))
        XCTAssertEqual(step("c7").window.upperBound, p.dueDate)
        XCTAssertEqual(step("naissance").window, (p.dueDate + 1)...(p.dueDate + 5))
    }
    func testSevenConsultationsThreeUltrasounds() {
        let s = CarePlan.steps(for: p)
        XCTAssertEqual(s.filter { $0.id.hasPrefix("c") && Int($0.id.dropFirst()) != nil }.count, 7)
        XCTAssertEqual(s.filter { $0.category == .ultrasound }.count, 3)
        XCTAssertEqual(Set(s.map(\.id)).count, s.count)
    }
    func testReunion() {
        XCTAssertTrue(step("declaration").summary.contains("CGSS"))
        XCTAssertFalse(CarePlan.steps(for: p).contains { $0.id == "moustiques" })
    }
    func testPostnatalInterviewAndSeasonalVaccines() {
        XCTAssertEqual(step("entretienpostnatal").window, (p.dueDate + 22)...(p.dueDate + 56))
        XCTAssertEqual(step("postnatal").window.upperBound, p.dueDate + 56)
        XCTAssertEqual(step("grippe").window, p.origin...p.dueDate)
    }
    func testReferencesExist() { for s in CarePlan.steps(for: p, reunion: true) { XCTAssertNotNil(Reference.get(s.reference), s.id) } }
    func testEveryConceptionDayProducesValidWindows() { for i in 0..<1500 { _ = CarePlan.steps(for: Pregnancy(dating: .conception(Day(2024, 1, 1) + i)), reunion: true) } }
}

final class LeaveTests: XCTestCase {
    let due = Day(2026, 10, 15)
    func testLegalDurations() {
        for (kids, babies, pre, post) in [(0, 1, 6, 10), (1, 1, 6, 10), (2, 1, 8, 18), (0, 2, 12, 22), (3, 2, 12, 22), (0, 3, 24, 22)] {
            let l = MaternityLeave(dueDate: due, childrenAlready: kids, babies: babies)
            XCTAssertEqual([l.prenatalWeeks, l.postnatalWeeks], [pre, post])
            XCTAssertEqual(l.end - l.start + 1, (pre + post) * 7)
        }
    }
    func testShiftIsClamped() {
        XCTAssertEqual(MaternityLeave(dueDate: due, childrenAlready: 0, babies: 1, shift: 9).prenatalWeeks, 3)
        XCTAssertEqual(MaternityLeave(dueDate: due, childrenAlready: 0, babies: 1, shift: -2).prenatalWeeks, 6)
        XCTAssertEqual(MaternityLeave(dueDate: due, childrenAlready: 2, babies: 1, shift: -2).prenatalWeeks, 10)
        XCTAssertEqual(MaternityLeave(dueDate: due, childrenAlready: 0, babies: 2, shift: -4).prenatalWeeks, 16)
    }
    func testPaternity() {
        let a = PaternityLeave(birth: due, babies: 1), b = PaternityLeave(birth: due, babies: 2)
        XCTAssertEqual(a.totalDays, 25); XCTAssertEqual(b.totalDays, 32); XCTAssertEqual(a.deadline, Day(2027, 4, 15)); XCTAssertEqual(a.notifyBy, Day(2026, 9, 15))
    }
}

final class TrackingTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func series(_ n: Int, every: Double, last: Double = 50, from: Double = 0) -> [ContractionSample] { (0..<n).map { let s = t0.addingTimeInterval(from + Double($0) * every); return .init(start: s, end: s.addingTimeInterval(last)) } }
    func testAverages() {
        let s = ContractionSummary(series(5, every: 300), week: 40)
        XCTAssertEqual(s.averageInterval, 300); XCTAssertEqual(s.averageDuration, 50); XCTAssertEqual(s.advice, .regular)
    }
    func testPretermRegularContractionsAlwaysAlert() { XCTAssertEqual(ContractionSummary(series(4, every: 480), week: 30).advice, .callPreterm) }
    func testIrregularOrFew() {
        XCTAssertEqual(ContractionSummary(series(2, every: 300), week: 40).advice, .observe)
        let mixed = series(1, every: 1) + series(1, every: 1, from: 200) + series(1, every: 1, from: 1500) + series(1, every: 1, from: 1700)
        XCTAssertEqual(ContractionSummary(mixed, week: 40).advice, .observe)
    }
    /// Une vieille série régulière ne doit plus rien déclencher le lendemain.
    func testFinishedSeriesNeverAlerts() {
        let old = series(5, every: 300), end = old.last!.end
        XCTAssertEqual(ContractionSummary(old, week: 30, now: end.addingTimeInterval(60)).advice, .callPreterm)
        XCTAssertEqual(ContractionSummary(old, week: 30, now: end.addingTimeInterval(1801)).advice, .ended)
        let next = ContractionSummary(old + series(1, every: 1, from: 86400), week: 40, now: t0.addingTimeInterval(86460))
        XCTAssertEqual(next.count, 1); XCTAssertEqual(next.advice, .observe); XCTAssertNil(next.averageInterval)
    }
    func testSeriesAreSplit() { XCTAssertEqual(ContractionSummary.series(series(2, every: 300, from: 9000) + series(5, every: 300)).map(\.count), [5, 2]); XCTAssertTrue(ContractionSummary.series([]).isEmpty) }
    func testNoMessageAsksToWait() {
        XCTAssertTrue(ContractionSummary(series(1, every: 300), week: 30).message.contains("Appelez")); XCTAssertTrue(ContractionSummary(series(1, every: 300), week: 40).message.contains("appelez"))
    }
    func testGapStartsNewSeries() { XCTAssertEqual(ContractionSummary(series(5, every: 300) + series(2, every: 300, from: 9000), week: 40).count, 2) }
    func testEmptyAndReversedDates() {
        XCTAssertEqual(ContractionSummary([], week: nil).count, 0)
        XCTAssertEqual(ContractionSample(start: t0, end: t0.addingTimeInterval(-5)).duration, 0)
    }
    func testKicks() { XCTAssertEqual(KickSummary(times: [t0, t0 + 10, t0 + 9999], start: t0, end: t0 + 600).count, 2) }
}

final class GrowthTests: XCTestCase {
    func testMonotonic() {
        for w in 5..<42 { XCTAssertLessThan(Growth.at(week: w).millimeters!, Growth.at(week: w + 1).millimeters!) }
        for w in 10..<42 { XCTAssertLessThan(Growth.at(week: w).grams!, Growth.at(week: w + 1).grams!) }
    }
    func testTexts() {
        XCTAssertEqual(Growth.at(week: 12).lengthText, "5,4 cm"); XCTAssertEqual(Growth.at(week: 30).weightText, "1,6 kg"); XCTAssertEqual(Growth.at(week: 7).lengthText, "1 cm")
        XCTAssertNil(Growth.at(week: 2).lengthText); XCTAssertEqual(Growth.at(week: 24).weightText, "670 g")
    }
}

final class BackupTests: XCTestCase {
    private let when = Date(timeIntervalSince1970: 1_800_000_000)
    private func sample() -> Backup {
        var b = Backup(exportedAt: when); b.parentName = "Camille"; b.favoriteNames = ["Zoé"]; b.nameRatings = [3]; b.pregnancy = Pregnancy(dating: .dueDate(Day(2027, 1, 10)))
        b.journal = [.init(date: when, weightKg: 62.4, symptoms: ["Nausées"], note: "Douce journée")]; b.journal[0].photos = [.init(kind: "belly", date: when, caption: "Ventre", data: Data([1, 2, 3]))]
        var a = Backup.Appointment(title: "Écho", date: when, category: "ultrasound", place: "", notes: "", done: false); a.stepID = "echo2"; a.reminder = 60; a.uid = "u1"; a.files = [.init(name: "r.pdf", isImage: false, data: Data([255, 0]))]; b.appointments = [a]
        b.family = .init(babySex: "f", childrenAlready: 2, inReunion: false, maternityPhone: "0262", previousDatings: [b.pregnancy!]); b.settings = .init(appearance: "dark", weekly: false, discreet: true, reminders: true, lock: true)
        b.scans = [.init(date: when, grams: 410, headMm: 190, abdomenMm: nil, femurMm: 35, note: "")]; b.saved = [.init(kind: "food", key: "Miel")]
        return b
    }
    func testRoundTrip() throws { let b = sample(); XCTAssertEqual(try Backup.read(b.json()), b); XCTAssertEqual(b.contents, "1 rendez-vous, 1 page de journal, 1 photo, 1 document") }
    /// Un fichier exporté par la 1.0.0 ou la 1.0.1 doit rester lisible.
    func testReadsVersion1() throws {
        var o = try XCTUnwrap(JSONSerialization.jsonObject(with: sample().json()) as? [String: Any]); o["schema"] = 1
        for k in ["family", "settings", "nameRatings", "loosePhotos", "scans", "saved"] { o[k] = nil }
        o["appointments"] = (o["appointments"] as! [[String: Any]]).map { $0.filter { !["stepID", "reminder", "uid", "files"].contains($0.key) } }
        o["journal"] = (o["journal"] as! [[String: Any]]).map { $0.filter { $0.key != "photos" } }
        let b = try Backup.read(JSONSerialization.data(withJSONObject: o)); XCTAssertTrue(b.isPartial); XCTAssertEqual(b.appointments.count, 1); XCTAssertEqual(b.photoCount, 0)
    }
    func testErrors() throws {
        XCTAssertThrowsError(try Backup.read(Data("oups".utf8))) { XCTAssertEqual($0 as? Backup.ReadError, .unreadable) }
        XCTAssertThrowsError(try Backup.read(Data(#"{"schema":99}"#.utf8))) { XCTAssertEqual($0 as? Backup.ReadError, .newerVersion) }
        let whole = try sample().json(); XCTAssertThrowsError(try Backup.read(whole.prefix(whole.count / 2)))
    }
    func testInvalidContentIsRefused() throws {
        func refuse(_ change: (inout Backup) -> Void, line: UInt = #line) { var b = sample(); change(&b); XCTAssertThrowsError(try Backup.read(b.json()), line: line) { if case .invalid = $0 as? Backup.ReadError {} else { XCTFail("\($0)", line: line) } } }
        refuse { $0.pregnancy = nil }; refuse { $0.journal[0].weightKg = 900 }; refuse { $0.journal[0].photos![0].data = Data() }; refuse { $0.nameRatings = [] }
        refuse { $0.appointments.append($0.appointments[0]) }; refuse { $0.scans![0].grams = -3 }; refuse { $0.kicks = [.init(start: self.when, end: self.when.addingTimeInterval(-9), times: [])] }
    }
    func testCSV() {
        var b = Backup(exportedAt: Date())
        b.journal = [.init(date: Day(2026, 3, 2).date(), weightKg: 61.5, systolic: 118, note: "a;b \"c\"\nd"), .init(date: Day(2026, 3, 1).date(), note: "=SOMME(A1)")]
        let csv = b.journalCSV()
        XCTAssertEqual(csv.unicodeScalars.filter { $0 == "\u{FEFF}" }.count, 1)
        XCTAssertTrue(csv.contains("2026-03-02;61,5;118;")); XCTAssertTrue(csv.contains("\"a;b \"\"c\"\"\nd\"")); XCTAssertTrue(csv.contains("'=SOMME"))
        XCTAssertLessThan(csv.range(of: "2026-03-01")!.lowerBound, csv.range(of: "2026-03-02")!.lowerBound)
    }
}

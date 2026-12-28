import XCTest
@testable import TiBaBaCore

final class ContentTests: XCTestCase {
    func testFortyTwoCompleteWeeks() {
        XCTAssertEqual(Library.weeks.map(\.week), Array(1...42))
        for w in Library.weeks { for t in [w.title, w.baby, w.organs, w.brain, w.senses, w.moves, w.body, w.symptoms, w.tip, w.food, w.mood, w.partner] { XCTAssertGreaterThan(t.count, 8, "semaine \(w.week)") } }
        XCTAssertEqual(Set(Library.weeks.map(\.baby)).count, 42)
    }
    func testReferencesResolve() {
        var ids: [String] = Library.foods.map(\.ref); ids += Library.articles.flatMap(\.refs); ids += Library.tips.map(\.ref); ids += Anatomy.stages.map(\.ref); ids += VaccineCalendar.vaccines.map(\.ref); ids += EchoPlate.all.map(\.ref)
        ids += WarningSign.all.map(\.reference); ids += WarningSign.mother.map(\.reference); ids += WarningSign.newborn.map(\.reference)
        for r in Set(ids) { XCTAssertNotNil(Reference.get(r), r) }
        for r in Reference.all { XCTAssertEqual(r.url.scheme, "https") }
        XCTAssertEqual(Set(Reference.all.map(\.id)).count, Reference.all.count)
    }
    func testFoodSearch() {
        XCTAssertEqual(Library.searchFoods("camembert").first?.level, .avoid)
        XCTAssertEqual(Library.searchFoods("Comté").first?.level, .ok)
        XCTAssertEqual(Library.searchFoods("sushis").first?.level, .avoid)
        XCTAssertEqual(Library.searchFoods("cafe").first?.name, "Café")
        XCTAssertEqual(Library.searchFoods("camenbert").first?.name, "Fromage à croûte fleurie")
        XCTAssertEqual(Library.searchFoods("oeuf").first?.group, "Œufs")
        XCTAssertTrue(Library.searchFoods("xyzxyz").isEmpty); XCTAssertEqual(Library.searchFoods("  ").count, Library.foods.count)
    }
    /// Points relevés lors de la relecture des sources officielles (1.0.1).
    func testOfficialFoodAdvice() {
        func level(_ q: String) -> Food.Level? { Library.searchFoods(q).first?.level }
        XCTAssertEqual(level("reblochon"), .avoid); XCTAssertEqual(level("morbier"), .avoid)
        XCTAssertEqual(level("jambon blanc"), .care); XCTAssertEqual(level("lotte"), .care)
        XCTAssertEqual(level("crevettes décortiquées"), .avoid); XCTAssertEqual(level("œufs au plat"), .avoid)
        XCTAssertEqual(Library.searchArticles("cytomégalovirus").first?.id, "cmv")
    }
    func testArticleSearch() { XCTAssertEqual(Library.searchArticles("toxoplasmose").first?.id, "toxo"); XCTAssertEqual(Library.searchArticles("sommeil").first?.section, "Sommeil"); XCTAssertTrue(Library.searchArticles("sommeil").prefix(8).contains { $0.id == "sommeil" }) }
    func testNames() {
        XCTAssertEqual(Set(Library.names.map(\.name)).count, Library.names.count); XCTAssertGreaterThan(Library.names.count, 230)
        XCTAssertEqual(Library.searchNames("zoe").first?.name, "Zoé")
    }
    func testDailyTipForEveryDay() {
        let p = Pregnancy(dating: .lastPeriod(Day(2026, 1, 1), cycle: 28))
        for i in 0..<300 { XCTAssertNotNil(Library.tip(for: p.status(on: p.origin + i))) }
        XCTAssertNotEqual(Library.tip(for: p.status(on: p.origin + 100)), Library.tip(for: p.status(on: p.origin + 101)))
    }
    func testChecklistsCoverEveryKind() { for k in ChecklistKind.allCases { XCTAssertTrue(Library.checklists.contains { $0.list == k.rawValue }) } }
    func testNoAlcoholOrRawMilkIsEverAllowed() { for f in Library.foods where f.name.contains("Alcool") || f.name.contains("Lait cru") { XCTAssertEqual(f.level, .avoid) } }
    func testComparisonsExist() { for w in 4...42 { XCTAssertNotNil(Growth.at(week: w).comparison) } }

    /// Un conseil propre à chacun des 294 jours, sans doublon ni reformulation.
    func testTwoHundredNinetyFourDistinctTips() {
        XCTAssertEqual(Library.tips.count, 294); XCTAssertEqual(Set(Library.tips.map(\.text)).count, 294)
        XCTAssertEqual(Set(Library.tips.map { $0.week * 10 + $0.day }).count, 294)
        XCTAssertEqual(Set(Library.tips.map(\.theme)), ["prevention", "bienetre", "preparation", "alimentation", "organisation", "couple", "administratif"])
        let p = Pregnancy(dating: .lastPeriod(Day(2026, 1, 1), cycle: 28)), shown = (7..<301).compactMap { Library.tip(for: p.status(on: p.origin + $0))?.text }
        XCTAssertGreaterThanOrEqual(Set(shown).count, 287)
        XCTAssertEqual(shown.first, Library.tip(for: p.status(on: p.origin + 7))?.text)
    }
    func testLibrary() {
        let a = Library.articles
        XCTAssertGreaterThanOrEqual(a.count, 200); XCTAssertEqual(Set(a.map(\.id)).count, a.count); XCTAssertEqual(Set(a.map(\.title)).count, a.count); XCTAssertEqual(Set(a.map(\.body)).count, a.count)
        for x in a {
            XCTAssertFalse(x.refs.isEmpty, x.id); XCTAssertGreaterThanOrEqual(x.paragraphs.count, 4, x.id); XCTAssertFalse(x.keywords.isEmpty, x.id); XCTAssertFalse(x.periodText.isEmpty, x.id)
            XCTAssertNotNil(x.checked.range(of: #"^20\d\d-\d\d-\d\d$"#, options: .regularExpression), x.id); XCTAssertEqual(x.validation, "Non relu par un professionnel de santé", x.id); XCTAssertGreaterThanOrEqual(x.minutes, 1)
        }
        XCTAssertEqual(Library.articleSections.count, 27)
        for w in 1...42 { XCTAssertGreaterThan(a.filter { $0.fits(week: w) }.count, 15, "SA \(w)") }
        for w in 0...52 { XCTAssertGreaterThan(a.filter { $0.fits(ageWeeks: w) }.count, 15, "semaine \(w)") }
        XCTAssertTrue(Library.searchArticles("péridurale").first?.section == "Péridurale"); XCTAssertEqual(Library.searchArticles("coliques").first?.id, "colique"); XCTAssertEqual(Library.searchArticles("cyclone").first?.id, "run2")
        let r = Library.related(to: Library.article("crevasse")!); XCTAssertFalse(r.isEmpty); XCTAssertFalse(r.contains { $0.id == "crevasse" })
    }
    /// Aucune promesse, aucun diagnostic : quelques formules interdites.
    func testNoPromise() {
        for t in Library.articles.map(\.body) + Library.tips.map(\.text) { for bad in ["ne vous inquiétez pas", "aucun risque pour bébé", "guérit", "garantit que tout"] where t.lowercased().contains(bad) && !t.contains("Aucun nombre précis") { XCTFail("\(bad) : \(t.prefix(60))") } }
    }
    func testStories() {
        let p = Pregnancy(dating: .lastPeriod(Day(2026, 1, 1), cycle: 28)); var themes = Set<StoryTheme>()
        for i in 0..<301 {
            let s = Stories.daily(for: p.status(on: p.origin + i)); XCTAssertGreaterThanOrEqual(s.count, 4, "jour \(i)"); XCTAssertEqual(Set(s.map(\.id)).count, s.count); themes.formUnion(s.map(\.theme))
            for x in s { XCTAssertFalse(x.pages.isEmpty); XCTAssertNotNil(Reference.get(x.ref), x.id); XCTAssertEqual(Stories.resolve(x.id), x) }
        }
        XCTAssertTrue(themes.isSuperset(of: [.baby, .mother, .wellbeing, .prevention, .food, .care, .prepare, .partner, .admin]))
        XCTAssertNotEqual(Stories.daily(for: p.status(on: p.origin + 100)).map(\.id), Stories.daily(for: p.status(on: p.origin + 101)).map(\.id))
        for d in 0...364 { XCTAssertGreaterThanOrEqual(Stories.daily(ageDays: d).count, 3, "J\(d)") }
        XCTAssertNil(Stories.resolve("bebe:99:1")); XCTAssertNil(Stories.resolve("art:inconnu")); XCTAssertNil(Stories.resolve(""))
    }
    func testAnatomyAndSizes() {
        for o in Organ.allCases { for w in 1...42 { XCTAssertNotNil(Anatomy.stage(o, week: w), "\(o) \(w)") }; XCTAssertGreaterThanOrEqual(Anatomy.stages(o).count, 5) }
        for k in SizeKind.allCases { for w in 5...42 { XCTAssertNotNil(SizeGuide.item(k, week: w), "\(k) \(w)") } }
        XCTAssertEqual(SizeGuide.pick([.animal], week: 26)?.name, "un tangue"); XCTAssertNotEqual(SizeGuide.pick(SizeKind.allCases, week: 20)?.kind, SizeGuide.pick(SizeKind.allCases, week: 21)?.kind)
        XCTAssertNotNil(SizeGuide.pick([], week: 20))
    }
    func testVaccineCalendar() {
        func months(_ id: String) -> [Int]? { VaccineCalendar.vaccine(id)?.months }
        XCTAssertEqual(months("hexa"), [2, 4, 11]); XCTAssertEqual(months("pneumo"), [2, 4, 11]); XCTAssertEqual(months("menb"), [3, 5, 12]); XCTAssertEqual(months("menacwy"), [6, 12]); XCTAssertEqual(months("ror"), [12, 16])
        XCTAssertEqual(VaccineCalendar.vaccine("rota")?.kind, .recommended); XCTAssertEqual(VaccineCalendar.vaccine("bcg")?.kind, .special); XCTAssertEqual(months("bcg"), [])
        XCTAssertEqual(VaccineCalendar.next(birth: Day(2026, 12, 1), on: Day(2026, 12, 28)), 2); XCTAssertEqual(VaccineCalendar.date(2, birth: Day(2026, 12, 31)), Day(2027, 2, 28))
        XCTAssertNil(VaccineCalendar.next(birth: Day(2010, 1, 1), on: Day(2026, 1, 1)))
        let t = VaccineCalendar.exportText(name: "Alix", birth: Day(2026, 9, 1), done: ["hexa-1": (Day(2026, 11, 2), "")]); XCTAssertTrue(t.contains("d’Alix")); XCTAssertTrue(t.contains("noté le")); XCTAssertTrue(t.contains("non noté"))
        XCTAssertEqual(VaccineCalendar.exams.count, 12); for e in VaccineCalendar.exams { XCTAssertLessThan(e.fromDay, e.toDay) }
    }
}

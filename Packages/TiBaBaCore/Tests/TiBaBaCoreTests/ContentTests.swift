import XCTest
@testable import TiBaBaCore

final class ContentTests: XCTestCase {
    func testFortyTwoCompleteWeeks() {
        XCTAssertEqual(Library.weeks.map(\.week), Array(1...42))
        for w in Library.weeks { for t in [w.title, w.baby, w.organs, w.brain, w.senses, w.moves, w.body, w.symptoms, w.tip, w.food, w.mood, w.partner] { XCTAssertGreaterThan(t.count, 8, "semaine \(w.week)") } }
        XCTAssertEqual(Set(Library.weeks.map(\.baby)).count, 42)
    }
    func testReferencesResolve() {
        for r in Library.foods.map(\.ref) + Library.articles.map(\.ref) + Library.tips.map(\.ref) + WarningSign.all.map(\.reference) { XCTAssertNotNil(Reference.get(r), r) }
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
    func testArticleSearch() { XCTAssertEqual(Library.searchArticles("toxoplasmose").first?.id, "toxo"); XCTAssertEqual(Library.searchArticles("sommeil").first?.id, "sommeil") }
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
}

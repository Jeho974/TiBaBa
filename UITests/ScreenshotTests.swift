import XCTest

/// Parcourt l’app avec des données fictives et photographie chaque écran.
@MainActor final class ScreenshotTests: XCTestCase {
    private var app = XCUIApplication()
    private let extra = ProcessInfo.processInfo.environment["SHOT_ARGS"]?.split(separator: " ").map(String.init) ?? []
    private func start(_ args: [String]) { app = XCUIApplication(); app.launchArguments = args + ["-uitest"] + extra; app.launch(); _ = app.wait(for: .runningForeground, timeout: 20); sleep(3) }
    private func shot(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    private func pages(_ n: String, _ open: String, _ scrolls: Int, week: Int = 21) { start(["-demo", "-demoWeek", "\(week)", "-open", open]); shot(n + "-1"); for i in 0..<scrolls { app.swipeUp(velocity: .slow); sleep(1); shot("\(n)-\(i + 2)") } }
    private func tap(_ q: String) { let e = app.descendants(matching: .any).matching(identifier: q).firstMatch; if e.waitForExistence(timeout: 5) { e.tap(); sleep(1) } else { let b = app.buttons[q].firstMatch; if b.exists { b.tap(); sleep(1) } } }

    func test01Onboarding() { start([]); shot("01-accueil"); tap("start"); shot("01-datation"); tap("next1"); sleep(1); shot("01-terme"); tap("next2"); shot("01-famille"); tap("next3"); shot("01-fin") }
    func test02Today() { pages("02-aujourdhui", "aujourdhui", 4) }
    func test03Baby() {
        start(["-demo", "-open", "bebe"]); sleep(3); shot("03-bebe-21"); tap("Cerveau"); sleep(1); shot("03-bebe-cerveau"); tap("babyMenu"); shot("03-bebe-menu"); tap("Afficher l’illustration"); shot("03-bebe-illustration"); tap("compareWeeks"); shot("03-bebe-comparer")
        for w in [8, 12, 34] { start(["-demo", "-demoWeek", "\(w)", "-open", "bebe"]); sleep(3); shot("03-bebe-\(w)") }
        tap("babyMenu"); tap("Afficher le placenta et le cordon"); sleep(1); shot("03-bebe-placenta")
    }
    func test04Week() { pages("04-semaine", "semaine/21", 4) }
    func test05Agenda() { pages("05-agenda", "agenda", 1); start(["-demo", "-open", "agenda"]); app.buttons["Semaine"].firstMatch.tap(); sleep(1); shot("05-agenda-semaine"); app.buttons["Parcours"].firstMatch.tap(); sleep(1); shot("05-parcours"); app.swipeUp(); sleep(1); shot("05-parcours-2"); start(["-demo", "-open", "agenda"]); tap("addAppointment"); shot("05-rdv") }
    func test06Journal() { pages("06-journal", "journal", 1); start(["-demo", "-open", "journal"]); app.buttons["Tendances"].firstMatch.tap(); sleep(1); shot("06-tendances"); app.buttons["Album"].firstMatch.tap(); sleep(1); shot("06-album"); app.swipeUp(); sleep(1); shot("06-album-2"); start(["-demo", "-open", "journal"]); tap("addEntry"); shot("06-page"); app.swipeUp(); sleep(1); shot("06-page-2") }
    func test07Tools() { pages("07-outils", "outils", 2); for (n, r) in [("mouvements", "mouvements"), ("contractions", "contractions"), ("valise", "valise"), ("prenoms", "prenoms"), ("alerte", "alerte"), ("rebours", "rebours"), ("consultation", "consultation"), ("echographies", "echographies")] { pages("07-" + n, r, 0) }; pages("07-conges", "conges", 2) }
    func test08Partner() { pages("08-parent", "parent", 2) }
    func test09Food() { pages("09-alimentation", "alimentation", 1); pages("09-bienetre", "bienetre", 1) }
    func test10Settings() { start(["-demo"]); tap("settings"); shot("10-reglages-1"); app.swipeUp(); sleep(1); shot("10-reglages-2"); app.swipeUp(); sleep(1); shot("10-reglages-3") }
}

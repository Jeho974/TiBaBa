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
        start(["-demo", "-open", "bebe"]); sleep(3); shot("03-bebe-21"); tap("compareWeeks"); shot("03-bebe-comparer")
        for w in [4, 6, 8, 12, 34, 40] { start(["-demo", "-demoWeek", "\(w)", "-open", "bebe"]); sleep(3); shot("03-bebe-\(w)") }
    }
    func test04BabyPanels() {
        start(["-demo", "-demoWeek", "24", "-open", "bebe/24/organes"]); sleep(3); shot("03-organes"); tap("organ-heart"); sleep(2); shot("03-organes-coeur"); app.swipeUp(); sleep(1); shot("03-organes-coeur-2")
        start(["-demo", "-demoWeek", "28", "-open", "bebe/28/mouvements"]); sleep(3); shot("03-mouvements-a"); sleep(2); shot("03-mouvements-b")
        start(["-demo", "-demoWeek", "28", "-open", "bebe/28/taille"]); sleep(3); shot("03-tailles")
        start(["-demo", "-demoWeek", "30", "-open", "bebe/30/apparence"]); sleep(3); shot("03-apparence"); tap("skin-brown"); sleep(1); shot("03-apparence-brun")
        start(["-demo", "-demoWeek", "22", "-open", "bebe/22/galerie"]); sleep(3); shot("03-galerie"); app.swipeUp(); sleep(1); shot("03-galerie-2")
        let e = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'echo-'")).firstMatch; if e.exists, e.isHittable { e.tap(); sleep(2); shot("03-galerie-detail") }
    }
    func test04Week() { pages("04-semaine", "semaine/21", 4) }
    func test05Agenda() { pages("05-agenda", "agenda", 1); start(["-demo", "-open", "agenda"]); app.buttons["Semaine"].firstMatch.tap(); sleep(1); shot("05-agenda-semaine"); app.buttons["Parcours"].firstMatch.tap(); sleep(1); shot("05-parcours"); app.swipeUp(); sleep(1); shot("05-parcours-2"); start(["-demo", "-open", "agenda"]); tap("addAppointment"); shot("05-rdv") }
    func test06Journal() { pages("06-journal", "journal", 1); start(["-demo", "-open", "journal"]); app.buttons["Tendances"].firstMatch.tap(); sleep(1); shot("06-tendances"); app.buttons["Album"].firstMatch.tap(); sleep(1); shot("06-album"); app.swipeUp(); sleep(1); shot("06-album-2"); start(["-demo", "-open", "journal"]); tap("addEntry"); shot("06-page"); app.swipeUp(); sleep(1); shot("06-page-2") }
    func test07Tools() { pages("07-outils", "outils", 2); for (n, r) in [("mouvements", "mouvements"), ("contractions", "contractions"), ("valise", "valise"), ("prenoms", "prenoms"), ("alerte", "alerte"), ("rebours", "rebours"), ("consultation", "consultation"), ("echographies", "echographies")] { pages("07-" + n, r, 0) }; pages("07-conges", "conges", 2) }
    func test08Partner() { pages("08-parent", "parent", 2) }
    func test09Food() { pages("09-alimentation", "alimentation", 1); }
    func test10Settings() { start(["-demo"]); tap("settings"); shot("10-reglages-1"); app.swipeUp(); sleep(1); shot("10-reglages-2"); app.swipeUp(); sleep(1); shot("10-reglages-3") }
    private func born(_ days: Int, _ open: String? = nil, _ more: [String] = []) { start(["-demo", "-demoBorn", "\(days)"] + more + (open.map { ["-open", $0] } ?? [])) }
    private func parent(_ n: String, _ open: String, _ scrolls: Int, days: Int = 18) { born(days, open); shot(n + "-1"); for i in 0..<scrolls { app.swipeUp(velocity: .slow); sleep(1); shot("\(n)-\(i + 2)") } }
    func test11Stories() {
        start(["-demo"]); tap("story-0"); shot("11-histoire"); tap("storyNext"); shot("11-histoire-2"); tap("closeStory")
        pages("11-histoires", "histoires", 1); pages("11-bibliotheque", "bibliotheque", 2); pages("11-article", "article/dodosur", 2)
    }
    func test12Birth() { start(["-demo", "-demoWeek", "39"]); shot("12-proche-1"); app.swipeUp(velocity: .slow); sleep(1); shot("12-proche-2"); pages("12-naissance", "naissance", 1, week: 39); app.swipeUp(); sleep(1); tap("declareBirth"); shot("12-naissance-confirmation") }
    func test13ParentHome() { parent("13-accueil", "aujourdhui", 3); parent("13-accueil-j4", "aujourdhui", 1, days: 4); parent("13-monbebe", "bebe", 2); parent("13-suivi", "suivi", 1); parent("13-outils", "outils", 1); parent("13-souvenirs", "souvenirs", 1) }
    func test14Care() {
        parent("14-repas", "repas", 3); tap("addBottle"); shot("14-biberon"); born(18, "repas"); tap("side-left"); sleep(3); shot("14-tetee-en-cours"); tap("nightMode"); sleep(1); shot("14-nuit")
        parent("14-changes", "changes", 2); parent("14-dodo", "dodo", 3)
    }
    func test15Growth() { parent("15-croissance", "croissance", 2, days: 40); parent("15-vaccins", "vaccins", 2, days: 62); born(62, "vaccins"); app.buttons["Examens"].firstMatch.tap(); sleep(1); shot("15-examens"); app.buttons["Particuliers"].firstMatch.tap(); sleep(1); shot("15-particuliers") }
    func test16Recovery() { parent("16-retablissement", "retablissement", 4); born(18, "retablissement"); tap("addRecovery"); shot("16-saisie"); app.swipeUp(); sleep(1); shot("16-saisie-2"); parent("16-alerte", "alerte", 1) }
    func test17Twins() { born(18, nil, ["-demoTwins"]); shot("17-jumeaux-1"); app.swipeUp(velocity: .slow); sleep(1); shot("17-jumeaux-2"); born(18); tap("settings"); shot("17-reglages-1"); app.swipeUp(); sleep(1); shot("17-reglages-2"); app.swipeUp(); sleep(1); shot("17-reglages-3") }
}

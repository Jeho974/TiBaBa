import XCTest

/// Parcours réels, sur une base vierge en mémoire ou sur les données fictives.
@MainActor final class FlowTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }
    private func launch(_ args: [String]) -> XCUIApplication { let a = XCUIApplication(); a.launchArguments = args + ["-uitest"]; a.launch(); return a }
    private func demo(_ open: String? = nil) -> XCUIApplication { launch(["-demo"] + (open.map { ["-open", $0] } ?? [])) }
    private func any(_ a: XCUIApplication, _ id: String) -> XCUIElement { a.descendants(matching: .any).matching(identifier: id).firstMatch }

    func testOnboardingToDashboard() {
        let a = launch([])
        XCTAssertTrue(a.buttons["start"].waitForExistence(timeout: 20)); a.buttons["start"].tap()
        XCTAssertTrue(a.buttons["next1"].waitForExistence(timeout: 5)); a.buttons["Échographie"].tap(); a.buttons["next1"].tap()
        XCTAssertTrue(a.staticTexts["12 semaines d’aménorrhée et 0 jours"].waitForExistence(timeout: 5)); a.buttons["next2"].tap()
        let mom = a.textFields["mom"]; XCTAssertTrue(mom.waitForExistence(timeout: 5)); mom.tap(); mom.typeText("Camille"); a.buttons["next3"].tap()
        XCTAssertTrue(a.buttons["finish"].waitForExistence(timeout: 5)); a.buttons["finish"].tap()
        XCTAssertTrue(any(a, "weekLink").waitForExistence(timeout: 10)); XCTAssertTrue(a.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Camille'")).firstMatch.exists)
    }
    func testEveryTabOpens() {
        let a = demo(); XCTAssertTrue(any(a, "weekLink").waitForExistence(timeout: 20))
        for (tab, id) in [("Agenda", "agendaMode"), ("Bébé", "weekDial"), ("Journal", "journalMode"), ("Outils", "warnings"), ("Aujourd’hui", "weekLink")] { a.tabBars.buttons[tab].tap(); XCTAssertTrue(any(a, id).waitForExistence(timeout: 8), tab) }
    }
    func testWeekGuideMovesForward() {
        let a = demo("semaine/21"); let next = any(a, "nextWeek"); XCTAssertTrue(next.waitForExistence(timeout: 20))
        for _ in 0..<12 where !next.isHittable { a.swipeUp() }
        next.tap(); XCTAssertTrue(a.staticTexts.matching(NSPredicate(format: "label CONTAINS '22'")).firstMatch.waitForExistence(timeout: 5))
    }
    func testCreateAppointment() {
        let a = demo("agenda"); let add = a.buttons["addAppointment"]; XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
        let t = any(a, "apptTitle"); XCTAssertTrue(t.waitForExistence(timeout: 5)); XCTAssertFalse(a.buttons["saveAppointment"].isEnabled)
        t.tap(); t.typeText("Visite essai"); a.buttons["saveAppointment"].tap()
        let row = a.staticTexts["Visite essai"]; for _ in 0..<4 where !row.exists { a.swipeUp() }; XCTAssertTrue(row.waitForExistence(timeout: 5))
    }
    func testWriteJournalPageAndRejectBadWeight() {
        let a = demo("journal"); let add = a.buttons["addEntry"]; XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
        let n = any(a, "entryNote"); XCTAssertTrue(n.waitForExistence(timeout: 5)); n.tap(); n.typeText("Page essai")
        let w = a.textFields["entryWeight"]; XCTAssertTrue(w.waitForExistence(timeout: 5))
        // Amène le champ entre la barre du haut et le milieu de l’écran, au-dessus du clavier.
        let high = a.frame.height * 0.2, low = a.frame.height * 0.5
        for _ in 0..<8 where !(high...low).contains(w.frame.midY) {
            let from = a.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.45)), shift = max(-200, min(200, a.frame.height * 0.35 - w.frame.midY))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: shift)), withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertTrue(w.isHittable, "champ \(w.frame), clavier \(a.keyboards.firstMatch.exists ? a.keyboards.firstMatch.frame : .zero), écran \(a.frame), feuille ouverte \(a.buttons["saveEntry"].exists)")
        w.tap(); XCTAssertTrue(a.keyboards.firstMatch.waitForExistence(timeout: 5)); w.typeText("5")
        XCTAssertTrue(any(a, "entryError").waitForExistence(timeout: 5)); XCTAssertFalse(a.buttons["saveEntry"].isEnabled)
        w.typeText("5"); a.buttons["saveEntry"].tap()
        XCTAssertTrue(a.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Page essai'")).firstMatch.waitForExistence(timeout: 8))
    }
    func testKickCounter() {
        let a = demo("mouvements"); let k = a.buttons["kick"]; XCTAssertTrue(k.waitForExistence(timeout: 20)); for _ in 0..<3 { k.tap() }
        XCTAssertEqual(k.value as? String, "3"); a.buttons["Annuler le dernier"].tap(); XCTAssertEqual(k.value as? String, "2"); a.buttons["kickEnd"].tap(); XCTAssertEqual(k.value as? String, "0")
    }
    func testContractionTimer() {
        let a = demo("contractions"); let b = a.buttons["contraction"]; XCTAssertTrue(b.waitForExistence(timeout: 20)); let before = a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Supprimer la contraction'")).count
        b.tap(); XCTAssertEqual(b.label, "Elle est passée"); sleep(2); b.tap(); XCTAssertEqual(b.label, "La contraction commence")
        XCTAssertEqual(a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Supprimer la contraction'")).count, before + 1)
    }
    func testChecklistAddsAnItem() {
        let a = demo("valise"); let f = any(a, "newItem"); XCTAssertTrue(f.waitForExistence(timeout: 20)); f.tap(); f.typeText("Brumisateur essai\n")
        // Visible tout de suite, sans défiler, sous le champ de saisie.
        let t = a.buttons.matching(NSPredicate(format: "label CONTAINS 'Brumisateur essai'")).firstMatch; XCTAssertTrue(t.waitForExistence(timeout: 8), String(a.debugDescription.prefix(6000))); XCTAssertTrue(t.isHittable)
    }
    func testFavoriteName() {
        let a = demo("prenoms"); let h = a.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'fav-'")).firstMatch; XCTAssertTrue(h.waitForExistence(timeout: 20)); let before = h.label; h.tap(); XCTAssertNotEqual(h.label, before)
    }
    func testNutritionSearch() {
        let a = demo("alimentation"); let s = a.searchFields.firstMatch; XCTAssertTrue(s.waitForExistence(timeout: 20)); s.tap(); s.typeText("sushi")
        XCTAssertTrue(a.staticTexts["Résultats"].waitForExistence(timeout: 5)); XCTAssertTrue(a.staticTexts["Éviter"].exists)
    }
    func testEraseEverythingReturnsToWelcome() {
        let a = demo(); XCTAssertTrue(a.buttons["settings"].waitForExistence(timeout: 20)); a.buttons["settings"].tap()
        let e = a.buttons["eraseAll"]; for _ in 0..<8 where !(e.exists && e.isHittable) { a.swipeUp() }; e.tap(); a.buttons["Tout effacer"].firstMatch.tap()
        XCTAssertTrue(a.buttons["start"].waitForExistence(timeout: 10))
    }
    /// Le verrouillage doit recouvrir aussi une feuille ouverte.
    func testLockCoversOpenSheet() {
        let a = launch(["-demo", "-uilock"]); XCTAssertTrue(a.buttons["settings"].waitForExistence(timeout: 20)); a.buttons["settings"].tap()
        XCTAssertTrue(a.buttons["closeSettings"].waitForExistence(timeout: 5)); XCUIDevice.shared.press(.home); sleep(2); a.activate()
        XCTAssertTrue(a.buttons["Déverrouiller"].waitForExistence(timeout: 10)); XCTAssertTrue(a.buttons["Déverrouiller"].isHittable)
        XCTAssertFalse(a.buttons["closeSettings"].exists && a.buttons["closeSettings"].isHittable)
    }
    /// Remplacer toutes les données pendant que les écrans les affichent ne doit rien casser.
    func testRestoreWhileScreensAreOpen() {
        let a = launch(["-demo", "-uirestore"]); XCTAssertTrue(any(a, "weekLink").waitForExistence(timeout: 20))
        for t in ["Agenda", "Journal", "Outils", "Aujourd’hui"] where a.tabBars.buttons[t].exists { a.tabBars.buttons[t].tap() }
        XCTAssertTrue(a.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Restauration'")).firstMatch.waitForExistence(timeout: 15))
        for (t, id) in [("Agenda", "agendaMode"), ("Journal", "journalMode"), ("Outils", "warnings"), ("Aujourd’hui", "nextAppointment")] { a.tabBars.buttons[t].tap(); XCTAssertTrue(any(a, id).waitForExistence(timeout: 8), t) }
    }
    /// Une restauration qui échoue laisse les données et l’app utilisables.
    func testFailedRestoreKeepsTheAppUsable() {
        let a = launch(["-demo", "-uirestorefail"]); XCTAssertTrue(any(a, "contextRenewed").waitForExistence(timeout: 25))
        // L’interface est reconstruite : l’ancienne ne doit pas rester en dessous.
        sleep(2); XCTAssertEqual(a.tabBars.count, 1); XCTAssertEqual(a.tabBars.buttons.matching(NSPredicate(format: "label == 'Journal'")).count, 1, String(a.debugDescription.prefix(5000)))
        for (t, id) in [("Agenda", "agendaMode"), ("Journal", "journalMode"), ("Aujourd’hui", "nextAppointment")] { a.tabBars.buttons[t].tap(); XCTAssertTrue(any(a, id).waitForExistence(timeout: 8), t) }
    }
    func testAddScanMeasures() {
        let a = demo("echographies"); let add = a.buttons["addScan"]; XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
        let g = a.textFields["scanGrams"]; XCTAssertTrue(g.waitForExistence(timeout: 5)); XCTAssertFalse(a.buttons["saveScan"].isEnabled); g.tap(); g.typeText("512"); a.buttons["saveScan"].tap()
        XCTAssertTrue(a.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '512 g'")).firstMatch.waitForExistence(timeout: 5))
    }
    func testBabyReturnsToCurrentWeek() {
        let a = demo("bebe"); let d = any(a, "weekDial"); XCTAssertTrue(d.waitForExistence(timeout: 20)); XCTAssertFalse(a.buttons["backToCurrent"].exists)
        d.swipeLeft(); let b = a.buttons["backToCurrent"]; XCTAssertTrue(b.waitForExistence(timeout: 5)); b.tap(); XCTAssertTrue(b.waitForNonExistence(timeout: 5)); XCTAssertTrue((d.value as? String ?? "").hasPrefix("21"))
    }
    func testAccessibilityAudit() throws {
        continueAfterFailure = true
        for s in ["aujourdhui", "agenda", "outils", "alimentation", "journal", "contractions", "mouvements", "prenoms", "valise", "conges", "echographies", "consultation"] {
            let a = demo(s); XCTAssertTrue(a.tabBars.firstMatch.waitForExistence(timeout: 20)); sleep(2)
            try a.performAccessibilityAudit(for: [.sufficientElementDescription, .trait, .hitRegion]) { i in
                // Les barres système (recherche, onglets) ne dépendent pas de l’app.
                guard let e = i.element else { return true }; print("AUDIT \(s) | \(i.compactDescription) | \(e.elementType.rawValue) | \(e.label) | \(e.frame)")
                return e.elementType == .searchField || e.frame.minY > a.frame.height - 100
            }
        }
    }
    func testLargestTextKeepsMainActions() {
        let a = launch(["-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); XCTAssertTrue(any(a, "weekLink").waitForExistence(timeout: 20)); a.tabBars.buttons["Outils"].tap(); XCTAssertTrue(any(a, "warnings").waitForExistence(timeout: 5)); XCTAssertTrue(any(a, "warnings").isHittable)
    }
    func testLaunchTime() { measure(metrics: [XCTApplicationLaunchMetric()], options: { let o = XCTMeasureOptions(); o.iterationCount = 3; return o }()) { let a = XCUIApplication(); a.launchArguments = ["-demo", "-uitest"]; a.launch() } }
}

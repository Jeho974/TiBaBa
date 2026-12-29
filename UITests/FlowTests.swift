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
    /// Le modèle doit arriver à chaque ouverture, volet ouvert ou non.
    /// Repère un modèle qui n’arriverait jamais. La durée est seulement notée : sur un simulateur neuf, la première ouverture de l’app prend jusqu’à 30 s, même sans 3D.
    func testBabyModelAlwaysArrives() {
        _ = any(demo("aujourdhui"), "weekLink").waitForExistence(timeout: 60)
        for open in ["bebe/28/mouvements", "bebe/28/taille", "bebe/28/organes", "bebe/34", "bebe/28/mouvements", "bebe/28/taille"] {
            let a = demo(open), stage = any(a, "babyStage"); XCTAssertTrue(stage.waitForExistence(timeout: 20), open); let t = Date()
            expectation(for: NSPredicate(format: "value == 'Modèle en 3D'"), evaluatedWith: stage); waitForExpectations(timeout: 60) { if $0 != nil { XCTFail("\(open) : \(String(describing: stage.value))") } }
            print("PERF bébé visible, \(open) : \(Date().timeIntervalSince(t)) s")
        }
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
        let e = a.buttons["eraseAll"]; reach(a, e, 8)
        // Trop près du bord, le geste irait à la barre d’accueil du téléphone.
        if e.frame.maxY > a.frame.height - 60 { a.swipeUp() }
        e.tap(); let ok = a.buttons["Tout effacer"].firstMatch; XCTAssertTrue(ok.waitForExistence(timeout: 5), seen(a)); ok.tap()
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
        let pregnancy = ["aujourdhui", "agenda", "outils", "alimentation", "journal", "contractions", "mouvements", "prenoms", "valise", "conges", "echographies", "consultation", "bibliotheque", "histoires", "naissance"]
        try audit(pregnancy) { self.demo($0) }
    }
    func testAccessibilityAuditAfterBirth() throws { continueAfterFailure = true; try audit(["aujourdhui", "bebe", "suivi", "outils", "repas", "changes", "dodo", "croissance", "vaccins", "retablissement", "souvenirs"]) { self.born($0) } }
    private func audit(_ screens: [String], open: (String) -> XCUIApplication) throws {
        for s in screens {
            let a = open(s); XCTAssertTrue(a.tabBars.firstMatch.waitForExistence(timeout: 20)); sleep(2)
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
    // MARK: - Version 2
    private func born(_ open: String? = nil, _ more: [String] = []) -> XCUIApplication { launch(["-demo", "-demoBorn", "18"] + more + (open.map { ["-open", $0] } ?? [])) }
    private func reach(_ a: XCUIApplication, _ e: XCUIElement, _ n: Int = 12) { for _ in 0..<n where !(e.exists && e.isHittable) { a.swipeUp() } }
    private func has(_ a: XCUIApplication, _ text: String) -> XCUIElement { a.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch }

    /// Ce que l’écran contient, pour expliquer un échec dans le journal.
    private func seen(_ a: XCUIApplication) -> String {
        guard let root = try? a.snapshot() else { return "\(a.state.rawValue) : l’app ne répond pas" }
        var lines: [String] = []
        func walk(_ e: XCUIElementSnapshot) { if !e.identifier.isEmpty || !e.label.isEmpty { lines.append("\(e.identifier) | \(e.label.prefix(60))") }; e.children.forEach(walk) }
        walk(root); return "état \(a.state.rawValue)\n" + lines.prefix(60).joined(separator: "\n")
    }

    func testDeclareBirthThenUndo() {
        let a = launch(["-demo", "-demoWeek", "40", "-open", "naissance"]); let n = a.textFields["babyName"]; XCTAssertTrue(n.waitForExistence(timeout: 20)); reach(a, n, 3)
        n.tap(); n.typeText("Zoe\n"); let go = a.buttons["declareBirth"]; reach(a, go); XCTAssertTrue(go.exists, seen(a)); go.tap(); let ok = a.buttons["Oui, bébé est né"].firstMatch; XCTAssertTrue(ok.waitForExistence(timeout: 5)); ok.tap()
        XCTAssertTrue(any(a, "childHero").waitForExistence(timeout: 10)); XCTAssertTrue(a.tabBars.buttons["Suivi"].exists); XCTAssertFalse(a.tabBars.buttons["Agenda"].exists)
        a.tabBars.buttons["Journal"].tap(); XCTAssertTrue(any(a, "journalMode").waitForExistence(timeout: 8)); a.tabBars.buttons["Aujourd’hui"].tap()
        a.buttons["settings"].tap(); let u = a.buttons["undoBirth"]; XCTAssertTrue(a.buttons["closeSettings"].waitForExistence(timeout: 5)); reach(a, u); u.tap(); a.buttons["Annuler la déclaration"].firstMatch.tap()
        XCTAssertTrue(any(a, "weekLink").waitForExistence(timeout: 12)); XCTAssertTrue(a.tabBars.buttons["Agenda"].exists)
    }
    func testStartWithABabyAlreadyBorn() {
        let a = launch([]); XCTAssertTrue(a.buttons["alreadyBorn"].waitForExistence(timeout: 20)); a.buttons["alreadyBorn"].tap(); XCTAssertTrue(a.buttons["saveChild"].waitForExistence(timeout: 5)); a.buttons["saveChild"].tap()
        XCTAssertTrue(any(a, "childHero").waitForExistence(timeout: 10)); XCTAssertTrue(a.tabBars.buttons["Suivi"].exists)
    }
    func testParentTabsOpen() {
        let a = born(); XCTAssertTrue(any(a, "childHero").waitForExistence(timeout: 20))
        for (tab, id) in [("Mon bébé", "childName"), ("Suivi", "now-Repas"), ("Journal", "journalMode"), ("Outils", "warnings"), ("Aujourd’hui", "childHero")] { a.tabBars.buttons[tab].tap(); XCTAssertTrue(any(a, id).waitForExistence(timeout: 8), tab) }
    }
    func testBreastTimerSurvivesClosing() {
        let a = born("repas"); let l = a.buttons["side-left"]; XCTAssertTrue(l.waitForExistence(timeout: 20)); l.tap(); sleep(2); a.buttons["side-right"].tap(); XCTAssertEqual(a.buttons["side-right"].value as? String, "En cours")
        sleep(1); a.terminate(); a.launchArguments.append("-keepTimers"); a.launch()
        XCTAssertTrue(a.buttons["side-right"].waitForExistence(timeout: 20)); XCTAssertEqual(a.buttons["side-right"].value as? String, "En cours")
        a.buttons["feedEnd"].tap(); XCTAssertTrue(a.buttons["feedEnd"].waitForNonExistence(timeout: 5)); XCTAssertTrue(any(a, "lastFeed").label.contains("instant"))
    }
    func testBottleRejectsImpossibleVolume() {
        let a = born("repas"); let b = a.buttons["addBottle"]; XCTAssertTrue(b.waitForExistence(timeout: 20)); reach(a, b, 3); b.tap()
        let f = a.textFields["bottleMl"]; XCTAssertTrue(f.waitForExistence(timeout: 5)); f.tap(); f.typeText("900"); XCTAssertTrue(any(a, "careError").waitForExistence(timeout: 5)); XCTAssertFalse(a.buttons["saveCare"].isEnabled)
        f.typeText(XCUIKeyboardKey.delete.rawValue); a.buttons["saveCare"].tap(); XCTAssertTrue(has(a, "90 ml").waitForExistence(timeout: 5))
    }
    func testDiaperInOneTapThenDelete() {
        let a = born("changes"); let w = a.buttons["diaper-dirty"]; XCTAssertTrue(w.waitForExistence(timeout: 20)); w.tap(); XCTAssertTrue(any(a, "lastDiaper").waitForExistence(timeout: 5)); XCTAssertTrue(any(a, "lastDiaper").label.contains("instant"))
        let r = a.buttons.matching(identifier: "careRow").firstMatch; reach(a, r); r.tap(); let d = a.buttons["deleteCare"]; XCTAssertTrue(d.waitForExistence(timeout: 5)); reach(a, d, 3); d.tap(); a.buttons["Supprimer"].firstMatch.tap(); XCTAssertTrue(d.waitForNonExistence(timeout: 5))
    }
    func testSleepStartsAndStops() {
        let a = born("dodo"); let s = a.buttons["sleepStart"]; XCTAssertTrue(s.waitForExistence(timeout: 20)); s.tap(); XCTAssertTrue(a.buttons["sleepStop"].waitForExistence(timeout: 5)); sleep(2); a.buttons["sleepStop"].tap(); XCTAssertTrue(s.waitForExistence(timeout: 5))
    }
    func testGrowthMeasure() {
        let a = born("croissance"); let b = a.buttons["addGrowth"]; XCTAssertTrue(b.waitForExistence(timeout: 20)); reach(a, b, 3); b.tap()
        let w = a.textFields["babyWeight"]; XCTAssertTrue(w.waitForExistence(timeout: 5)); w.tap(); w.typeText("45"); XCTAssertTrue(any(a, "careError").waitForExistence(timeout: 5)); XCTAssertFalse(a.buttons["saveCare"].isEnabled)
        w.typeText(XCUIKeyboardKey.delete.rawValue + ",2"); a.buttons["saveCare"].tap(); XCTAssertTrue(has(a, "4,2 kg").waitForExistence(timeout: 5))
    }
    func testVaccineDose() {
        let a = born("vaccins"); let d = a.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'dose-'")).firstMatch; XCTAssertTrue(d.waitForExistence(timeout: 20)); reach(a, d); let id = d.identifier; d.tap()
        XCTAssertTrue(a.buttons["saveCare"].waitForExistence(timeout: 5)); a.buttons["saveCare"].tap(); XCTAssertTrue(has(a, "fait le").waitForExistence(timeout: 5)); XCTAssertTrue(a.buttons[id].label.contains("noté"))
    }
    func testRecoveryNoteShowsTheAlert() {
        let a = born("retablissement"); let b = a.buttons["addRecovery"]; XCTAssertTrue(b.waitForExistence(timeout: 20)); b.tap(); let m = a.buttons["recoveryMood3"]; XCTAssertTrue(m.waitForExistence(timeout: 5)); m.tap()
        let p = any(a, "bleeding"); reach(a, p, 4); p.tap(); let h = a.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'abondante'")).firstMatch; XCTAssertTrue(h.waitForExistence(timeout: 5)); h.tap()
        XCTAssertTrue(has(a, "appelez le 15").waitForExistence(timeout: 5)); a.buttons["saveCare"].tap(); XCTAssertTrue(b.waitForExistence(timeout: 5))
    }
    func testStoryAndLibrary() {
        let a = demo(); let s = any(a, "story-0"); XCTAssertTrue(s.waitForExistence(timeout: 20)); reach(a, s, 3); s.tap(); XCTAssertTrue(a.buttons["closeStory"].waitForExistence(timeout: 5)); a.buttons["closeStory"].tap(); XCTAssertTrue(a.buttons["closeStory"].waitForNonExistence(timeout: 5))
        let b = demo("bibliotheque"); let f = b.searchFields.firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 20)); f.tap(); f.typeText("allaitement"); let r = b.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'article-'")).firstMatch
        XCTAssertTrue(r.waitForExistence(timeout: 8)); r.tap(); let v = any(b, "articleValidation"); XCTAssertTrue(b.navigationBars.buttons.firstMatch.waitForExistence(timeout: 5)); reach(b, v); XCTAssertTrue(v.exists)
    }
    func testOrgansAndGallery() {
        let a = demo("bebe/24/organes"); let o = a.buttons["organ-coeur"]; XCTAssertTrue(o.waitForExistence(timeout: 25), seen(a)); let stage = any(a, "organStage"); XCTAssertTrue(stage.waitForExistence(timeout: 5), seen(a)); let brain = stage.label; o.tap(); expectation(for: NSPredicate(format: "label != %@", brain), evaluatedWith: stage); waitForExpectations(timeout: 5); XCTAssertTrue(has(a, "Cœur").waitForExistence(timeout: 5), seen(a))
        let b = demo("bebe/22/galerie"); let e = b.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'echo-'")).firstMatch; XCTAssertTrue(e.waitForExistence(timeout: 20)); XCTAssertTrue(has(b, "synthèse").exists)
    }
    /// Un seul toucher suffit à changer la teinte, même en grand texte et juste après l’arrivée du modèle.
    func testSkinChoiceInLargeText() {
        let a = launch(["-demo", "-demoWeek", "30", "-open", "bebe/30/apparence", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        for id in ["skin-brun", "skin-sable", "skin-ebene", "skin-rose"] {
            let b = a.buttons[id]; XCTAssertTrue(b.waitForExistence(timeout: 30), seen(a)); let t = Date.now; b.tap()
            expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: b); waitForExpectations(timeout: 15) { if $0 != nil { print(self.seen(a)) } }; print("PERF teinte \(id) : \(Date.now.timeIntervalSince(t)) s")
        }
    }
    func testTwinsKeepSeparateCare() {
        let a = born("changes", ["-demoTwins"]); XCTAssertTrue(a.buttons["child-1"].waitForExistence(timeout: 20)); a.buttons["child-1"].tap(); XCTAssertTrue(has(a, "Rien de noté").waitForExistence(timeout: 8) || !any(a, "lastDiaper").exists); XCTAssertFalse(any(a, "lastDiaper").exists)
    }
    func testLargestTextAfterBirth() {
        let a = launch(["-demo", "-demoBorn", "18", "-open", "repas", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); let l = a.buttons["side-left"]; XCTAssertTrue(l.waitForExistence(timeout: 20)); XCTAssertTrue(l.isHittable); XCTAssertTrue(a.buttons["side-right"].isHittable)
    }
    func testLaunchTime() { measure(metrics: [XCTApplicationLaunchMetric()], options: { let o = XCTMeasureOptions(); o.iterationCount = 3; return o }()) { let a = XCUIApplication(); a.launchArguments = ["-demo", "-uitest"]; a.launch() } }
}

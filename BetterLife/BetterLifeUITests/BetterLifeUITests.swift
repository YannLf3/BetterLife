import XCTest

/// Parcours principaux en mode démo : base en mémoire, aucun accès à Santé.
final class BetterLifeUITests: XCTestCase {
    @MainActor private lazy var app: XCUIApplication = {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uiTest"]
        return app
    }()

    @MainActor private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor private func tab(_ name: String) { app.tabBars.buttons[name].tap() }

    @MainActor func testTodayAndDetail() {
        app.launch()
        XCTAssertTrue(app.staticTexts["DÉMO : données fictives"].waitForExistence(timeout: 20))
        capture("01-aujourdhui")
        app.buttons["scoreDetail"].tap()
        XCTAssertTrue(app.navigationBars["Détail du score"].waitForExistence(timeout: 5))
        capture("02-detail")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.swipeUp()
        let water = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'L sur 2 L'")).firstMatch
        XCTAssertTrue(water.waitForExistence(timeout: 5))
        let before = water.label
        app.buttons["addWater"].tap()
        XCTAssertNotEqual(before, water.label)
        capture("03-aujourdhui-bas")
    }

    @MainActor func testAnalytics() {
        app.launch()
        tab("Analyses")
        XCTAssertTrue(app.buttons["Mois"].waitForExistence(timeout: 20))
        capture("04-analyses-semaine")
        app.buttons["Mois"].tap()
        capture("05-analyses-mois")
        app.buttons["1 an"].tap()
        capture("05b-analyses-an")
        app.buttons["Corrélations"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'r = '")).firstMatch.waitForExistence(timeout: 5))
        capture("06-correlations")
    }

    @MainActor func testWorkoutEditor() {
        app.launch()
        tab("Séances")
        XCTAssertTrue(app.staticTexts["Reprise en douceur"].waitForExistence(timeout: 20))
        capture("07-seances")
        app.buttons["Nouvelle séance"].tap()
        let name = app.textFields["Nom de la séance"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Test jambes")
        XCTAssertFalse(app.buttons["Enregistrer"].isEnabled)
        app.buttons["Ajouter un exercice"].tap()
        let squats = app.staticTexts["Squats"]
        XCTAssertTrue(squats.waitForExistence(timeout: 5))
        capture("08-exercices")
        squats.tap()
        XCTAssertTrue(app.buttons["Enregistrer"].waitForExistence(timeout: 5))
        capture("09-editeur")
        app.buttons["Enregistrer"].tap()
        XCTAssertTrue(app.staticTexts["Test jambes"].waitForExistence(timeout: 5))
    }

    @MainActor func testHabitsAndJournal() {
        app.launch()
        tab("Habitudes")
        XCTAssertTrue(app.buttons["Nouvelle habitude"].waitForExistence(timeout: 20))
        app.buttons["Nouvelle habitude"].tap()
        let name = app.textFields["Nom"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Marche")
        capture("10-habitude")
        app.buttons["Enregistrer"].tap()
        let toggle = app.switches["Marche"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        app.buttons["Écrire une note"].tap()
        XCTAssertTrue(app.textViews.firstMatch.waitForExistence(timeout: 5))
        app.textViews.firstMatch.typeText("Bonne reprise")
        app.buttons["Enregistrer"].tap()
        XCTAssertTrue(app.staticTexts["Bonne reprise"].waitForExistence(timeout: 5))
        capture("11-habitudes")
        app.swipeDown()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Suivi : Marche'")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Marche"].waitForExistence(timeout: 5))
        capture("11b-calendrier")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Badges et niveau"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Première séance'")).firstMatch.waitForExistence(timeout: 5))
        capture("12-badges")
    }

    @MainActor func testSleepMoodAndReport() {
        app.launch()
        XCTAssertTrue(app.staticTexts["Conseil du jour"].waitForExistence(timeout: 20))
        app.swipeUp()
        let sleep = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sommeil'")).firstMatch
        XCTAssertTrue(sleep.waitForExistence(timeout: 5))
        sleep.tap()
        XCTAssertTrue(app.staticTexts["Cette nuit"].waitForExistence(timeout: 5))
        capture("20-sommeil")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let log = app.buttons["Noter mon humeur"]
        for _ in 0..<4 where !log.isHittable { app.swipeUp() }
        log.tap()
        XCTAssertTrue(app.buttons["Travail"].waitForExistence(timeout: 5))
        app.sliders.firstMatch.adjust(toNormalizedSliderPosition: 0.9)
        app.buttons["Heureux"].tap()
        capture("21-humeur")
        app.buttons["Enregistrer"].tap()
        XCTAssertTrue(app.buttons["Respirer"].waitForExistence(timeout: 5))
        app.buttons["Respirer"].tap()
        XCTAssertTrue(app.buttons["Terminer"].waitForExistence(timeout: 5))
        sleepBriefly(3)
        capture("22-respiration")
        app.buttons["Terminer"].tap()
        for _ in 0..<4 { app.swipeDown() }
        let mind = app.buttons.matching(NSPredicate(format: "label BEGINSWITH \"État d'esprit\"")).firstMatch
        for _ in 0..<4 where !mind.isHittable { app.swipeUp() }
        mind.tap()
        XCTAssertTrue(app.navigationBars["État d'esprit"].waitForExistence(timeout: 5))
        capture("23-mental")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let report = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Bilan de la semaine'")).firstMatch
        for _ in 0..<4 where !report.isHittable { app.swipeUp() }
        report.tap()
        XCTAssertTrue(app.navigationBars["Bilans"].waitForExistence(timeout: 5))
        capture("24-bilan")
    }

    @MainActor private func sleepBriefly(_ seconds: TimeInterval) { _ = XCTWaiter.wait(for: [expectation(description: "pause")], timeout: seconds) }

    @MainActor func testPlayerAndProgram() {
        app.launch()
        tab("Séances")
        let program = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Programme de 8 semaines'")).firstMatch
        XCTAssertTrue(program.waitForExistence(timeout: 20))
        program.tap()
        app.buttons["Démarrer le programme"].tap()
        XCTAssertTrue(app.buttons["Arrêter le programme"].waitForExistence(timeout: 5))
        capture("30-programme")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.staticTexts["Reprise en douceur"].tap()
        XCTAssertTrue(app.buttons["Commencer"].waitForExistence(timeout: 5))
        capture("31-seance")
        app.buttons["Commencer"].tap()
        XCTAssertTrue(app.staticTexts["Échauffement"].waitForExistence(timeout: 10))
        capture("32-echauffement")
        app.buttons["Passer l'échauffement"].tap()
        XCTAssertTrue(app.buttons["Fait"].waitForExistence(timeout: 5))
        capture("33-exercice")
        app.buttons["Fait"].tap()
        XCTAssertTrue(app.staticTexts["Repos"].waitForExistence(timeout: 5))
        app.buttons.matching(identifier: "Terminer").firstMatch.tap()
        let confirm = app.buttons.matching(identifier: "Terminer")
        XCTAssertTrue(app.staticTexts["Terminer la séance maintenant ?"].waitForExistence(timeout: 5))
        confirm.element(boundBy: confirm.count - 1).tap()
        XCTAssertTrue(app.navigationBars["Bravo !"].waitForExistence(timeout: 10))
        capture("34-resume")
        app.buttons["Enregistrer"].tap()
        XCTAssertTrue(app.navigationBars["Reprise en douceur"].waitForExistence(timeout: 10))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.swipeUp()
        capture("35-historique")
    }

    @MainActor func testSettingsAndExport() {
        app.launch()
        tab("Réglages")
        XCTAssertTrue(app.staticTexts["Poids du score"].waitForExistence(timeout: 20))
        capture("13-reglages")
        let export = app.buttons["Exporter mes données"]
        for _ in 0..<5 where !export.isHittable { app.swipeUp() }
        capture("14-reglages-bas")
        export.tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 10) || app.navigationBars["UIActivityContentView"].exists)
        capture("15-export")
    }

    @MainActor func testOnboarding() {
        app.launchArguments = ["-uiTest", "-onboarding"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Bienvenue dans BetterLife"].waitForExistence(timeout: 20))
        capture("16-onboarding")
    }

    /// Vraie demande d'accès à Santé : un type interdit ferait planter l'app ici.
    @MainActor func testHealthAuthorization() {
        app.launchArguments = ["-uiTest", "-onboarding"]
        app.launch()
        let start = app.buttons["Autoriser Santé et commencer"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()
        let selectAll = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Sélectionner les'")).firstMatch
        // Déjà autorisé lors d'un passage précédent : la feuille ne revient pas.
        if selectAll.waitForExistence(timeout: 25) {
            selectAll.tap()
            let allow = app.buttons["Continuer"] // tout en bas de la liste
            for _ in 0..<6 where !allow.isHittable { app.swipeUp() }
            let everything = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Toutes les données enregistrées'")).firstMatch
            // Un tap pendant le rebond du défilement est ignoré : on réessaie.
            for _ in 0..<4 where !everything.exists {
                allow.tap()
                _ = everything.waitForExistence(timeout: 4)
            }
            everything.tap()
            app.buttons["Autoriser"].tap()
        }
        let notifications = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Autoriser"]
        if notifications.waitForExistence(timeout: 10) { notifications.tap() }

        // Lecture puis écriture réelles dans Santé.
        let water = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'L sur 2 L'")).firstMatch
        XCTAssertTrue(water.waitForExistence(timeout: 20))
        let add = app.buttons["addWater"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        for _ in 0..<3 where !add.isHittable { app.swipeUp() }
        let before = water.label
        add.tap()
        let changed = expectation(for: NSPredicate(format: "label != %@", before), evaluatedWith: water)
        wait(for: [changed], timeout: 15)
        capture("17-sante")
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }

    @MainActor func testCheckInAndTuning() {
        app.launch()
        let four = app.buttons["checkIn-4"]
        XCTAssertTrue(app.staticTexts["DÉMO : données fictives"].waitForExistence(timeout: 20))
        for _ in 0..<5 where !four.isHittable { app.swipeUp() }
        four.tap()
        XCTAssertTrue(app.staticTexts["En forme. C'est noté."].waitForExistence(timeout: 5))
        capture("40-ressenti")
        let detail = app.buttons["scoreDetail"]
        for _ in 0..<5 where !detail.isHittable { app.swipeDown() }
        detail.tap()
        let tuning = app.buttons["Score personnalisé"]
        for _ in 0..<5 where !tuning.isHittable { app.swipeUp() }
        tuning.tap()
        XCTAssertTrue(app.buttons["Utiliser ces poids"].waitForExistence(timeout: 20))
        capture("41-score-perso")
    }

    @MainActor func testInsights() {
        app.launch()
        tab("Analyses")
        let insights = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Ce que tes données racontent'")).firstMatch
        XCTAssertTrue(insights.waitForExistence(timeout: 20))
        insights.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Les jours où'")).firstMatch.waitForExistence(timeout: 5))
        capture("42-conclusions")
    }

    @MainActor func testProgramReview() {
        app.launchArguments.append("-programDone")
        app.launch()
        tab("Séances")
        let program = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Programme reprise'")).firstMatch
        XCTAssertTrue(program.waitForExistence(timeout: 20))
        program.tap()
        XCTAssertTrue(app.staticTexts["Séances faites"].waitForExistence(timeout: 5))
        capture("43-avant-apres")
        let cardio = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Cardio'")).firstMatch
        for _ in 0..<5 where !cardio.isHittable { app.swipeUp() }
        cardio.tap()
        let start = app.buttons["Démarrer le programme"]
        for _ in 0..<5 where !start.isHittable { app.swipeUp() }
        capture("44-objectif")
        start.tap()
        let past = app.staticTexts["Cycles précédents"]
        for _ in 0..<5 where !past.exists { app.swipeDown() }
        for _ in 0..<5 where !past.exists { app.swipeUp() }
        XCTAssertTrue(past.exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let added = app.staticTexts["Cardio long"]
        for _ in 0..<4 where !added.exists { app.swipeUp() }
        XCTAssertTrue(added.exists)
    }

    /// App fermée en pleine séance : elle reprend où elle en était, en pause.
    @MainActor func testWorkoutSurvivesTermination() {
        app.launch()
        tab("Séances")
        XCTAssertTrue(app.staticTexts["Reprise en douceur"].waitForExistence(timeout: 20))
        app.staticTexts["Reprise en douceur"].tap()
        app.buttons["Commencer"].tap()
        XCTAssertTrue(app.buttons["Passer l'échauffement"].waitForExistence(timeout: 10))
        app.buttons["Passer l'échauffement"].tap()
        XCTAssertTrue(app.buttons["Fait"].waitForExistence(timeout: 5))
        app.buttons["Fait"].tap()
        XCTAssertTrue(app.staticTexts["Repos"].waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments.append("-recover")
        app.launch()
        XCTAssertTrue(app.buttons["Reprendre"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["Repos"].exists)
        capture("45-reprise")
        app.buttons["Reprendre"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5))
    }

    @MainActor func testLargeText() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        XCTAssertTrue(app.staticTexts["DÉMO : données fictives"].waitForExistence(timeout: 20))
        for (index, name) in ["Aujourd'hui", "Analyses", "Séances", "Habitudes", "Réglages"].enumerated() {
            tab(name)
            sleepBriefly(1)
            capture("5\(index)a-grand")
            app.swipeUp()
            sleepBriefly(1)
            capture("5\(index)b-grand")
        }
    }

    /// Contrôle automatique d'Apple : libellés, contrastes, tailles de texte et zones tactiles.
    @MainActor func testAccessibilityAudit() throws {
        app.launch()
        XCTAssertTrue(app.staticTexts["DÉMO : données fictives"].waitForExistence(timeout: 20))
        var found: [String] = []
        for name in ["Aujourd'hui", "Analyses", "Séances", "Habitudes", "Réglages"] {
            tab(name)
            sleepBriefly(1.5)
            try app.performAccessibilityAudit { issue in
                found.append("\(name) | \(issue.compactDescription) | \(issue.element?.label ?? "?") | \(issue.element?.elementType.rawValue ?? 0) | \(issue.element?.frame ?? .zero)")
                return true
            }
        }
        let list = XCTAttachment(string: found.joined(separator: "\n"))
        list.name = "audit"
        list.lifetime = .keepAlways
        add(list)
        print("AUDIT\n" + found.map { "AUDIT " + $0 }.joined(separator: "\n"))
    }
}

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
        app.buttons["Badges et niveau"].tap()
        XCTAssertTrue(app.staticTexts["Première séance"].waitForExistence(timeout: 5))
        capture("12-badges")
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
}

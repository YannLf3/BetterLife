import XCTest

/// Pages de la montre et séance complète, en mode démo (rien n'est écrit dans Santé).
final class BetterLife_Watch_AppUITests: XCTestCase {
    @MainActor private func launch(_ arguments: [String]) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uiTest"] + arguments
        app.launch()
        return app
    }

    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testPages() {
        for (page, text) in [("score", "Forme"), ("workouts", "Reprise en douceur"), ("water", "+25 cl"), ("mind", "Respirer"), ("habits", "Lecture")] {
            let app = launch(["-page", page])
            XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.waitForExistence(timeout: 30))
            capture(app, "watch-\(page)")
        }
    }

    @MainActor func testWorkout() {
        let app = launch(["-startWorkout", "YES"])
        XCTAssertTrue(app.staticTexts["Échauffement"].waitForExistence(timeout: 30))
        capture(app, "watch-echauffement")
        app.swipeRight()
        let skipWarmup = app.buttons["Passer l'échauffement"]
        XCTAssertTrue(skipWarmup.waitForExistence(timeout: 5))
        skipWarmup.tap()
        let done = app.buttons["Fait"]
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        capture(app, "watch-exercice")
        done.tap()
        let skip = app.buttons["Passer"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        capture(app, "watch-repos")
        skip.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        app.swipeRight()
        let end = app.buttons["Terminer"]
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        capture(app, "watch-controles")
        if !end.isHittable { app.swipeUp() }
        end.tap()
        XCTAssertTrue(app.staticTexts["Ressenti"].waitForExistence(timeout: 10))
        capture(app, "watch-resume")
    }

    @MainActor func testCheckIn() {
        let app = launch(["-page", "mind"])
        let button = app.buttons["Ma forme réelle"]
        XCTAssertTrue(button.waitForExistence(timeout: 30))
        if !button.isHittable { app.swipeUp() }
        button.tap()
        let answer = app.buttons.matching(NSPredicate(format: "label CONTAINS 'En forme'")).firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 5))
        capture(app, "watch-ressenti")
        answer.tap()
        XCTAssertTrue(app.buttons["Ma forme : 4/5"].waitForExistence(timeout: 5))
    }

    @MainActor func testWorkoutSurvivesTermination() {
        var app = launch(["-startWorkout", "YES"])
        XCTAssertTrue(app.staticTexts["Échauffement"].waitForExistence(timeout: 30))
        app.terminate()
        app = launch(["-recover"])
        XCTAssertTrue(app.buttons["Reprendre"].waitForExistence(timeout: 30))
        capture(app, "watch-reprise")
    }
}

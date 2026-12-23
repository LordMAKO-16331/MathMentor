import XCTest

@MainActor final class ProfileUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-IsolatedHistory"]
        app.launchEnvironment = ["HistoryTestRun": UUID().uuidString]
        app.launch()
        app.buttons["home.settings"].tap()
        return app
    }

    func testProfileAndFamily() {
        let app = launch()
        for id in ["local","ai","data","privacy"] {
            XCTAssertTrue(app.buttons["profile." + id].waitForExistence(timeout: 5))
        }
        app.buttons["profile.local"].tap()
        let nickname = app.textFields["student.nickname"]
        nickname.tap()
        nickname.typeText("Maple")
        app.buttons["student.save"].tap()
        XCTAssertTrue(app.staticTexts["档案已保存到本机"].waitForExistence(timeout: 4))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["profile.local"].tap()
        XCTAssertEqual(nickname.value as? String, "Maple")
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        let tabs = app.tabBars.buttons
        (tabs["tab.parent"].exists ? tabs["tab.parent"] : tabs["家长辅导"]).tap()
        app.buttons["profile.parent"].tap()
        XCTAssertTrue(app.staticTexts["最近 7 天还没有学习记录"].waitForExistence(timeout: 5))
    }

    func testPrivacySwitchIsShared() {
        let app = launch()
        app.buttons["profile.privacy"].tap()
        let toggle = app.switches["privacy.images"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, "1")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["profile.ai"].tap()
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["profile.privacy"].tap()
        XCTAssertEqual(toggle.value as? String, "0")
    }
}

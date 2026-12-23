import XCTest

final class FoundationUITests: XCTestCase {
    // UI-001
    @MainActor func testLaunchShowsHome() {
        let app = XCUIApplication()
        app.launchArguments += ["-IsolatedHistory"]
        app.launch()
        XCTAssertTrue(app.staticTexts["一起检查作业"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["home.camera"].isHittable)
        XCTAssertTrue(app.buttons["home.album"].isHittable)
    }

    // UI-002
    @MainActor func testSwitchTabs() {
        let app = XCUIApplication()
        app.launchArguments += ["-IsolatedHistory"]
        app.launch()
        for (id, title, marker) in [("tab.history", "学习记录", "history.work"),
                                    ("tab.parent", "家长辅导", "profile.parent"),
                                    ("tab.home", "首页", "home.camera")] {
            let buttons = app.tabBars.buttons
            let tab = buttons[id].exists ? buttons[id] : buttons[title]
            XCTAssertTrue(tab.waitForExistence(timeout: 5))
            tab.tap()
            XCTAssertTrue(app.buttons[marker].waitForExistence(timeout: 5))
        }
    }

    // UI-003 仅模拟器检查无相机分支。
    #if targetEnvironment(simulator) && os(iOS)
    @MainActor func testCameraFallbackAndReturn() {
        let app = XCUIApplication()
        app.launchArguments += ["-IsolatedHistory"]
        app.launch()
        let camera = app.buttons["home.camera"]
        XCTAssertTrue(camera.waitForExistence(timeout: 5))
        camera.tap()
        let notice = app.descendants(matching: .any)["intake.notice"]
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        XCTAssertTrue(notice.label.contains("模拟器无法使用相机"))
        XCTAssertTrue(app.buttons["intake.album"].isHittable)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(camera.waitForExistence(timeout: 5))
        XCTAssertFalse(notice.exists)
    }
    #endif

    @MainActor func testIsolatedHistoryAndDataControls() {
        let app = XCUIApplication()
        app.launchArguments = ["-IsolatedHistory"]
        app.launch()
        let tabs = app.tabBars.buttons
        func select(_ id: String, _ label: String) {
            (tabs[id].exists ? tabs[id] : tabs[label]).tap()
        }
        select("tab.history", "学习记录")
        app.buttons["history.work"].tap()
        XCTAssertTrue(app.staticTexts["还没有作业记录"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["history.errors"].tap()
        XCTAssertTrue(app.staticTexts["还没有归档题目"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        select("tab.home", "首页")
        app.buttons["home.settings"].tap()
        app.buttons["profile.data"].tap()
        app.buttons["删除全部学习记录"].tap()
        XCTAssertTrue(app.alerts.buttons["取消"].waitForExistence(timeout: 5))
        app.alerts.buttons["取消"].tap()
    }

    @MainActor func testArchiveSurvivesRelaunch() throws {
        let app = XCUIApplication()
        let run = UUID().uuidString
        let photo = try XCTUnwrap(Bundle(for: FoundationUITests.self).url(forResource: "B02_student_error", withExtension: "png"))
        app.launchArguments = ["-IsolatedHistory"]
        app.launchEnvironment = ["HistoryTestRun": run, "HistoryTestPhoto": try Data(contentsOf: photo).base64EncodedString(),
                                 "HistoryTestQuestion": "3(x+4)=19", "HistoryTestSteps": "3x+4=19|3x=15", "HistoryTestAnswer": "x=5"]
        app.launch()
        let link = app.buttons["homework." + run]
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        app.terminate()
        app.launchEnvironment = ["HistoryTestRun": run]
        app.launch()
        XCTAssertTrue(link.waitForExistence(timeout: 8))
        link.tap()
        XCTAssertTrue(app.buttons["作业原图"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["学生答案  x=5"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        let tabs = app.tabBars.buttons
        (tabs["tab.history"].exists ? tabs["tab.history"] : tabs["学习记录"]).tap()
        for key in ["history.work", "history.errors"] {
            app.buttons[key].tap()
            XCTAssertTrue(link.waitForExistence(timeout: 5))
            link.tap()
            XCTAssertTrue(app.buttons["标记已订正"].waitForExistence(timeout: 5))
            app.navigationBars.buttons.firstMatch.tap()
            app.navigationBars.buttons.firstMatch.tap()
        }
        (tabs["tab.home"].exists ? tabs["tab.home"] : tabs["首页"]).tap()
        app.buttons["home.settings"].tap()
        app.buttons["profile.data"].tap()
        app.buttons["删除全部学习记录"].tap()
        app.alerts.buttons["全部删除"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["还没有学习记录"].waitForExistence(timeout: 5))
    }
}

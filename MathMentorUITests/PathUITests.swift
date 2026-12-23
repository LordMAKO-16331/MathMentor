import XCTest

final class PathUITests: XCTestCase {
    @MainActor func testIndependentFlow() {
        let app = XCUIApplication()
        app.launchArguments = ["-IsolatedHistory"]
        app.launch()
        let bar = app.tabBars.buttons
        (bar["tab.history"].exists ? bar["tab.history"] : bar["学习记录"]).tap()
        app.buttons["history.cards"].tap()
        app.buttons["整数运算"].tap()
        app.buttons["retest.integers"].tap()
        XCTAssertTrue(app.staticTexts["exercise.question"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["查看解析"].exists)
        XCTAssertFalse(app.buttons["联网 AI 辅导"].exists)
        let answer = app.textFields["exercise.answer"]
        answer.tap()
        answer.typeText("0")
        app.buttons["exercise.submit"].tap()
        let feedback = app.staticTexts["exercise.feedback"]
        XCTAssertTrue(feedback.waitForExistence(timeout: 5))
        XCTAssertTrue(feedback.label.contains("答案错误"))
        XCTAssertTrue(app.buttons["联网 AI 辅导"].exists)
        app.buttons["再练一道同类题"].tap()
        XCTAssertFalse(feedback.exists)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        for _ in 0..<3 {
            app.navigationBars.buttons.firstMatch.tap()
        }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout:5))
        let tabs = app.tabBars.buttons
        (tabs["tab.history"].exists ? tabs["tab.history"] : tabs["学习记录"]).tap()
        app.buttons["history.retest"].tap()
        XCTAssertTrue(app.staticTexts["未通过"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["history.analysis"].tap()
        XCTAssertTrue(app.staticTexts["复测 1 次 · 通过 0 次"].waitForExistence(timeout: 5))
    }

    @MainActor func testLinkedRetest() throws {
        let app = XCUIApplication()
        let run = UUID().uuidString
        let url = try XCTUnwrap(Bundle(for: PathUITests.self).url(forResource: "B02_student_error", withExtension: "png"))
        app.launchArguments = ["-IsolatedHistory"]
        app.launchEnvironment = ["HistoryTestRun": run, "HistoryTestPhoto": try Data(contentsOf: url).base64EncodedString(),
                                 "HistoryTestQuestion": "3(x+4)=19", "HistoryTestSteps": "3x+4=19|3x=15", "HistoryTestAnswer": "x=5"]
        app.launch()
        app.buttons["home.mistakes"].tap()
        let link = app.buttons["homework." + run]
        XCTAssertTrue(link.waitForExistence(timeout: 8))
        link.tap()
        app.buttons["题型卡 · 去括号"].tap()
        XCTAssertTrue(app.buttons["联网 AI 讲解这份作业"].exists)
        app.buttons["practice.expand"].tap()
        app.textFields["exercise.answer"].tap()
        app.textFields["exercise.answer"].typeText("0")
        app.buttons["exercise.submit"].tap()
        app.buttons["retest.expand"].tap()
        XCTAssertFalse(app.buttons["查看解析"].exists)
        app.textFields["exercise.answer"].tap()
        app.textFields["exercise.answer"].typeText("0")
        app.buttons["exercise.submit"].tap()
        XCTAssertTrue(app.staticTexts["exercise.feedback"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        for _ in 0..<5 {
            app.navigationBars.buttons.firstMatch.tap()
        }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout:5))
        let tabs = app.tabBars.buttons
        (tabs["tab.history"].exists ? tabs["tab.history"] : tabs["学习记录"]).tap()
        app.buttons["history.retest"].tap()
        XCTAssertTrue(link.waitForExistence(timeout: 5))
    }
}

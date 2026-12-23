import XCTest

final class PracticeEditingTests: XCTestCase {
    @MainActor func testDraftAndResubmit() {
        let app = XCUIApplication()
        app.launchArguments = ["-IsolatedHistory"]
        app.launch()
        app.buttons["home.practice"].tap()
        app.buttons["practice.integers"].tap()
        let steps = app.textViews["exercise.steps"]
        let answer = app.textFields["exercise.answer"]
        let feedback = app.staticTexts["exercise.feedback"]
        steps.tap()
        steps.typeText("1+2\n3")
        answer.tap()
        answer.typeText("5")
        steps.tap()
        XCTAssertEqual(steps.value as? String, "1+2\n3")
        XCTAssertEqual(answer.value as? String, "5")
        XCTAssertFalse(feedback.exists)
        answer.tap()
        app.buttons["symbol.+"].tap()
        answer.typeText("1")
        XCTAssertEqual(answer.value as? String, "5+1")
        XCTAssertFalse(feedback.exists)
        app.buttons["exercise.submit"].tap()
        XCTAssertTrue(feedback.waitForExistence(timeout: 4))
        app.buttons["exercise.edit"].tap()
        XCTAssertTrue(steps.waitForExistence(timeout: 4))
        XCTAssertEqual(steps.value as? String, "1+2\n3")
        XCTAssertEqual(answer.value as? String, "5+1")
        answer.tap()
        answer.typeText("0")
        XCTAssertFalse(feedback.exists)
        app.buttons["exercise.submit"].tap()
        XCTAssertTrue(feedback.waitForExistence(timeout: 4))
    }
}

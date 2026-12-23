import XCTest
@MainActor final class ParentUITests:XCTestCase {
    func shot(_ app:XCUIApplication,_ name:String) {
        let a = XCTAttachment(screenshot:app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
    func testGuide() throws {
        let app = XCUIApplication()
        let photo = try XCTUnwrap(Bundle(for:Self.self).url(forResource:"B02_student_error",withExtension:"png"))
        app.launchArguments = ["-MathMentorTestMode","-IsolatedHistory","-AppleInterfaceStyle","Dark"]
        app.launchEnvironment = ["HistoryTestRun":UUID().uuidString,"HistoryTestPhoto":try Data(contentsOf:photo).base64EncodedString(),"HistoryTestQuestion":"3(x+4)=19","HistoryTestSteps":"3x+4=19|3x=15","HistoryTestAnswer":"x=5"]
        app.launch()
        XCTAssertTrue(app.buttons["home.settings"].waitForExistence(timeout:6))
        shot(app,"Home")
        let tabs = app.tabBars.buttons
        (tabs["tab.parent"].exists ? tabs["tab.parent"] : tabs["家长辅导"]).tap()
        XCTAssertTrue(app.buttons["parent.map"].waitForExistence(timeout:5))
        shot(app,"Parent")
        app.buttons["parent.map"].tap()
        XCTAssertTrue(app.buttons["map.list"].waitForExistence(timeout:5))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        shot(app,"Map")
        app.buttons["map.list"].tap()
        app.buttons["concept.integers"].firstMatch.tap()
        XCTAssertTrue(app.buttons["lesson.ai"].waitForExistence(timeout:5))
        shot(app,"Detail")
        app.buttons["lesson.ai"].tap()
        XCTAssertTrue(app.buttons["guide.start"].waitForExistence(timeout:5))
        shot(app,"Mode")
        app.buttons["route.home"].tap()
        XCTAssertTrue(app.buttons["home.settings"].waitForExistence(timeout:5))
    }
    func testRedo() throws {
        let app = XCUIApplication()
        let run = UUID().uuidString
        let photo = try XCTUnwrap(Bundle(for:Self.self).url(forResource:"B02_student_error",withExtension:"png"))
        app.launchArguments = ["-IsolatedHistory"]
        app.launchEnvironment = ["HistoryTestRun":run,"HistoryTestPhoto":try Data(contentsOf:photo).base64EncodedString(),"HistoryTestQuestion":"3(x+4)=19","HistoryTestSteps":"3x+4=19|3x=15","HistoryTestAnswer":"x=5"]
        app.launch()
        app.buttons["home.mistakes"].tap()
        app.buttons["homework."+run].tap()
        let redo = app.buttons["work.redo"]
        for _ in 0..<4 where !redo.isHittable { app.swipeUp() }
        redo.tap()
        XCTAssertTrue(app.staticTexts["exercise.question"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["查看解析"].exists)
        let field = app.textFields["exercise.answer"]
        field.tap()
        field.typeText("x=7/3")
        XCTAssertFalse(app.staticTexts["exercise.feedback"].exists)
        app.buttons["exercise.submit"].tap()
        XCTAssertTrue(app.staticTexts["exercise.feedback"].waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["exercise.feedback"].label.contains("答案正确"))
        shot(app,"Redo")
    }
    func testLarge() {
        let app = XCUIApplication()
        app.launchArguments = ["-IsolatedHistory","-IsolatedLightPreview"]
        app.launchEnvironment = ["HistoryTestRun":UUID().uuidString]
        app.launch()
        XCTAssertTrue(app.buttons["home.camera"].waitForExistence(timeout:6))
        shot(app,"LargeHome")
        let tabs = app.tabBars.buttons
        (tabs["tab.parent"].exists ? tabs["tab.parent"] : tabs["家长辅导"]).tap()
        let map = app.buttons["parent.map"]
        if !map.isHittable { app.swipeUp() }
        map.tap()
        XCTAssertTrue(app.buttons["concept.integers"].firstMatch.waitForExistence(timeout:5))
        shot(app,"LargeList")
    }
}

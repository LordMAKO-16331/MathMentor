import XCTest

@MainActor final class Flow15Tests: XCTestCase {
    func shot(_ app: XCUIApplication, _ title: String) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = title
        image.lifetime = .keepAlways
        add(image)
    }

    func testLightDiscard() throws {
        let app = XCUIApplication()
        let photo = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "B02_student_error", withExtension: "png"))
        app.launchArguments = ["-IsolatedHistory","-IsolatedLightPreview","-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityMedium"]
        app.launchEnvironment = ["HistoryTestRun":UUID().uuidString,"ReviewTestPhoto":try Data(contentsOf: photo).base64EncodedString()]
        app.launch()
        app.buttons["home.album"].tap()
        XCTAssertTrue(app.buttons["review.local"].waitForExistence(timeout: 6))
        shot(app,"LightConfirmation")
        app.buttons["review.local"].tap()
        XCTAssertTrue(app.buttons["grading.home"].waitForExistence(timeout: 25))
        XCTAssertTrue(app.buttons["grading.home"].isHittable)
        _ = app.staticTexts["正在保存作业…"].waitForNonExistence(timeout: 4)
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        shot(app,"LightResult")
        let discard = app.buttons["grading.discard"]
        app.swipeUp()
        app.buttons["grading.more"].tap()
        XCTAssertFalse(app.alerts.firstMatch.exists)
        discard.tap()
        app.alerts.buttons["取消"].tap()
        app.buttons["grading.more"].tap()
        XCTAssertTrue(discard.waitForExistence(timeout:3))
        discard.tap()
        app.alerts.buttons["确认丢弃"].tap()
        XCTAssertTrue(app.buttons["home.album"].waitForExistence(timeout: 5))
    }

    func testFlow() throws {
        let app = XCUIApplication()
        let photo = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "B02_student_error", withExtension: "png"))
        app.launchArguments = ["-IsolatedHistory"]
        app.launchEnvironment = ["HistoryTestRun":UUID().uuidString,"ReviewTestPhoto":try Data(contentsOf: photo).base64EncodedString()]
        app.launch()
        app.buttons["home.album"].tap()
        XCTAssertTrue(app.buttons["review.cloud"].waitForExistence(timeout: 6))
        shot(app,"Confirmation")
        app.buttons["review.local"].tap()
        let again = app.buttons["grading.again"]
        XCTAssertTrue(again.waitForExistence(timeout: 25))
        RunLoop.current.run(until:Date().addingTimeInterval(0.7))
        shot(app,"Result")
        app.buttons["grading.original"].tap()
        XCTAssertTrue(app.navigationBars["作业原图"].waitForExistence(timeout:5))
        shot(app,"Original")
        app.buttons["关闭"].tap()
        app.buttons["grading.edit"].tap()
        XCTAssertTrue(app.navigationBars["修正识别"].waitForExistence(timeout:5))
        shot(app,"Edit")
        app.navigationBars["修正识别"].buttons["返回"].tap()
        app.buttons["grading.more"].tap()
        app.buttons["识别详情"].tap()
        XCTAssertTrue(app.navigationBars["识别详情"].waitForExistence(timeout:5))
        shot(app,"Diagnostics")
        app.buttons["关闭"].tap()
        let steps = app.buttons["grading.steps"]
        if !steps.isHittable { app.swipeUp() }
        steps.tap()
        XCTAssertTrue(app.navigationBars["逐步批改"].waitForExistence(timeout:5))
        shot(app,"Steps")
        app.navigationBars.buttons.firstMatch.tap()
        app.swipeDown()
        if !again.isHittable { app.swipeUp() }
        again.tap()
        XCTAssertTrue(app.buttons["review.local"].waitForExistence(timeout: 5))
        app.buttons["review.local"].tap()
        XCTAssertTrue(app.buttons["grading.home"].waitForExistence(timeout: 25))
        app.buttons["grading.crop"].tap()
        XCTAssertTrue(app.buttons["crop.done"].waitForExistence(timeout:6))
        shot(app,"Crop")
        let canvas = app.descendants(matching:.any)["crop.canvas"].firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout:5))
        canvas.pinch(withScale:5,velocity:5)
        XCTAssertGreaterThan(Double(canvas.value as? String ?? "") ?? 0,1)
        app.buttons["旋转"].firstMatch.tap()
        app.buttons["转 90°"].tap()
        canvas.pinch(withScale:5,velocity:5)
        canvas.pinch(withScale:5,velocity:5)
        XCTAssertEqual(canvas.value as? String,"12.0")
        canvas.swipeLeft()
        canvas.swipeRight()
        shot(app,"Zoom")
        app.buttons["重置"].tap()
        XCTAssertEqual(canvas.value as? String,"1.0")
        app.buttons["更多"].firstMatch.tap()
        XCTAssertTrue(app.buttons["crop.done"].isHittable)
        app.buttons["返回"].firstMatch.tap()
        XCTAssertTrue(app.buttons["review.local"].waitForExistence(timeout:6))
        app.buttons["review.local"].tap()
        XCTAssertTrue(app.buttons["grading.home"].waitForExistence(timeout:25))
        let verify = app.buttons["grading.verify"]
        if verify.exists {
            for _ in 0..<4 where !verify.isHittable { app.swipeUp() }
            verify.tap()
            XCTAssertTrue(app.buttons["grading.tutor"].waitForExistence(timeout:5))
            app.swipeDown()
            shot(app,"Verified")
        }
        app.buttons["grading.home"].tap()
        XCTAssertTrue(app.buttons["home.album"].waitForExistence(timeout: 4))
    }

    func testDraftAndTutor() {
        let app = XCUIApplication()
        app.launchArguments = ["-IsolatedHistory"]
        app.launchEnvironment = ["HistoryTestRun":UUID().uuidString]
        app.launch()
        app.buttons["home.practice"].tap()
        app.buttons["practice.integers"].firstMatch.tap()
        let answer = app.textFields["exercise.answer"]
        answer.tap()
        answer.typeText("5")
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        shot(app,"Practice")
        app.navigationBars.buttons["返回"].tap()
        XCTAssertTrue(app.alerts.buttons["继续编辑"].waitForExistence(timeout:4))
        shot(app,"Draft")
        app.alerts.buttons["继续编辑"].tap()
        XCTAssertEqual(answer.value as? String,"5")
        app.buttons["exercise.submit"].tap()
        app.buttons["联网 AI 辅导"].tap()
        XCTAssertTrue(app.buttons["route.home"].waitForExistence(timeout:6))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        shot(app,"Tutor")
        app.buttons["route.home"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["home.album"].exists)
    }

    func testReports() throws {
        let app = XCUIApplication()
        let run = UUID().uuidString
        let photo = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "B02_student_error", withExtension: "png"))
        app.launchArguments = ["-IsolatedHistory","-AppleInterfaceStyle","Dark","-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryXL"]
        app.launchEnvironment = ["HistoryTestRun":run,"HistoryTestPhoto":try Data(contentsOf: photo).base64EncodedString(),
                                 "HistoryTestQuestion":"3(x+4)=19","HistoryTestSteps":"3x+4=19|3x=15","HistoryTestAnswer":"x=5"]
        app.launch()
        app.buttons["home.mistakes"].tap()
        app.buttons["homework." + run].tap()
        app.buttons["work.more"].firstMatch.tap()
        let remove = app.buttons["取消归档"]
        if !remove.isHittable { app.swipeUp() }
        remove.tap()
        XCTAssertTrue(app.alerts.buttons["确认取消归档"].exists)
        app.alerts.buttons["取消"].tap()
        app.buttons["route.home"].tap()
        let tabs = app.tabBars.buttons
        (tabs["tab.history"].exists ? tabs["tab.history"] : tabs["学习记录"]).tap()
        app.buttons["history.analysis"].tap()
        XCTAssertTrue(app.navigationBars["学情分析"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        shot(app,"Analysis")
        if !app.buttons["report.errors"].isHittable { app.swipeUp() }
        app.buttons["report.errors"].tap()
        XCTAssertTrue(app.navigationBars["错误与作业"].waitForExistence(timeout:5))
        shot(app,"Evidence")
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout:4))
        (tabs["tab.parent"].exists ? tabs["tab.parent"] : tabs["家长辅导"]).tap()
        for _ in 0..<3 {
            let item = app.buttons["profile.parent"]
            if item.exists && item.isHittable { break }
            app.swipeUp()
        }
        app.buttons["profile.parent"].tap()
        XCTAssertTrue(app.navigationBars["学情分析"].waitForExistence(timeout: 5))
        shot(app,"Family")
        for _ in 0..<3 {
            let item = app.buttons["report.skills"]
            if item.exists && item.isHittable { break }
            app.swipeUp()
        }
        app.buttons["report.skills"].tap()
        XCTAssertTrue(app.navigationBars["知识点与练习"].waitForExistence(timeout:5))
        shot(app,"Guidance")
    }
}

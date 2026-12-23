import XCTest

@MainActor final class LibraryUITests:XCTestCase {
    let app = XCUIApplication()
    let run = UUID().uuidString
    var suffix = ""
    func launch(_ large:Bool = false) throws {
        let image = try XCTUnwrap(Bundle(for:Self.self).url(forResource:"B02_student_error",withExtension:"png"))
        suffix = large ? "Large" : ""
        app.launchArguments = ["-IsolatedHistory","-MathMentorTestMode"] + (large ? ["-IsolatedLightPreview"] : ["-AppleInterfaceStyle","Dark"])
        app.launchEnvironment = ["HistoryTestRun":run,"HistoryTestPhoto":try Data(contentsOf:image).base64EncodedString(),"HistoryTestQuestion":"3(x+4)=19","HistoryTestSteps":"3x+4=19|3x=15","HistoryTestAnswer":"x=5"]
        app.launch()
        XCTAssertTrue(app.buttons["home.settings"].waitForExistence(timeout:6))
    }
    func shot(_ name:String) {
        RunLoop.current.run(until:Date().addingTimeInterval(0.95))
        let a = XCTAttachment(screenshot:app.screenshot())
        a.name = "Shelf"+name+suffix
        a.lifetime = .keepAlways
        add(a)
    }
    func tap(_ id:String) {
        let b = app.buttons[id].firstMatch
        for _ in 0..<5 {
            if b.exists && b.isHittable { break }
            app.swipeUp()
        }
        b.tap()
    }
    func tab(_ key:String,_ label:String) {
        let items = app.tabBars.buttons
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout:5))
        (items["tab."+key].exists ? items["tab."+key] : items[label]).tap()
    }
    func back() { app.navigationBars.buttons.firstMatch.tap() }
    func testCancelUnarchiveKeepsVisibleRow() throws {
        try launch()
        tab("history","学习记录")
        tap("history.errors")
        let row = app.buttons["homework."+run]
        for action in ["取消", "确认取消归档"] {
            XCTAssertTrue(row.waitForExistence(timeout:5))
            XCTAssertTrue(row.isHittable)
            row.swipeLeft()
            app.buttons["取消归档"].firstMatch.tap()
            let alert = app.alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout:3))
            alert.buttons[action].tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout:3))
        }
        XCTAssertTrue(row.waitForNonExistence(timeout:5))
        back()
        tap("history.errors")
        XCTAssertTrue(app.staticTexts["还没有归档题目"].waitForExistence(timeout:5))
    }
    func testHistory() throws {
        try launch()
        shot("Home")
        tab("history","学习记录")
        shot("History")
        tap("history.errors")
        shot("Errors")
        tap("homework."+run)
        XCTAssertTrue(app.staticTexts["route.hint"].waitForExistence(timeout:4))
        XCTAssertTrue(app.staticTexts["route.hint"].label.contains("错题本"))
        shot("Detail")
        tap("work.correct")
        XCTAssertTrue(app.buttons["review.save"].waitForExistence(timeout:5))
        tap("review.save")
        XCTAssertTrue(app.buttons["work.steps"].waitForExistence(timeout:6))
        tap("work.steps")
        shot("Steps")
        back()
        tap("library.save")
        shot("Edit")
        tap("library.commit")
        back()
        back()
        tap("history.stars")
        XCTAssertTrue(app.buttons["homework."+run].waitForExistence(timeout:4))
        shot("Favorites")
        tap("library.edit.work."+run)
        let memo = app.descendants(matching:.any)["library.memo"].firstMatch
        memo.tap()
        memo.typeText("Review")
        tap("library.commit")
        XCTAssertTrue(app.buttons["library.edit.work."+run].waitForExistence(timeout:5))
        tap("library.edit.work."+run)
        tap("library.remove")
        app.alerts.buttons["确认"].tap()
        XCTAssertTrue(app.staticTexts["暂无匹配的收藏"].waitForExistence(timeout:5))
        back()
        tap("history.errors")
        XCTAssertTrue(app.buttons["homework."+run].waitForExistence(timeout:5))
        back()
        tap("history.analysis")
        shot("Analysis")
        back()
        tap("history.work")
        tap("work.filter")
        shot("Filter")
    }
    func testGuide() throws {
        try launch()
        tab("parent","家长辅导")
        shot("Family")
        tap("parent.assistant")
        XCTAssertTrue(app.tabBars.firstMatch.waitForNonExistence(timeout:4))
        shot("Choose")
        tap("homework."+run)
        tap("guide.start")
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout:6))
        shot("Chat")
        app.textFields.firstMatch.tap()
        app.textFields.firstMatch.typeText("Why?")
        XCTAssertTrue(app.buttons["发送"].isHittable)
        shot("ChatInput")
        tap("route.home")
        tap("home.summary")
        shot("Map")
        tap("concept.integers")
        shot("Lesson")
        tap("library.note")
        tap("library.topics")
        tap("topic.power")
        shot("Topics")
        back()
        shot("SummaryEdit")
        tap("library.commit")
        back()
        back()
        tab("history","学习记录")
        tap("history.notes")
        shot("Notes")
    }
    func testPractice() throws {
        try launch()
        tap("home.practice")
        tap("practice.integers")
        XCTAssertTrue(app.staticTexts["route.hint"].waitForExistence(timeout:4))
        XCTAssertTrue(app.staticTexts["route.hint"].label.contains("首页"))
        shot("Practice")
        let field = app.textFields["exercise.answer"]
        field.tap()
        field.typeText("0")
        shot("Keyboard")
        tap("exercise.submit")
        shot("Result")
        tap("retest.integers")
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        shot("Retest")
    }
    func testLarge() throws {
        try launch(true)
        shot("Home")
        tab("history","学习记录")
        shot("History")
        tap("history.work")
        tap("homework."+run)
        shot("Detail")
        tap("work.steps")
        shot("Steps")
        back()
        tap("route.home")
        tab("parent","家长辅导")
        shot("Family")
        tap("parent.map")
        shot("List")
    }
}

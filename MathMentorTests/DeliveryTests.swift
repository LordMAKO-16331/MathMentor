import Foundation
import Testing
@testable import MathMentor

@MainActor struct DeliveryTests {
    let sample = "-2³ ÷ (9/4) × (-2/3)² + (-0.8) - 5 × (-1/2²)"
    @Test func grouping() throws {
        let steps = ["= -8 × 4/9 × 4/9 - 4/5 + 5/4","= -128/81 - 4/5 + 5/4"]
        let p = ConfirmedProblem(question:sample,steps:steps)
        let r = MathValidator.validate(p)
        #expect(r.process == .correct && r.answer == .incomplete && r.firstError == nil)
        #expect(MathValidator.displayAnswer(sample) == "-1831/1620")
        #expect(MathValidator.displayAnswer("8÷(4/2)") == "4")
        #expect(MathValidator.displayAnswer("(8/4)/2") == "1")
        #expect(MathValidator.displayAnswer(#"8\div\frac{4}{2}"#) == "4")
        let unclear = sample.replacingOccurrences(of:"÷ (9/4)",with:"/ 9/4")
        #expect(MathValidator.validate(.init(question:unclear)).answer == .needsReview)
        #expect(MathValidator.displayAnswer(unclear) == nil)
        let messages = try TutorMessages.make(.hint,context:.init(versionID:UUID(),problem:p,report:r),history:[])
        #expect(messages[1].content.contains("-1831/1620"))
        #expect(messages[1].content.contains("(9/4)"))
    }
    @Test func rendering() {
        let s = FormulaText.display(#"""
        ## **方法**
        > 观察
        - $\boxed{\frac{1}{2}}$
        |项目|值|
        |---|---|
        |平方|\(2^{-2}\)|
        \[\sqrt{9}\]
        """#)
        for symbol in ["#","*","$","|","\\"] { #expect(!s.contains(symbol)) }
        #expect(s.contains("⁻²") && s.contains("√(9)") && s.contains("1⁄2"))
        #expect(FormulaText.display("|-2|") == "|-2|")
        #expect(FormulaText.conflicts(#"最终答案：$\boxed{\frac{569}{1620}}$"#,question:sample))
        #expect(!FormulaText.conflicts("最终答案：-1831/1620",question:sample))
    }
    @Test func migration() throws {
        let item = LibraryItem(id:"a",kind:.note,text:"旧稿",topic:"power",summary:true)
        var copy = try JSONDecoder().decode(LibraryItem.self,from:JSONEncoder().encode(item))
        #expect(copy.tags == ["power"])
        copy.toggleTag("root")
        let root = URL.temporaryDirectory.appending(path:UUID().uuidString)
        let store = LearningStore(root:root)
        defer { store.clear() }
        try store.updateLibrary(copy)
        let items = LearningStore(root:root).library.items.values
        for tag in ["power","root"] { #expect(items.filter { $0.includesTopic(tag) }.count == 1) }
        #expect(items.count == 1 && store.records.isEmpty)
    }
    @Test func repair() async throws {
        let fixture = LearningStoreTests()
        let store = LearningStore(root:URL.temporaryDirectory.appending(path:UUID().uuidString))
        defer { store.clear() }
        let id = UUID()
        let old = try await fixture.add(store,fixture.good,id:id,unclear:true)
        let before = try #require(store.record(id))
        store.tagWork(id,topics:["absolute","power"])
        var filter = WorkFilter()
        filter.topic = "power"
        #expect(filter.results(store.records,"").count == 1)
        #expect(store.record(id)?.skills == before.skills)
        #expect(before.current.bucket == .review)
        try store.updateLibrary(.work(before))
        store.append(.init(versionID:old.id,action:.hint,reply:"旧讲解"),to:id)
        var draft = ReviewText()
        draft.question = fixture.good.question
        draft.steps = fixture.good.steps.map { ReviewStep(text:$0) }
        draft.answer = "x = 7"
        #expect(store.regrade(id,expected:old.id,draft:draft,outcome:draft.result,raw:before.raw))
        #expect(!store.regrade(id,expected:old.id,draft:draft,outcome:draft.result,raw:[]))
        let reopened = LearningStore(root:store.root)
        let row = try #require(reopened.record(id))
        #expect(row.current.bucket == .right && row.current.dialogue.isEmpty)
        #expect(row.previous.first?.dialogue.count == 1)
        #expect(reopened.records.count == 1 && reopened.library.items.count == 1)
        #expect(FileManager.default.fileExists(atPath:reopened.photo(id,.input).path))
    }
}

extension DeliveryTests {
    @Test func networkConflict() async throws {
        let key = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName:key))
        let client = BailianClient { request in
            let body = try JSONDecoder().decode(BailianClient.Request.self,from:request.httpBody ?? Data())
            #expect(body.messages[1].content.contains("-1831/1620"))
            return (Data(#"{"choices":[{"finish_reason":"stop","message":{"content":"最终答案：569/1620"}}]}"#.utf8),200)
        }
        let connection = AIConnection(client:client,defaults:defaults,account:key)
        defer { try? connection.delete(); defaults.removePersistentDomain(forName:key) }
        try connection.save(key:UUID().uuidString,workspace:"",model:.standard)
        connection.authorizeText()
        let p = ConfirmedProblem(question:sample,steps:["-128/81-4/5+5/4"])
        let session = TutorSession(context:.init(versionID:UUID(),problem:p,report:MathValidator.validate(p)),arguments:[],connection:connection)
        var saved = 0
        session.onReply = { _ in saved += 1 }
        await session.send(.hint)
        #expect(session.turns.count == 1 && saved == 0)
        #expect(session.turns.first?.reply.contains("尚未可靠核实") == true)
    }
}

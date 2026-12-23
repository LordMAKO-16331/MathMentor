import Testing
import Foundation
@testable import MathMentor

@MainActor struct ParentTests {
    @Test func lessons() {
        let nodes = Concept.all
        #expect(Set(nodes.map(\.id)).count == 34)
        var done = Set<String>()
        for _ in nodes {
            for node in nodes where Set(node.parents).isSubset(of:done) { done.insert(node.id) }
        }
        #expect(done.count == nodes.count)
        #expect(Set(Skill.allCases.map(\.id)).isSubset(of:done))
        #expect(nodes.allSatisfy { !$0.example.isEmpty && $0.ask.contains("？") })
    }
    @Test func separate() async throws {
        let f = TutorTests()
        let t = f.session(f.b02)
        #expect(t.turns.isEmpty && t.mode == .parent)
        let messages = try TutorMessages.make(.hint,context:t.context,history:[])
        #expect(messages[0].content.contains("家长指导"))
        await t.send(.hint)
        t.select(.student)
        #expect(t.turns.isEmpty)
        await t.send(.hint)
        #expect(t.turns.first?.mode == .student)
        t.select(.parent)
        #expect(t.turns.count == 1 && t.turns.first?.mode == .parent)
    }
    @Test func linked() async throws {
        let url = URL.temporaryDirectory.appending(path:UUID().uuidString)
        let store = LearningStore(root:url)
        defer { store.clear() }
        let id = UUID()
        _ = try await LearningStoreTests().add(store,LearningPathTests().wrong,id:id)
        let row = try #require(store.record(id))
        #expect(Set(Concept.related(row).map(\.id)).isSuperset(of:["distribute","expand","equation"]))
        #expect(store.conceptIndex()["distribute"]?.errors == 1)
        for _ in 0..<2 {
            var redo = PracticeEvent(id:UUID(),skill:.expand,source:row,retest:false,input:ConfirmedProblem(question:row.current.question,finalAnswer:"x=7/3"))
            redo.redo = true
            try store.submit(redo)
        }
        let saved = LearningStore(root:url)
        #expect(saved.attempts.filter { $0.redo == true && $0.passed && !$0.retest }.count == 2)
        #expect(saved.record(id)?.current.answer == "x=5")
        #expect(saved.dashboard(days:7).passed == 0)
        store.clear()
        #expect(store.conceptIndex().isEmpty)
    }
}

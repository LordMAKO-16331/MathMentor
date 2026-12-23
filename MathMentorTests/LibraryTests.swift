import Foundation
import Testing
@testable import MathMentor

@MainActor struct LibraryTests {
    @Test func marks() async throws {
        let root = URL.temporaryDirectory.appending(path:UUID().uuidString)
        let store = LearningStore(root:root)
        defer { store.clear() }
        let id = UUID()
        _ = try await LearningStoreTests().add(store,LearningPathTests().good,id:id)
        var legacy = try #require(store.record(id))
        legacy.archive = .manual
        legacy.bookmarked = nil
        try JSONEncoder().encode(legacy).write(to:store.folder(id).appending(path:"record.json"))
        let next = LearningStore(root:root)
        #expect(next.archived.isEmpty)
        var item = try #require(next.library.items.values.first)
        #expect(item.stars == 1 && item.workID == id)
        item.stars = 3
        item.memo = "注意分配律"
        try next.updateLibrary(item)
        let copy = LearningStore(root:root)
        #expect(copy.library.items[item.key]?.stars == 3)
        #expect(copy.library.items[item.key]?.memo == item.memo)
        try copy.updateLibrary(item,remove:true)
        let reopened = LearningStore(root:root)
        #expect(reopened.library.items.isEmpty && reopened.records.count == 1)
        #expect(reopened.dashboard(days:0).right == 1)
    }
    @Test func searchAndSeparation() async throws {
        let store = LearningStore(root:URL.temporaryDirectory.appending(path:UUID().uuidString))
        defer { store.clear() }
        let id = UUID()
        _ = try await LearningStoreTests().add(store,LearningPathTests().wrong,id:id)
        _ = try await LearningStoreTests().add(store,LearningPathTests().good)
        let row = try #require(store.record(id))
        #expect(row.current.savedReport.firstError?.line == 2)
        #expect(row.current.savedReport.firstError?.cause == .ET03)
        #expect(row.current.savedReport.transitions.last?.followsError == true)
        var f = WorkFilter()
        f.topic = "distribute"
        f.domain = .linear
        f.state = .wrong
        #expect(f.results(store.records,"3 (x").map(\.id) == [id])
        f.start = Date().addingTimeInterval(86400)
        #expect(f.results(store.records,"").isEmpty)
        var item = LibraryItem.work(row)
        try store.updateLibrary(item)
        #expect(store.archived.count == 1)
        try store.updateLibrary(item,remove:true)
        #expect(store.archived.count == 1)
        item.summary = true
        try store.updateLibrary(item)
        store.mark(id,archive:.none)
        #expect(store.library.items.count == 1 && store.archived.isEmpty)
        store.delete(id)
        #expect(store.library.items.isEmpty && store.records.count == 1)
    }
    @Test func otherItemsAndClear() throws {
        let root = URL.temporaryDirectory.appending(path:UUID().uuidString)
        let store = LearningStore(root:root)
        defer { store.clear() }
        let example = try #require(Skill.integers.example(3))
        for retest in [true,false] {
            let event = PracticeEvent(id:UUID(),skill:.integers,source:nil,retest:retest,input:example)
            try store.submit(event)
            try store.updateLibrary(.exercise(event))
        }
        let id = UUID()
        var reply = LibraryItem.explanation(id,"先观察符号")
        try store.updateLibrary(reply)
        reply.summary = true
        try store.updateLibrary(reply)
        try store.updateLibrary(.init(id:"example.power",kind:.lesson,text:"整数幂",topic:"power"))
        let reopened = LearningStore(root:root)
        #expect(reopened.library.items.count == 5 && reopened.attempts.count == 2)
        #expect(reopened.dashboard(days:0).tests == 1 && reopened.archived.isEmpty)
        reopened.clear()
        #expect(LearningStore(root:root).library.items.isEmpty)
    }
    @Test func states() {
        #expect(WorkState(.correct,.incorrect) == .process)
        #expect(WorkState(.correct,.insufficient) == .direct)
        #expect(WorkState(.incorrect,.correct,uncertain:true) == .review)
        #expect(WorkState(.correct,.correct) == .correct)
        #expect(MathValidator.displayAnswer("3(x+4)=19") == "x=7/3")
    }
}

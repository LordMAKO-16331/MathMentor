#if os(iOS)
import Foundation
import Testing
@testable import MathMentor

@MainActor struct FreezeTests {
    @Test func dismissedRevision() async throws {
        let root = URL.temporaryDirectory.appending(path:UUID().uuidString)
        let store = LearningStore(root:root)
        defer { store.clear() }
        let f = LearningStoreTests()
        let id = UUID()
        let first = try await f.add(store,f.bad,id:id)
        let row = try #require(store.record(id))
        let image = try Data(contentsOf:store.photo(id,.original))
        try store.updateLibrary(.work(row))
        let event = PracticeEvent(id:UUID(),skill:.expand,source:row,retest:true,input:f.bad)
        try store.submit(event)
        #expect(store.archived.count == 1)
        store.mark(id,archive:.none)
        #expect(store.archived.isEmpty)
        #expect(store.records.count == 1)
        #expect(store.archived.isEmpty)
        let reopened = LearningStore(root:root)
        var saved = try #require(reopened.record(id))
        #expect(reopened.archived.isEmpty)
        #expect(saved.current.id == first.id && saved.current.archiveDismissed == true)
        #expect(saved.current.answerResult == row.current.answerResult)
        #expect(reopened.dashboard(days:0).wrong == 1)
        #expect(reopened.dashboard(days:0).outstanding == 0)
        #expect(reopened.library.items[LibraryItem.work(row).key] != nil)
        #expect(saved.retestIDs == [event.id])
        let restored = try Data(contentsOf:reopened.photo(id,.original))
        #expect(restored == image)
        saved.archive = .automatic
        saved.archiveRule = nil
        try JSONEncoder().encode(saved).write(to:store.folder(id).appending(path:"record.json"))
        let migrated = LearningStore(root:root)
        #expect(migrated.archived.isEmpty)
        migrated.mark(id,archive:.automatic)
        let next = LearningStore(root:root)
        #expect(next.archived.first?.id == id)
        next.mark(id,archive:.none)
        _ = try await f.add(next,f.bad,id:id,number:2)
        _ = try await f.add(next,f.bad)
        let latest = LearningStore(root:root)
        #expect(latest.archived.count == 2)
        #expect(latest.record(id)?.previous.first?.archiveDismissed == true)
    }

    @Test func parameterClassification() {
        let q = "讨论 (3x)/2 + 7x² - a(x+5) = 0 是否有解。"
        #expect(MathDomain.classify(q) == .parameter)
        #expect(MathDomain.classify("讨论 y^2-b(y+1)=0 是否有解？") == .parameter)
        #expect(MathDomain.classify("x+y=1") == .unclassified)
        #expect(MathDomain.classify("x²+y²=1") == .unclassified)
        #expect(MathDomain.classify("2y+1=3") == .linear)
        #expect(MathDomain.classify("m²-4=0") == .quadratic)
        let report = MathValidator.validate(ConfirmedProblem(question:q,finalAnswer:"x=0"))
        #expect(report.answer == .unsupported)
    }
}
#endif

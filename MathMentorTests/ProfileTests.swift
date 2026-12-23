#if os(iOS)
import Foundation
import Testing
@testable import MathMentor

private actor NetworkSpy {
    var calls = 0
    func hit() { calls += 1 }
}

@MainActor struct ProfileTests {
    @Test func profileAndClear() throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = LearningStore(root: root)
        defer { store.clear() }
        #expect(store.profile.grade == "初一" && store.profile.nickname.isEmpty)
        var value = StudentProfile(nickname: "", grade: "初二", goal: "每天练一道")
        try store.saveProfile(value)
        #expect(LearningStore(root: root).profile == value)
        value.nickname = "小树"
        try store.saveProfile(value)
        #expect(LearningStore(root: root).profile == value)
        #expect(store.records.isEmpty && store.attempts.isEmpty)
        store.clear()
        #expect(store.profile == StudentProfile())
        #expect(LearningStore(root: root).profile == StudentProfile())
    }

    @Test func familyUsesCurrentEvidence() async throws {
        let store = LearningStore(root: URL.temporaryDirectory.appending(path: UUID().uuidString))
        defer { store.clear() }
        let fixtures = LearningStoreTests()
        #expect(ProgressSummary.recent(store).recommended.isEmpty)
        let id = UUID()
        _ = try await fixtures.add(store, fixtures.bad, id: id)
        _ = try await fixtures.add(store, fixtures.good)
        _ = try await fixtures.add(store, fixtures.good, unclear: true)
        let report = ProgressSummary.recent(store)
        #expect(report.denominator == 2 && report.count(.review) == 1)
        #expect(report.outstanding == 1 && report.recommended == [.expand])
        #expect(Skill.allCases.allSatisfy { $0.familyQuestion.contains("？") })
        #expect(ProgressSummary.recent(store, now: Date().addingTimeInterval(8*86400)).rows.isEmpty)
        store.mark(id, archive: .automatic, corrected: true)
        #expect(ProgressSummary.recent(store).outstanding == 0 && store.attempts.isEmpty)
        let row = try #require(store.record(id))
        let problem = try #require(Skill.expand.example(23))
        try store.submit(PracticeEvent(id: UUID(), skill: .expand, source: row, retest: true, input: problem))
        #expect(ProgressSummary.recent(store).events.filter(\.passed).count == 1)
        store.delete(id)
        #expect(ProgressSummary.recent(store).mistakes.isEmpty && store.attempts.isEmpty)
    }

    @Test func revokingStopsEachTransport() async throws {
        let name = UUID().uuidString
        let prefs = try #require(UserDefaults(suiteName: name))
        let spy = NetworkSpy()
        let client = BailianClient { _ in
            await spy.hit()
            try await Task.sleep(for: .seconds(3))
            return (Data(#"{"choices":[{"message":{"content":"late"}}]}"#.utf8), 200)
        }
        let connection = AIConnection(client: client, defaults: prefs, account: name)
        defer { try? connection.delete(); prefs.removePersistentDomain(forName: name) }
        try connection.save(key: UUID().uuidString, workspace: "", model: .standard)
        let messages = [ChatMessage(role:"user",content:"1+1")]
        for image in [false,true] {
            let png = image ? Data([1]) : nil
            if image { connection.setImageConsent(true) } else { connection.authorizeText() }
            let task = Task { try await connection.request(messages, limit: 10, png: png) }
            let expected = image ? 2 : 1
            for _ in 0..<100 {
                if await spy.calls == expected { break }
                try await Task.sleep(for: .milliseconds(10))
            }
            #expect(await spy.calls == expected)
            if image { connection.setImageConsent(false) } else { connection.setTextConsent(false) }
            do { _ = try await task.value; Issue.record("已撤销请求不应返回") }
            catch { #expect(error as? AIError == .cancelled) }
            do { _ = try await connection.request(messages, limit: 10, png: png); Issue.record("未授权") }
            catch { #expect(error as? AIError == .privacy) }
            #expect(await spy.calls == expected)
        }
        let restored = AIConnection(client: client, defaults: prefs, account: name)
        #expect(!restored.consent && !restored.imageConsent && restored.imageDecisionMade)
        #expect(restored.configured)
    }
}
#endif

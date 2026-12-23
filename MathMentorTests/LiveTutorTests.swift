import Foundation
import Testing
@testable import MathMentor

private actor RequestCounter {
    var count = 0
    func record() { count += 1 }
}

@MainActor
struct LiveTutorTests {
    let b01 = ConfirmedProblem(question: "5(x-1)=3(2x-4)", steps: ["5x-5=6x-12", "5x-6x=-12+5", "-x=-7"], finalAnswer: "x=7")
    let b02 = ConfirmedProblem(question: "3(x+4)=19", steps: ["3x+4=19", "3x=15"], finalAnswer: "x=5")

    func context(_ problem: ConfirmedProblem) -> TutorContext {
        TutorContext(versionID: UUID(), problem: problem, report: MathValidator.validate(problem))
    }

    @Test func payloadAndHistory() throws {
        let first = try TutorMessages.make(.hint, context: context(b02), history: [])
        #expect(first[1].content.contains("首错第2行 ET03"))
        #expect(first[1].content.contains("3x+4=19"))
        let history = [TutorTurn(action: .hint, reply: "先看分配律。")]
        let more = try TutorMessages.make(.question("还有其他方法吗"), context: context(b01), history: history)
        #expect(more.map(\.role) == ["system", "user", "user", "assistant", "user"])
        #expect(more.last?.content == "还有其他方法吗")
        #expect(more[1].content.contains("答案正确"))
        #expect(try TutorMessages.make(.solution, context: context(b01), history: []).last?.content.contains("完整解析") == true)
        #expect(throws: AIError.privacy) {
            try TutorMessages.make(.question("我叫小明"), context: context(b01), history: [])
        }
        #expect(throws: AIError.endpoint) {
            try AIConfig(model: .standard, workspace: "invalid.example", key: "").url()
        }
    }

    @Test func blockedAndMalformedResponses() async throws {
        let config = AIConfig(model: .standard, workspace: "", key: UUID().uuidString)
        for (code, body, expected) in [(401, "", AIError.invalid), (429, "", .limited),
            (403, "AllocationQuota.FreeTierOnly", .quota), (200, "{}", .schema), (200, "", .body), (200, #"{"choices":[{"finish_reason":"length","message":{"content":null}}]}"#, .truncated),
            (200, #"{"choices":[{"message":{"content":" "}}]}"#, .empty), (503, "", .service)] {
            let client = BailianClient { _ in (Data(body.utf8), code) }
            await #expect(throws: expected) { try await client.complete(config, messages: [], limit: 8) }
        }
        for (code, expected) in [(URLError.Code.timedOut, AIError.timeout), (.notConnectedToInternet, .offline)] {
            let client = BailianClient { _ in throw URLError(code) }
            await #expect(throws: expected) { try await client.complete(config, messages: [], limit: 8) }
        }
    }

    @Test func keychainOneProbeAndUsage() async throws {
        let id = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: id))
        let counter = RequestCounter()
        let client = BailianClient { request in
            await counter.record()
            #expect(request.url?.host == "workspace.cn-beijing.maas.aliyuncs.com")
            #expect(request.url?.path == "/compatible-mode/v1/chat/completions")
            #expect(request.httpMethod == "POST")
            let body = try JSONDecoder().decode(BailianClient.Request.self, from: request.httpBody ?? Data())
            #expect(body.model == "qwen3-vl-plus")
            #expect(!body.enable_thinking && !body.stream)
            #expect(body.max_tokens == 8 && body.messages.count == 1)
            return (Data(#"{"choices":[{"message":{"content":"OK"}}],"usage":{"prompt_tokens":7,"completion_tokens":1,"total_tokens":8}}"#.utf8), 200)
        }
        let connection = AIConnection(client: client, defaults: defaults, account: id)
        defer { try? connection.delete(); defaults.removePersistentDomain(forName: id) }
        try connection.save(key: UUID().uuidString, workspace: "workspace", model: .standard)
        #expect(AIConnection(client: client, defaults: defaults, account: id).configured)
        await connection.test()
        await connection.test()
        #expect(await counter.count == 1)
        #expect(defaults.integer(forKey: "ai.tokens") == 8)
        #expect(connection.probe?.text == "OK")
        #expect(connection.probe?.diagnostics?.responseID == nil)
        #expect(connection.probe?.diagnostics?.model == nil)
        #expect(connection.probe?.usage?.completion_tokens == 1)
        try connection.delete()
        #expect(!AIConnection(client: client, defaults: defaults, account: id).configured)
    }

    @Test func pendingAndInvalidation() async throws {
        let id = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: id))
        let counter = RequestCounter()
        let client = BailianClient { _ in
            await counter.record()
            try? await Task.sleep(for: .milliseconds(250))
            return (Data(#"{"choices":[{"message":{"content":"过期响应"}}]}"#.utf8), 200)
        }
        let connection = AIConnection(client: client, defaults: defaults, account: id)
        defer { try? connection.delete(); defaults.removePersistentDomain(forName: id) }
        try connection.save(key: UUID().uuidString, workspace: "", model: .standard)
        connection.authorizeText()
        let session = TutorSession(context: context(b01), arguments: [], connection: connection)
        let first = Task { await session.send(.hint) }
        for _ in 0..<100 where await counter.count == 0 { try await Task.sleep(for: .milliseconds(1)) }
        await session.send(.hint)
        session.invalidate()
        await first.value
        #expect(await counter.count == 1)
        #expect(!session.active && session.turns.isEmpty)
    }

    @Test func quotaStopsFurtherRequests() async throws {
        let id = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: id))
        let counter = RequestCounter()
        let client = BailianClient { _ in
            await counter.record()
            return (Data("AllocationQuota.FreeTierOnly".utf8), 403)
        }
        let connection = AIConnection(client: client, defaults: defaults, account: id)
        defer { try? connection.delete(); defaults.removePersistentDomain(forName: id) }
        try connection.save(key: UUID().uuidString, workspace: "", model: .standard)
        await connection.test()
        #expect(connection.exhausted)
        let restored = AIConnection(client: client, defaults: defaults, account: id)
        await restored.test()
        #expect(restored.exhausted)
        #expect(await counter.count == 1)
    }

    @Test func retryAndHistory() async throws {
        let id = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: id))
        let counter = RequestCounter()
        let client = BailianClient { request in
            await counter.record()
            let count = await counter.count
            if count == 1 { throw URLError(.timedOut) }
            if count == 3 {
                let body = try JSONDecoder().decode(BailianClient.Request.self, from: request.httpBody ?? Data())
                #expect(body.messages.last?.content == "还有其他方法吗")
                #expect(body.messages.contains { $0.role == "assistant" && $0.content == "先看括号" })
            }
            return (Data(#"{"choices":[{"message":{"content":"先看括号"}}]}"#.utf8), 200)
        }
        let connection = AIConnection(client: client, defaults: defaults, account: id)
        defer { try? connection.delete(); defaults.removePersistentDomain(forName: id) }
        try connection.save(key: UUID().uuidString, workspace: "", model: .standard)
        connection.authorizeText()
        let session = TutorSession(context: context(b02), arguments: [], connection: connection)
        await session.send(.hint)
        #expect(session.failure == .timeout)
        await session.send(.hint)
        await session.send(.question("还有其他方法吗"))
        #expect(session.turns.count == 2)
        #expect(await counter.count == 3)
    }

    @Test func distinctRepliesReachChatAndSurviveReentry() async throws {
        let id = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: id))
        let count = RequestCounter()
        let client = BailianClient { request in
            await count.record()
            let body = try JSONDecoder().decode(BailianClient.Request.self, from: request.httpBody ?? Data())
            let question = body.messages.last?.content
            let data: String
            if question == "还有其他方法吗" {
                #expect(body.messages.contains { $0.role == "assistant" && $0.content == "观察左右两边" })
                data = #"{"id":"fixture-b","model":"model-b","choices":[{"message":{"content":"可以先整理右边"}}],"usage":{"prompt_tokens":42,"completion_tokens":9,"total_tokens":51}}"#
            } else {
                data = #"{"id":"fixture-a","model":"model-a","choices":[{"message":{"content":"观察左右两边"}}],"usage":{"prompt_tokens":30,"completion_tokens":7,"total_tokens":37}}"#
            }
            return (Data(data.utf8), 200)
        }
        let connection = AIConnection(client: client, defaults: defaults, account: id)
        defer { try? connection.delete(); defaults.removePersistentDomain(forName: id) }
        try connection.save(key: UUID().uuidString, workspace: "", model: .standard)
        connection.authorizeText()
        let session = TutorSession(context: context(b01), arguments: [], connection: connection)
        #expect(!session.isMock)
        await session.send(.hint)
        await session.send(.question("还有其他方法吗"))
        session.cancel()
        await session.send(.hint)
        #expect(await count.count == 2)
        #expect(session.turns.map(\.reply) == ["观察左右两边", "可以先整理右边"])
        #expect(session.turns.map { $0.diagnostics?.responseID } == ["fixture-a", "fixture-b"])
        #expect(session.turns.last?.diagnostics?.model == "model-b")
        #expect(session.turns.last?.diagnostics?.usage?.prompt_tokens == 42)
        #expect(session.turns.last?.diagnostics?.usage?.completion_tokens == 9)
        #expect(Set(session.turns.map(\.id)).count == 2)
        #expect(Set(session.turns.compactMap { $0.diagnostics?.requestID }).count == 2)
        #expect(session.turns.allSatisfy { $0.versionID == session.context.versionID })
    }
}

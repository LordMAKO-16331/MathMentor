#if os(iOS)
import UIKit
import Testing
@testable import MathMentor

@MainActor
struct LearningPathTests {
    let good = ConfirmedProblem(question: "5(x-1)=3(2x-4)", steps: ["5x-5=6x-12","5x-6x=-12+5","-x=-7"], finalAnswer: "x=7")
    let wrong = ConfirmedProblem(question: "3(x+4)=19", steps: ["3x+4=19","3x=15"], finalAnswer: "x=5")
    func value(_ input: ConfirmedProblem, unclear: Set<Int> = [], tail: Bool = false) -> LearningVersion {
        LearningVersion(ConfirmedVersion(number: 1, problem: input, isMock: false),
                        MathValidator.validate(input, unclearSteps: unclear, unclearAnswer: tail))
    }
    @Test func independentEvidence() {
        let direct = value(ConfirmedProblem(question: "2x=8", finalAnswer: "x=5"))
        #expect(direct.excludedByLegacyRule && direct.reliableError)
        #expect(direct.bucket == .wrong)
        let mixed = value(ConfirmedProblem(question: "2(x+3)=14", steps: ["2x+3=14","2x=8"], finalAnswer: "x=4"))
        #expect(mixed.answerResult == .correct && mixed.reliableError)
        #expect(mixed.firstLine == 2)
        #expect(value(wrong, unclear: [1], tail: true).reliableError)
        #expect(value(wrong, unclear: [0,1]).reliableError)
        #expect(!value(good, unclear: [0]).reliableError)
        #expect(!value(good, tail: true).reliableError)
        var awaiting = value(wrong)
        awaiting.provisional = true
        #expect(!awaiting.reliableError)
        #expect(value(ConfirmedProblem(question: "x³=4")).bucket == .unsupported)
        #expect(value(ConfirmedProblem(question: "2x=8")).bucket == .blank)
        #expect(Skill.classify(value(wrong)).first == .expand)
        #expect(Skill.classify(value(good)).contains(.transpose))
        #expect(Skill.classify(value(ConfirmedProblem(question: "???"))).isEmpty)
    }

    @Test func validatedVariants() throws {
        for skill in Skill.allCases {
            for n in 2...40 {
                let p = try #require(skill.example(n))
                #expect(Skill.classify(value(p)).contains(skill))
                let event = PracticeEvent(id: UUID(), skill: skill, source: nil, retest: n > 20, input: p)
                #expect(event.valid && event.passed)
            }
        }
    }

    @Test func recordsAndStats() async throws {
        let store = LearningStore(root: URL.temporaryDirectory.appending(path: UUID().uuidString))
        defer { store.clear() }
        let fixtures = LearningStoreTests()
        let id = UUID()
        _ = try await fixtures.add(store, wrong, id: id)
        let row = try #require(store.record(id))
        #expect(row.archive == .automatic && row.skills.contains(.expand))
        store.mark(id, archive: .automatic, corrected: true)
        #expect(store.attempts.isEmpty)
        let p = try #require(Skill.expand.example(27))
        let event = PracticeEvent(id: UUID(), skill: .expand, source: row, retest: true, input: p)
        try store.submit(event)
        try store.submit(event)
        let ordinary = PracticeEvent(id: UUID(), skill: .integers, source: nil, retest: false,
                                     input: ConfirmedProblem(question: "3+4", finalAnswer: "6"))
        try store.submit(ordinary)
        let second = UUID()
        _ = try await fixtures.add(store, good, id: second)
        store.mark(second, archive: .manual)
        _ = try await fixtures.add(store, good, unclear: true)
        let restored = LearningStore(root: store.root)
        let summary = ProgressSummary(rows: restored.records, events: restored.attempts)
        #expect(summary.denominator == 2 && summary.count(.wrong) == 1 && summary.count(.review) == 1)
        #expect(summary.outstanding == 0)
        #expect(restored.attempts.count == 2)
        #expect(restored.record(id)?.retestIDs == [event.id])
        #expect(restored.attempts.first(where: { $0.retest })?.versionID == row.current.id)
        #expect(summary.recommended.contains(.integers))
        restored.delete(id)
        #expect(restored.attempts.map(\.id) == [ordinary.id])
        #expect(ProgressSummary(rows: restored.records, events: restored.attempts).mistakes.isEmpty)
        restored.clear()
        #expect(LearningStore(root: store.root).attempts.isEmpty)
    }

    @Test func regradeAndMigrate() async throws {
        let store = LearningStore(root: URL.temporaryDirectory.appending(path: UUID().uuidString))
        defer { store.clear() }
        let fixtures = LearningStoreTests()
        let id = UUID()
        let direct = ConfirmedProblem(question: good.question, finalAnswer: "x=1")
        _ = try await fixtures.add(store, direct, id: id)
        var legacy = try #require(store.record(id))
        #expect(legacy.archive == .automatic)
        legacy.archiveRule = nil
        legacy.archive = .none
        try JSONEncoder().encode(legacy).write(to: store.folder(id).appending(path: "record.json"))
        let upgraded = LearningStore(root: store.root)
        #expect(upgraded.archived.count == 1)
        upgraded.mark(id, archive: .none)
        #expect(LearningStore(root: store.root).archived.isEmpty)
        _ = try await fixtures.add(upgraded, good, id: id, number: 2)
        #expect(upgraded.archived.isEmpty && upgraded.record(id)?.current.bucket == .right)
        upgraded.mark(id, archive: .manual)
        _ = try await fixtures.add(upgraded, direct, id: id, number: 3)
        #expect(upgraded.record(id)?.archive == .automatic)
        _ = try await fixtures.add(upgraded, good, id: id, number: 4)
        #expect(upgraded.archived.isEmpty && upgraded.library.items["stars.work."+id.uuidString] != nil)
    }
}
#endif

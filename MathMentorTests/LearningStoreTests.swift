#if os(iOS)
import UIKit
import Testing
@testable import MathMentor

private final class FixtureLocator {}

@MainActor
struct LearningStoreTests {
    let good = ConfirmedProblem(question: "5(x-1)=3(2x-4)", steps: ["5x-5=6x-12","5x-6x=-12+5","-x=-7"], finalAnswer: "x=7")
    let bad = ConfirmedProblem(question: "3(x+4)=19", steps: ["3x+4=19","3x=15"], finalAnswer: "x=5")

    func add(_ store: LearningStore, _ problem: ConfirmedProblem, id: UUID = UUID(),
             number: Int = 1, unclear: Bool = false, mock: Bool = false) async throws -> ConfirmedVersion {
        let b02 = problem.question == bad.question
        let url = try #require(Bundle(for: FixtureLocator.self).url(forResource: b02 ? "B02_student_error" : "B01_source_2", withExtension: b02 ? "png" : "jpg"))
        let data = try Data(contentsOf: url)
        let image = try #require(UIImage(data: data)?.cgImage)
        let version = ConfirmedVersion(number: number, problem: problem, isMock: mock)
        store.save(id, version: version, report: MathValidator.validate(problem, unclearSteps: unclear ? [2] : []),
                   raw: [problem.question], original: .album(data), input: image)
        for _ in 0..<500 where store.saving { try await Task.sleep(for: .milliseconds(10)) }
        #expect(!store.saving)
        return version
    }

    @Test func restoreAndClassify() async throws {
        let store = LearningStore(root: URL.temporaryDirectory.appending(path: UUID().uuidString))
        defer { store.clear() }
        _ = try await add(store, good, mock: true)
        #expect(store.records.isEmpty)
        _ = try await add(store, good)
        _ = try await add(store, good, unclear: true)
        let version = try await add(store, bad)
        let restored = LearningStore(root: store.root)
        #expect(restored.records.count == 3)
        #expect(restored.archived.count == 1)
        let row = try #require(restored.records.first)
        #expect(row.current.id == version.id)
        #expect(row.current.firstLine == 2)
        #expect(row.current.cause == "ET03")
        #expect(restored.records.last?.current.answerResult == .correct)
        #expect(restored.records[1].current.process == .review)
        #expect(row.raw == [bad.question])
        for photo in Homework.Photo.allCases {
            #expect(UIImage(contentsOfFile: restored.photo(row.id, photo).path) != nil)
        }
        restored.mark(row.id, archive: .automatic, corrected: true)
        #expect(LearningStore(root: store.root).archived.first?.corrected == true)
        restored.mark(row.id, archive: .automatic)
        #expect(restored.archived.first?.corrected == false)
        restored.mark(row.id, archive: .none)
        #expect(restored.archived.isEmpty && restored.records.count == 3)
        restored.mark(row.id, archive: .manual)
        #expect(restored.archived.isEmpty && restored.library.items[LibraryItem.work(row).key] != nil)
        restored.delete(row.id)
        #expect(!FileManager.default.fileExists(atPath: restored.folder(row.id).path))
        #expect(LearningStore(root: store.root).records.count == 2)
    }

    @Test func versionAndDialogue() async throws {
        let store = LearningStore(root: URL.temporaryDirectory.appending(path: UUID().uuidString))
        defer { store.clear() }
        let id = UUID()
        let old = try await add(store, good, id: id)
        let turn = TutorTurn(versionID: old.id, action: .hint, reply: "第一版")
        store.append(turn, to: id)
        let current = try await add(store, good, id: id, number: 2)
        store.append(turn, to: id)
        _ = try await add(store, good, id: id)
        #expect(store.record(id)?.current.dialogue.isEmpty == true)
        store.append(TutorTurn(versionID: current.id, action: .question("为什么"), reply: "第二版"), to: id)
        let restored = LearningStore(root: store.root)
        #expect(restored.records.count == 1)
        #expect(restored.record(id)?.previous.first?.dialogue.first?.reply == "第一版")
        #expect(restored.record(id)?.current.dialogue.map(\.reply) == ["第二版"])
    }

    @Test func retryMissingPhotoAndClear() async throws {
        let fm = FileManager.default
        let parent = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: parent) }
        let marker = parent.appending(path: "unrelated")
        try Data().write(to: marker)
        let store = LearningStore(root: parent.appending(path: "learning"))
        try Data().write(to: store.root)
        let id = UUID()
        _ = try await add(store, good, id: id)
        #expect(store.failures.contains(id))
        try fm.removeItem(at: store.root)
        store.retry(id)
        for _ in 0..<500 where store.saving { try await Task.sleep(for: .milliseconds(10)) }
        #expect(store.bytes > 0)
        try fm.removeItem(at: store.photo(id, .original))
        #expect(LearningStore(root: store.root).record(id)?.current.question == good.question)
        store.clear()
        #expect(fm.fileExists(atPath: marker.path))
        #expect(store.records.isEmpty && store.bytes == 0)
    }
}
#endif

#if DEBUG
import Foundation
#if !LOCAL_TUTOR_CHECK
import Testing
import CoreGraphics
@testable import MathMentor
#endif

@MainActor
struct TutorTests {
    func session(_ problem: ConfirmedProblem) -> TutorSession {
        TutorSession(context: TutorContext(versionID: UUID(), problem: problem,
                                           report: MathValidator.validate(problem)),
                     arguments: ["-MathMentorTestMode"])
    }

    let b01 = ConfirmedProblem(question: "5(x-1)=3(2x-4)",
                               steps: ["5x-5=6x-12", "5x-6x=-12+5", "-x=-7"], finalAnswer: "x=7")
    let b02 = ConfirmedProblem(question: "3(x + 4) = 19",
                               steps: ["3x + 4 = 19", "3x = 15"], finalAnswer: "x = 5")

    #if !LOCAL_TUTOR_CHECK
    @Test func correctAndFirstError() async {
        for problem in [b01, b02] {
            let tutor = session(problem)
            await tutor.send(.hint)
            await tutor.send(.hint)
            #expect(tutor.turns.count == 1)
            #expect(tutor.turns.first?.reply.contains("x=7") == false)
            await tutor.send(.question("为什么要去括号？"))
            await tutor.send(.solution)
            #expect(tutor.turns.count == 3)
            if problem.question == b01.question {
                #expect(tutor.context.report.firstError == nil)
                #expect(tutor.turns.last?.reply.contains("x=7") == true)
            } else {
                #expect(tutor.context.report.firstError?.line == 2)
                #expect(tutor.context.report.firstError?.cause == .ET03)
                #expect(tutor.turns.last?.reply.contains("x=7/3") == true)
            }
            tutor.invalidate()
            await tutor.send(.hint)
            #expect(tutor.turns.isEmpty)
        }
    }

    #if os(iOS)
    @Test func editInvalidatesConversation() throws {
        let bitmap = try #require(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8,
                                            bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try #require(bitmap.makeImage())
        let review = ReviewSession(image: image)
        review.edit.question = "2x=8"
        review.edit.answer = "x=3"
        review.confirm()
        let first = try #require(review.confirmed)
        let oldReport = MathValidator.validate(first.problem)
        review.accept(oldReport, for: first.id)
        let old = try #require(review.tutor)
        review.edit.answer = "x=4"
        #expect(!old.active)
        #expect(review.tutor == nil)
        review.confirm()
        let next = try #require(review.confirmed)
        review.accept(oldReport, for: first.id)
        #expect(review.tutor == nil)
        review.accept(MathValidator.validate(next.problem), for: next.id)
        #expect(review.tutor?.context.versionID == next.id)
        #expect(review.tutor?.context.report.answer == .correct)
    }
    #endif

    @Test func safeguards() async {
        let unfinished = session(ConfirmedProblem(question: "2x=8", steps: ["x=4"]))
        #expect(unfinished.context.focus.contains("未完成"))
        let review = session(ConfirmedProblem(question: "x="))
        await review.send(.hint)
        #expect(review.context.reviewRequired)
        #expect(review.turns.first?.reply.contains("核对") == true)
        let normal = TutorSession(context: review.context, arguments: [], connection: AIConnection(account: UUID().uuidString))
        await normal.send(.hint)
        #expect(!normal.configured && normal.turns.isEmpty)
    }
    #endif
}
#endif

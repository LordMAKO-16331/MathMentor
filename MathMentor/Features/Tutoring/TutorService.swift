import Foundation
import Observation

enum GuidanceMode: String, Codable, CaseIterable {
    case parent = "家长指导", student = "学生辅导"
}

struct TutorContext {
    var mode: GuidanceMode = .parent
    var lesson: String? = nil
    let versionID: UUID
    let problem: ConfirmedProblem
    let report: MathValidator.Report

    var reviewRequired: Bool {
        if lesson != nil { return false }
        if FormulaText.ambiguousDivision(problem.question) { return true }
        let statuses = [report.answer, report.process] + report.transitions.map(\.verdict)
        return statuses.contains(.needsReview) || statuses.contains(.unsupported)
    }

    var focus: String {
        if reviewRequired { return "待复核 · 请先核对题干和书写内容" }
        let status = report.answer == .incomplete ? "未完成 · " : ""
        if let error = report.firstError {
            return status + "首错在第 \(error.line) 行"
        }
        if report.answer == .incorrect { return "答案有误 · 回到题干核对" }
        return status + (problem.steps.isEmpty ? "从题干入手" : "回顾已写步骤")
    }
}

enum TutorAction: Equatable {
    case hint, question(String), solution
}

struct TutorTurn: Identifiable {
    let id = UUID()
    var versionID: UUID?
    var diagnostics: BailianClient.Diagnostics?
    let action: TutorAction
    let reply: String
    var mode: GuidanceMode? = nil
}

@MainActor
protocol TutorService {
    func reply(to action: TutorAction, context: TutorContext, history: [TutorTurn], requestID: UUID) async throws -> BailianClient.Reply
}

@MainActor
struct LiveTutorService: TutorService {
    let connection: AIConnection

    func reply(to action: TutorAction, context: TutorContext, history: [TutorTurn], requestID: UUID) async throws -> BailianClient.Reply {
        guard connection.consent else { throw AIError.privacy }
        let messages = try TutorMessages.make(action, context: context, history: history)
        return try await connection.request(messages, limit: action == .solution ? 3200 : (context.mode == .parent ? 2200 : 1500), requestID: requestID)
    }
}

@MainActor @Observable
final class TutorSession {
    let context: TutorContext
    let connection: AIConnection
    let isMock: Bool
    private let service: any TutorService
    var onReply: ((TutorTurn) -> Void)?
    private var archive: [TutorTurn] = []
    private(set) var mode: GuidanceMode = .parent
    var turns: [TutorTurn] { archive.filter { $0.mode == mode } }
    func select(_ value: GuidanceMode) {
        guard !busy, mode != value else { return }
        mode = value
        failed = nil
        failure = nil
    }
    private(set) var active = true
    private(set) var pending: TutorAction?
    private(set) var failed: TutorAction?
    private(set) var failure: AIError?
    private var generation = UUID()
    private var work: Task<BailianClient.Reply, Error>?
    var busy: Bool { pending != nil }
    var displayStatus: String {
        let mode = isMock ? "Mock · 开发测试" : "Live · 阿里云百炼"
        if !configured { return "未配置 · 阿里云百炼" }
        if busy { return mode + " · 请求中" }
        if failure == .cancelled { return mode + " · 已取消" }
        if failure != nil { return mode + " · 请求失败" }
        return mode
    }

    var configured: Bool { isMock || connection.configured }

    init(context: TutorContext, arguments: [String] = ProcessInfo.processInfo.arguments,
         connection supplied: AIConnection? = nil) {
        let connection = supplied ?? AIConnection.shared
        self.context = context
        mode = context.mode
        self.connection = connection
        #if DEBUG
        if arguments.contains("-MathMentorTestMode") {
            isMock = true
            service = MockTutorService()
            return
        }
        #endif
        isMock = false
        service = LiveTutorService(connection: connection)
    }

    func cancel() {
        generation = UUID()
        work?.cancel()
        work = nil
        if let pending {
            failed = pending
            failure = .cancelled
        }
        pending = nil
    }

    func invalidate() {
        active = false
        cancel()
        archive.removeAll()
        failed = nil
        failure = nil
    }

    func send(_ action: TutorAction) async {
        guard active, configured, !busy, !Task.isCancelled, turns.isEmpty == (action == .hint) else { return }
        if case .question(let text) = action, text.allSatisfy(\.isWhitespace) { return }
        let id = UUID()
        generation = id
        pending = action
        failed = nil
        failure = nil
        var context = self.context
        context.mode = mode
        let job = Task { [service, context, turns] in
            try Task.checkCancellation()
            return try await service.reply(to: action, context: context, history: turns, requestID: id)
        }
        work = job
        defer {
            if generation == id { pending = nil; work = nil }
        }
        do {
            let reply = try await withTaskCancellationHandler {
                try await job.value
            } onCancel: { job.cancel() }
            guard active, generation == id, !Task.isCancelled else { return }
            guard isMock || reply.diagnostics?.requestID == id else { throw AIError.empty }
            let conflict = context.lesson == nil && reply.diagnostics?.finish != "length" &&
                FormulaText.conflicts(reply.text, question:context.problem.question)
            let content = conflict ? "这段讲解的结论与本地批改不一致，尚未可靠核实。请以批改页为准。" : reply.text
            archive.append(TutorTurn(versionID: context.versionID, diagnostics: reply.diagnostics,
                                   action: action, reply: content + (reply.diagnostics?.finish == "length" ? "\n【回复未完】" : ""), mode: mode))
            if !isMock, !conflict, let turn = turns.last { onReply?(turn) }
        } catch {
            guard active, generation == id else { return }
            failed = action
            failure = Task.isCancelled ? .cancelled : (error as? AIError ?? .service)
        }
    }
}

#if DEBUG
private struct MockTutorService: TutorService {
    func reply(to action: TutorAction, context: TutorContext, history: [TutorTurn], requestID: UUID) async throws -> BailianClient.Reply {
        BailianClient.Reply(text: simulate(action, context: context, history: history), diagnostics: nil)
    }

    private func simulate(_ action: TutorAction, context: TutorContext, history: [TutorTurn]) -> String {
        let problem = context.problem
        if context.reviewRequired {
            return "这部分还不能可靠判断。请对照原图核对符号和数字，修正转录后再批改。"
        }
        let lines = [problem.question] + problem.steps + [problem.finalAnswer].compactMap { $0 }
        if action == .solution {
            return MathValidator.demoExplanation(problem.question)
        }
        if case .question(let text) = action,
           ["其他方法", "别的方法", "另一种", "其他解法", "还有什么方法"].contains(where: text.contains) {
            return "模拟辅导目前支持核对已写步骤、去括号和乘积符号。你可以问当前这一步，或点「查看完整解析」。"
        }
        let first = history.isEmpty
        if let error = context.report.firstError {
            let pair = "第 \(error.line) 行「\(lines[error.line-1])」与上一行「\(lines[error.line-2])」"
            switch error.cause {
            case .ET03:
                return first ? "\(pair)相比，括号外的数需要乘里面的哪几项？"
                    : "用分配律 k(a+b)=ka+kb。把上一行的常数项单独乘以括号外的系数，再核对第 \(error.line) 行。"
            case .ET02:
                return first ? "\(pair)相比，乘积的符号应该怎样判断？"
                    : "同号相乘得正，异号相乘得负。先确定符号，再乘绝对值。"
            default:
                return first ? "\(pair)不等价。你在这一步做了什么运算？"
                    : "把这一步拆成两个小步骤，每次只做一种运算，检查是否保持等价。"
            }
        }
        if context.report.answer == .incorrect {
            return "把最终答案放回原题检验，能得到相同的结果吗？"
        }
        let previous = problem.steps.last ?? problem.question
        if context.report.answer == .incomplete {
            return first ? "你写到了「\(previous)」。下一步可以怎样继续？"
                : "从「\(previous)」继续，先合并同类项，再把结果写到答案栏。"
        }
        guard let step = problem.steps.first else {
            return first ? "从「\(problem.question)」到答案，你能写出中间一步吗？"
                : "尝试从原题开始，每行只写一次等价变形，再核对答案。"
        }
        if first { return "从「\(problem.question)」到「\(step)」，你用了什么运算规则？" }
        if case .question(let question) = action, question.contains("括号"), problem.question.contains("(") {
            return "看「\(step)」。去括号时，外面的因数要乘括号里的每一项，连同它的正负号。"
        }
        if problem.steps.count > 1, problem.question.contains("=") {
            return "比较「\(step)」和「\(problem.steps[1])」。移项相当于两边同时加或减同一个式子，你能找出它吗？"
        }
        return "对照「\(previous)」与答案，试着反向检查最后一次运算。"
    }
}
#endif

import Foundation
import Security
import Observation

nonisolated enum AIError: String, Error {
    case missing = "请先在 AI 服务设置中保存密钥。"
    case invalid = "请检查北京地域密钥、业务空间和模型访问权限。"
    case endpoint = "请填写北京地域业务空间 ID，使用公共地址可留空。"
    case storage = "无法访问钥匙串，请解锁设备后重试。"
    case offline = "网络不可用，连接网络后可重试。"
    case timeout = "请求超时，服务端可能已经处理。请稍后再试。"
    case quota = "免费额度已用完或账户额度不足，已停止调用。请到百炼控制台核查。"
    case limited = "请求过于频繁，请稍后再试。"
    case empty = "服务未返回有效回复内容。"
    case body = "服务未返回正文。"
    case truncated = "输出达到上限，没有收到可用内容。请分段重试。"
    case wrapper = "无法安全提取唯一的识别 JSON，请使用离线识别。"
    case schema = "回复字段不符合预期，请检查服务返回格式。"
    case noMath = "没有识别到题干，请检查选区。"
    case service = "服务暂时不可用，请检查模型和网络设置。"
    case busy = "已有请求正在进行。"
    case length = "本题或追问过长，请缩短后重试。"
    case privacy = "请只保留数学内容，移除个人信息或无关文字。"
    case review = "题目中有待核对的内容，请先返回批改结果修正。"
    case cancelled = "请求已取消。"
}

nonisolated enum AIModel: String, Codable, CaseIterable {
    case standard = "qwen3-vl-plus"
    case backup = "qwen3.7-plus"
}

nonisolated struct AIConfig: Codable {
    let model: AIModel
    let workspace: String
    let key: String
}

struct TutorKeychain {
    let account: String

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.mako.MathMentor.Bailian",
         kSecAttrAccount as String: account]
    }

    func read() throws -> AIConfig? {
        var request = query
        request[kSecReturnData as String] = true
        var item: CFTypeRef?
        let result = SecItemCopyMatching(request as CFDictionary, &item)
        if result == errSecItemNotFound { return nil }
        guard result == errSecSuccess, let data = item as? Data,
              let config = try? JSONDecoder().decode(AIConfig.self, from: data) else { throw AIError.storage }
        return config
    }

    func save(_ value: AIConfig) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: try JSONEncoder().encode(value),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw AIError.storage }
    }

    func remove() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw AIError.storage }
    }
}

@Observable @MainActor
final class AIConnection {
    static let shared: AIConnection = {
        #if DEBUG
        if CommandLine.arguments.contains("-IsolatedHistory") || NSClassFromString("XCTestCase") != nil {
            let name = "test." + UUID().uuidString
            return AIConnection(client: BailianClient { _ in throw AIError.offline },
                                defaults: UserDefaults(suiteName: name)!, account: name)
        }
        #endif
        return AIConnection()
    }()
    private(set) var model = AIModel.standard
    private(set) var workspace = ""
    private(set) var configured = false
    private(set) var busy = false
    private(set) var status = "尚未配置"
    private(set) var tested = false
    private(set) var probe: BailianClient.Reply?
    private(set) var usage = ""
    private let store: TutorKeychain
    private let client: BailianClient
    private let defaults: UserDefaults
    private var quotaFlag: String { "ai.exhausted." + model.rawValue }
    private(set) var exhausted = false
    private(set) var consent = false
    private(set) var imageConsent = false
    private(set) var imageDecisionMade = false
    private enum Purpose { case image, text, probe }
    private var activePurpose: Purpose?
    private var operation: Task<BailianClient.Reply, Error>?


    init(client: BailianClient = BailianClient(), defaults: UserDefaults = .standard, account: String = "beijing") {
        self.store = TutorKeychain(account: account)
        self.client = client
        self.defaults = defaults
        consent = defaults.bool(forKey: "ai.textConsent.v1")
        imageConsent = defaults.bool(forKey: "ai.cropConsent.v1")
        imageDecisionMade = defaults.object(forKey: "ai.cropConsent.v1") != nil
        usage = defaults.string(forKey: "ai.usage") ?? ""
        do {
            if let config = try store.read() {
                configured = true
                model = config.model
                workspace = config.workspace
                exhausted = defaults.bool(forKey: quotaFlag)
                status = exhausted ? AIError.quota.rawValue : "已保存，尚未测试"
            }
        } catch { status = AIError.storage.rawValue }
    }

    func setImageConsent(_ allowed: Bool) {
        imageDecisionMade = true
        imageConsent = allowed
        defaults.set(allowed, forKey: "ai.cropConsent.v1")
        if !allowed && activePurpose == .image { operation?.cancel() }
    }

    func authorizeText() { setTextConsent(true) }
    func setTextConsent(_ allowed: Bool) {
        consent = allowed
        defaults.set(allowed, forKey: "ai.textConsent.v1")
        if !allowed && activePurpose == .text { operation?.cancel() }
    }

    func save(key: String, workspace: String, model: AIModel) throws {
        guard !busy else { throw AIError.busy }
        let saved = try store.read()
        let secret = key.isEmpty ? saved?.key ?? "" : key.trimmingCharacters(in: .whitespacesAndNewlines)
        let config = AIConfig(model: model, workspace: workspace.trimmingCharacters(in: .whitespacesAndNewlines), key: secret)
        _ = try config.url()
        guard !secret.isEmpty else { throw AIError.missing }
        guard secret.utf8.allSatisfy({ (33...126).contains($0) }) else { throw AIError.invalid }
        try store.save(config)
        self.model = config.model
        self.workspace = config.workspace
        configured = true
        tested = false
        probe = nil
        exhausted = defaults.bool(forKey: quotaFlag)
        status = exhausted ? AIError.quota.rawValue : "已保存，尚未测试"
    }

    func delete() throws {
        guard !busy else { throw AIError.busy }
        try store.remove()
        configured = false
        tested = false
        probe = nil
        workspace = ""
        model = .standard
        setImageConsent(false)
        setTextConsent(false)
        status = "已删除密钥"
    }

    func test() async {
        guard !tested, !busy else { return }
        tested = true
        do {
            probe = try await perform([ChatMessage(role: "user", content: "只回复 OK")], limit: 8, requestID: UUID(), png: nil, purpose: .probe)
        } catch {
            let failure = error as? AIError ?? .service
            status = failure.rawValue
            if [.offline, .timeout, .cancelled, .service, .limited].contains(failure) {
                tested = false
                probe = nil
            }
        }
    }

    func request(_ messages: [ChatMessage], limit: Int, requestID: UUID = UUID(), png: Data? = nil) async throws -> BailianClient.Reply {
        try await perform(messages, limit: limit, requestID: requestID, png: png, purpose: png == nil ? .text : .image)
    }

    private func recordUsage(_ answer:BailianClient.Reply) {
        if let counts = answer.usage, (0...1_000_000).contains(counts.total_tokens) {
            let total = defaults.integer(forKey: "ai.tokens") + counts.total_tokens
            defaults.set(total, forKey: "ai.tokens")
            usage = "最近一次 \(answer.diagnostics?.model ?? "模型未返回") · 输入 \(counts.prompt_tokens)，输出 \(counts.completion_tokens) · 累计 \(total) Token"
            defaults.set(usage, forKey: "ai.usage")
        }
    }

    private func perform(_ messages: [ChatMessage], limit: Int, requestID: UUID, png: Data?,
                         purpose: Purpose) async throws -> BailianClient.Reply {
        try Task.checkCancellation()
        guard purpose != .text || consent, purpose != .image || imageConsent else { throw AIError.privacy }
        guard !busy else { throw AIError.busy }
        guard !exhausted else { throw AIError.quota }
        guard let config = try store.read() else { throw AIError.missing }
        busy = true
        activePurpose = purpose
        let task = Task { [client] in
            try await client.complete(config, messages: messages, limit: limit, requestID: requestID, png: png)
        }
        operation = task
        defer { busy = false; operation = nil; activePurpose = nil }
        do {
            let answer = try await withTaskCancellationHandler {
                try await task.value
            } onCancel: { task.cancel() }
            guard !task.isCancelled, !Task.isCancelled else { throw AIError.cancelled }
            recordUsage(answer)
            status = "已连接"
            return answer
        } catch {
            if let partial = error as? TranscriptFailure, !Task.isCancelled, !task.isCancelled {
                recordUsage(partial.reply)
                status = partial.reason.rawValue
                throw partial
            }
            let failure = (Task.isCancelled || task.isCancelled) ? AIError.cancelled : (error as? AIError ?? .service)
            if failure == .quota {
                exhausted = true
                defaults.set(true, forKey: quotaFlag)
            }
            status = failure.rawValue
            throw failure
        }
    }
}

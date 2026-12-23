import Foundation

extension AIConfig {
    nonisolated func url() throws -> URL {
        guard workspace.isEmpty || workspace.range(of: #"^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$"#,
                                                   options: .regularExpression) != nil else { throw AIError.endpoint }
        let host = workspace.isEmpty ? "dashscope.aliyuncs.com" : "\(workspace).cn-beijing.maas.aliyuncs.com"
        guard let url = URL(string: "https://\(host)/compatible-mode/v1/chat/completions") else { throw AIError.endpoint }
        return url
    }
}

private final class RejectRedirect: NSObject, URLSessionTaskDelegate {
    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
                                willPerformHTTPRedirection response: HTTPURLResponse,
                                newRequest request: URLRequest,
                                completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

nonisolated struct BailianClient: Sendable {
    struct Request: Codable {
        let model: String
        let messages: [ChatMessage]
        let max_tokens: Int
        let enable_thinking: Bool
        let stream: Bool
    }

    private struct VisionRequest: Encodable {
        struct Part: Encodable {
            let type: String
            var image_url: [String:String]?
            var text: String?
        }
        struct Message: Encodable {
            let role = "user"
            let content: [Part]
        }
        let model: String
        let messages: [Message]
        let enable_thinking = false
        let stream = false
        let max_tokens = 2400
        let response_format = ["type":"json_object"]
    }

    struct Usage: Codable {
        let prompt_tokens: Int
        let completion_tokens: Int
        let total_tokens: Int
    }

    struct Diagnostics {
        let requestID: UUID
        let responseID: String?
        let model: String?
        let usage: Usage?
        let started: Date
        let elapsed: TimeInterval
        var finish: String? = nil
    }

    struct Reply {
        let text: String
        let diagnostics: Diagnostics?
        var usage: Usage? { diagnostics?.usage }
    }

    private struct Response: Decodable {
        struct Choice: Decodable {
            let finish_reason: String?
            struct Message: Decodable {
                let content: String?
                struct Part: Decodable { let text: String }
                enum Key: CodingKey { case content }
                init(from decoder: Decoder) throws {
                    let box = try decoder.container(keyedBy: Key.self)
                    if let parts = try? box.decode([Part].self, forKey:.content) {
                        content = parts.map(\.text).joined()
                    } else { content = try box.decodeIfPresent(String.self, forKey:.content) }
                }
            }
            let message: Message?
        }
        let id: String?
        let model: String?
        let choices: [Choice]
        let usage: Usage?
    }

    typealias Transport = @Sendable (URLRequest) async throws -> (Data, Int)
    private let transport: Transport

    init(transport: @escaping Transport) { self.transport = transport }

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 120
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        let session = URLSession(configuration: config)
        transport = { request in
            let (data, response) = try await session.data(for: request, delegate: RejectRedirect())
            guard let http = response as? HTTPURLResponse else { throw AIError.service }
            return (data, http.statusCode)
        }
    }

    func complete(_ config: AIConfig, messages: [ChatMessage], limit: Int, requestID: UUID = UUID(), png: Data? = nil) async throws -> Reply {
        try Task.checkCancellation()
        var request = URLRequest(url: try config.url(), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: png != nil ? 85 : (limit > 2000 ? 75 : 50))
        request.httpMethod = "POST"
        request.setValue("Bearer " + config.key, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("MathMentor", forHTTPHeaderField: "User-Agent")
        if let png {
            guard !png.isEmpty, png.count <= 7_000_000, let prompt = messages.first?.content else { throw AIError.length }
            let parts: [VisionRequest.Part] = [
                .init(type: "image_url", image_url: ["url":(png.starts(with:[0xff,0xd8]) ? "data:image/jpeg;base64," : "data:image/png;base64,") + png.base64EncodedString()]),
                .init(type: "text", text: prompt)
            ]
            request.httpBody = try JSONEncoder().encode(VisionRequest(model: config.model.rawValue, messages: [.init(content: parts)]))
        } else {
        request.httpBody = try JSONEncoder().encode(Request(model: config.model.rawValue, messages: messages,
                                                            max_tokens: min(limit, 3200), enable_thinking: false, stream: false))
        }
        let started = Date()
        let clock = ProcessInfo.processInfo.systemUptime
        let data: Data
        let status: Int
        do {
            (data, status) = try await transport(request)
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw AIError.cancelled
            case .timedOut: throw AIError.timeout
            case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .networkConnectionLost, .dnsLookupFailed:
                throw AIError.offline
            default: throw AIError.service
            }
        }
        guard (200..<300).contains(status) else {
            let detail = String(decoding: data.prefix(4096), as: UTF8.self).lowercased()
            if status == 402 || ["freequota", "free tier", "freetier", "free quota", "allocationquota",
                                  "arrearage", "insufficient_quota", "余额不足", "免费额度"].contains(where: detail.contains) {
                throw AIError.quota
            }
            if status == 429 { throw AIError.limited }
            if status == 401 || status == 403 { throw AIError.invalid }
            throw AIError.service
        }
        try Task.checkCancellation()
        guard data.contains(where: { ![9,10,13,32].contains($0) }) else { throw AIError.body }
        if let object = try? JSONSerialization.jsonObject(with:data) as? [String:Any], object["error"] != nil { throw AIError.service }
        guard let response = try? JSONDecoder().decode(Response.self, from:data),
              let choice = response.choices.first else { throw AIError.schema }
        let diagnostics = Diagnostics(requestID: requestID, responseID: response.id, model: response.model,
                                      usage: response.usage, started: started,
                                      elapsed: ProcessInfo.processInfo.systemUptime - clock, finish: choice.finish_reason)
        if choice.finish_reason == "length" {
            if let fragment = choice.message?.content?.trimmingCharacters(in:.whitespacesAndNewlines), !fragment.isEmpty {
                if png == nil { return Reply(text:fragment,diagnostics:diagnostics) }
                throw TranscriptFailure(reason:.truncated,reply:.init(text:fragment,diagnostics:diagnostics))
            }
            throw AIError.truncated
        }
        if let reason = choice.finish_reason, reason != "stop" { throw AIError.service }
        guard choice.message != nil else { throw AIError.schema }
        guard let text = choice.message?.content?.trimmingCharacters(in:.whitespacesAndNewlines),
              !text.isEmpty else { throw AIError.empty }
        return Reply(text: text, diagnostics: diagnostics)
    }
}

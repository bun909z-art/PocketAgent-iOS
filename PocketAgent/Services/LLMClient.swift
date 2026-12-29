import Foundation

enum LLMClientError: LocalizedError, Sendable {
    case invalidBaseURL(String)
    case missingAPIKey(String)
    case httpError(statusCode: Int, message: String)
    case serverError(statusCode: Int, message: String)
    case decodingError(String)

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL(let url):
            return "Invalid endpoint URL: \(url)"
        case .missingAPIKey(let channel):
            return "Missing API key for channel \"\(channel)\". Add it in Model Channels."
        case .httpError(let code, let message):
            return "HTTP \(code): \(message)"
        case .serverError(_, let message):
            return message
        case .decodingError(let details):
            return "Response parsing failed: \(details)"
        }
    }
}

struct LLMRequestConfig: Sendable {
    let channel: ModelChannel
    let apiKey: String
    let model: String
    let systemPrompt: String
    let messages: [ChatMessage]
    let temperature: Double
    let maxTokens: Int
    let reasoningEffort: ReasoningEffort
}

struct ChannelTestResult: Sendable {
    let success: Bool
    let latencyMs: Int
    let message: String
    let discoveredModels: [String]
}

/// Stateless async HTTP streaming client supporting OpenAI-compatible and Anthropic APIs.
final class LLMClient: Sendable {
    static let shared = LLMClient()

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    /// Streams normalized `StreamEvent` items for a chat completion turn.
    func streamChat(config: LLMRequestConfig) -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    if config.channel.preset.requiresAPIKey && config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        throw LLMClientError.missingAPIKey(config.channel.name)
                    }

                    let request = try buildChatRequest(config: config)
                    let (bytes, response) = try await session.bytes(for: request)

                    guard let httpResponse = response as? HTTPURLResponse else {
                        throw LLMClientError.decodingError("Expected HTTP response")
                    }

                    if !(200...299).contains(httpResponse.statusCode) {
                        var errorBody = ""
                        for try await line in bytes.lines {
                            errorBody += line
                            if errorBody.count > 2048 { break }
                        }
                        let friendly = Self.extractErrorMessage(from: errorBody) ?? HTTPURLResponse.localizedString(forStatusCode: httpResponse.statusCode)
                        throw LLMClientError.httpError(statusCode: httpResponse.statusCode, message: friendly)
                    }

                    switch config.channel.protocolType {
                    case .openAICompatible:
                        var parser = OpenAISSEParser()
                        for try await line in bytes.lines {
                            try Task.checkCancellation()
                            let events = try parser.parseLine(line)
                            for event in events {
                                continuation.yield(event)
                            }
                        }
                        for event in parser.finish() {
                            continuation.yield(event)
                        }

                    case .anthropic:
                        var parser = AnthropicSSEParser()
                        for try await line in bytes.lines {
                            try Task.checkCancellation()
                            let events = try parser.parseLine(line)
                            for event in events {
                                continuation.yield(event)
                            }
                        }
                    }

                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    /// Verifies channel reachability and optionally discovers available model IDs.
    func testChannel(_ channel: ModelChannel, apiKey: String) async -> ChannelTestResult {
        let start = Date()
        do {
            if channel.preset.requiresAPIKey && apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return ChannelTestResult(
                    success: false,
                    latencyMs: 0,
                    message: LLMClientError.missingAPIKey(channel.name).localizedDescription,
                    discoveredModels: []
                )
            }

            let models = try await fetchModels(channel: channel, apiKey: apiKey)
            let latency = Int(Date().timeIntervalSince(start) * 1000)
            let summary = models.isEmpty
                ? "Connected (\(latency) ms)"
                : "Connected (\(latency) ms) • \(models.count) models"
            return ChannelTestResult(success: true, latencyMs: latency, message: summary, discoveredModels: models)
        } catch {
            let latency = Int(Date().timeIntervalSince(start) * 1000)
            return ChannelTestResult(
                success: false,
                latencyMs: latency,
                message: error.localizedDescription,
                discoveredModels: []
            )
        }
    }

    /// Fetches `/models` from OpenAI-compatible or Anthropic endpoints.
    func fetchModels(channel: ModelChannel, apiKey: String) async throws -> [String] {
        let base = channel.normalizedBaseURL
        guard let url = URL(string: "\(base)/models") else {
            throw LLMClientError.invalidBaseURL(base)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        applyAuthHeaders(to: &request, channel: channel, apiKey: apiKey)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw LLMClientError.decodingError("Invalid HTTP response")
        }

        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            let msg = Self.extractErrorMessage(from: body) ?? HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
            throw LLMClientError.httpError(statusCode: http.statusCode, message: msg)
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = json["data"] as? [[String: Any]] else {
            return []
        }

        let ids = items.compactMap { $0["id"] as? String }.sorted()
        return ids
    }

    // MARK: - Request Builders

    func buildChatRequest(config: LLMRequestConfig) throws -> URLRequest {
        let base = config.channel.normalizedBaseURL
        let endpointPath: String
        switch config.channel.protocolType {
        case .openAICompatible:
            endpointPath = base.hasSuffix("/chat/completions") ? base : "\(base)/chat/completions"
        case .anthropic:
            endpointPath = base.hasSuffix("/messages") ? base : "\(base)/messages"
        }

        guard let url = URL(string: endpointPath) else {
            throw LLMClientError.invalidBaseURL(endpointPath)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        applyAuthHeaders(to: &request, channel: config.channel, apiKey: config.apiKey)

        let bodyObject: [String: Any]
        switch config.channel.protocolType {
        case .openAICompatible:
            bodyObject = buildOpenAIBody(config: config)
        case .anthropic:
            bodyObject = buildAnthropicBody(config: config)
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: bodyObject)
        return request
    }

    private func applyAuthHeaders(to request: inout URLRequest, channel: ModelChannel, apiKey: String) {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        switch channel.protocolType {
        case .openAICompatible:
            if !trimmedKey.isEmpty {
                request.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")
            }
            if channel.preset == .openrouter {
                request.setValue("https://pocketagent.local", forHTTPHeaderField: "HTTP-Referer")
                request.setValue("PocketAgent iOS", forHTTPHeaderField: "X-Title")
            }
        case .anthropic:
            if !trimmedKey.isEmpty {
                request.setValue(trimmedKey, forHTTPHeaderField: "x-api-key")
            }
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        }

        for (headerKey, headerValue) in channel.customHeaders where !headerKey.isEmpty {
            request.setValue(headerValue, forHTTPHeaderField: headerKey)
        }
    }

    private func buildOpenAIBody(config: LLMRequestConfig) -> [String: Any] {
        var payloadMessages: [[String: String]] = []

        let trimmedSystem = config.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSystem.isEmpty {
            payloadMessages.append(["role": "system", "content": trimmedSystem])
        }

        for msg in config.messages where !msg.isError {
            let trimmed = msg.content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            payloadMessages.append([
                "role": msg.role.rawValue,
                "content": msg.content
            ])
        }

        var body: [String: Any] = [
            "model": config.model,
            "messages": payloadMessages,
            "stream": true
        ]

        let loweredModel = config.model.lowercased()
        let isOpenAIReasoningModel = loweredModel.hasPrefix("o1") || loweredModel.hasPrefix("o3") || loweredModel.hasPrefix("o4")
        let isDeepSeekReasoner = loweredModel.contains("deepseek-reasoner")

        if isOpenAIReasoningModel {
            body["max_completion_tokens"] = config.maxTokens
            if config.reasoningEffort != .off {
                body["reasoning_effort"] = config.reasoningEffort.rawValue
            }
        } else {
            body["max_tokens"] = config.maxTokens
            if !isDeepSeekReasoner {
                body["temperature"] = config.temperature
            }
        }

        return body
    }

    private func buildAnthropicBody(config: LLMRequestConfig) -> [String: Any] {
        var payloadMessages: [[String: Any]] = []
        for msg in config.messages where !msg.isError && msg.role != .system {
            let trimmed = msg.content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            payloadMessages.append([
                "role": msg.role.rawValue,
                "content": msg.content
            ])
        }

        var body: [String: Any] = [
            "model": config.model,
            "messages": payloadMessages,
            "stream": true
        ]

        let trimmedSystem = config.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSystem.isEmpty {
            body["system"] = trimmedSystem
        }

        let supportsThinking = config.model.lowercased().contains("claude-3-7")
            || config.model.lowercased().contains("claude-sonnet-4")
            || config.model.lowercased().contains("claude-opus-4")

        if supportsThinking, let budget = config.reasoningEffort.anthropicBudgetTokens {
            let effectiveMaxTokens = max(config.maxTokens, budget + 2048)
            body["max_tokens"] = effectiveMaxTokens
            body["thinking"] = [
                "type": "enabled",
                "budget_tokens": budget
            ]
        } else {
            body["max_tokens"] = config.maxTokens
            body["temperature"] = config.temperature
        }

        return body
    }

    static func extractErrorMessage(from body: String) -> String? {
        guard let data = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : String(trimmed.prefix(240))
        }
        if let err = json["error"] as? [String: Any], let message = err["message"] as? String {
            return message
        }
        if let message = json["message"] as? String {
            return message
        }
        return nil
    }
}

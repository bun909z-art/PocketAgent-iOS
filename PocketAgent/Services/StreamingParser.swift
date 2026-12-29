import Foundation

/// Normalized streaming events emitted by both OpenAI-compatible and Anthropic SSE parsers.
enum StreamEvent: Equatable, Sendable {
    case reasoningDelta(String)
    case contentDelta(String)
    case usage(promptTokens: Int?, completionTokens: Int?)
    case done
}

/// Splits inline `<think>...</think>` blocks across arbitrary streaming chunk boundaries.
/// Used as a fallback when OpenAI-compatible providers (like Ollama or OpenRouter)
/// embed reasoning tags inside `delta.content`.
struct ThinkTagSplitter: Sendable {
    private let openTag = "<think>"
    private let closeTag = "</think>"
    private var insideThink = false
    private var buffer = ""

    mutating func push(_ chunk: String) -> [StreamEvent] {
        guard !chunk.isEmpty else { return [] }
        buffer += chunk
        var events: [StreamEvent] = []

        while !buffer.isEmpty {
            if insideThink {
                if let range = buffer.range(of: closeTag) {
                    let thought = String(buffer[..<range.lowerBound])
                    if !thought.isEmpty {
                        events.append(.reasoningDelta(thought))
                    }
                    buffer.removeSubrange(..<range.upperBound)
                    insideThink = false
                } else {
                    let safeCount = safeFlushCount(for: buffer, matchingTag: closeTag)
                    if safeCount > 0 {
                        let splitIndex = buffer.index(buffer.startIndex, offsetBy: safeCount)
                        let thought = String(buffer[..<splitIndex])
                        events.append(.reasoningDelta(thought))
                        buffer.removeSubrange(..<splitIndex)
                    }
                    break
                }
            } else {
                if let range = buffer.range(of: openTag) {
                    let text = String(buffer[..<range.lowerBound])
                    if !text.isEmpty {
                        events.append(.contentDelta(text))
                    }
                    buffer.removeSubrange(..<range.upperBound)
                    insideThink = true
                } else {
                    let safeCount = safeFlushCount(for: buffer, matchingTag: openTag)
                    if safeCount > 0 {
                        let splitIndex = buffer.index(buffer.startIndex, offsetBy: safeCount)
                        let text = String(buffer[..<splitIndex])
                        events.append(.contentDelta(text))
                        buffer.removeSubrange(..<splitIndex)
                    }
                    break
                }
            }
        }

        return events
    }

    mutating func flush() -> [StreamEvent] {
        guard !buffer.isEmpty else { return [] }
        let remaining = buffer
        buffer = ""
        return [insideThink ? .reasoningDelta(remaining) : .contentDelta(remaining)]
    }

    /// Returns how many leading characters of `text` cannot possibly be a prefix of `tag`.
    private func safeFlushCount(for text: String, matchingTag tag: String) -> Int {
        let maxTail = min(text.count, tag.count - 1)
        if maxTail <= 0 { return text.count }
        for suffixLen in stride(from: maxTail, through: 1, by: -1) {
            if text.hasSuffix(String(tag.prefix(suffixLen))) {
                return text.count - suffixLen
            }
        }
        return text.count
    }
}

/// Parses SSE lines from OpenAI-compatible `/chat/completions` streams
/// (DeepSeek, OpenAI, Gemini OpenAI-compat, OpenRouter, Ollama).
struct OpenAISSEParser: Sendable {
    private var thinkSplitter = ThinkTagSplitter()

    mutating func parseLine(_ rawLine: String) throws -> [StreamEvent] {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard line.hasPrefix("data:") else { return [] }

        let payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
        if payload.isEmpty { return [] }
        if payload == "[DONE]" {
            var events = thinkSplitter.flush()
            events.append(.done)
            return events
        }

        guard let data = payload.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }

        if let errorObj = json["error"] as? [String: Any],
           let message = errorObj["message"] as? String {
            throw LLMClientError.serverError(statusCode: 200, message: message)
        }

        var events: [StreamEvent] = []

        if let choices = json["choices"] as? [[String: Any]], let first = choices.first {
            if let delta = first["delta"] as? [String: Any] {
                if let reasoning = delta["reasoning_content"] as? String, !reasoning.isEmpty {
                    events.append(.reasoningDelta(reasoning))
                } else if let reasoning = delta["reasoning"] as? String, !reasoning.isEmpty {
                    events.append(.reasoningDelta(reasoning))
                }

                if let content = delta["content"] as? String, !content.isEmpty {
                    events.append(contentsOf: thinkSplitter.push(content))
                }
            }
        }

        if let usage = json["usage"] as? [String: Any] {
            let prompt = usage["prompt_tokens"] as? Int
            let completion = usage["completion_tokens"] as? Int
            if prompt != nil || completion != nil {
                events.append(.usage(promptTokens: prompt, completionTokens: completion))
            }
        }

        return events
    }

    mutating func finish() -> [StreamEvent] {
        thinkSplitter.flush()
    }
}

/// Parses SSE lines from Anthropic `/v1/messages` streams including Extended Thinking deltas.
struct AnthropicSSEParser: Sendable {
    private var promptTokens: Int?

    mutating func parseLine(_ rawLine: String) throws -> [StreamEvent] {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard line.hasPrefix("data:") else { return [] }

        let payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
        guard !payload.isEmpty,
              let data = payload.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let eventType = json["type"] as? String else {
            return []
        }

        switch eventType {
        case "message_start":
            if let message = json["message"] as? [String: Any],
               let usage = message["usage"] as? [String: Any],
               let inputTokens = usage["input_tokens"] as? Int {
                promptTokens = inputTokens
                return [.usage(promptTokens: inputTokens, completionTokens: nil)]
            }
            return []

        case "content_block_delta":
            guard let delta = json["delta"] as? [String: Any],
                  let deltaType = delta["type"] as? String else {
                return []
            }
            if deltaType == "thinking_delta", let thinking = delta["thinking"] as? String, !thinking.isEmpty {
                return [.reasoningDelta(thinking)]
            }
            if deltaType == "text_delta", let text = delta["text"] as? String, !text.isEmpty {
                return [.contentDelta(text)]
            }
            return []

        case "message_delta":
            if let usage = json["usage"] as? [String: Any],
               let outputTokens = usage["output_tokens"] as? Int {
                return [.usage(promptTokens: promptTokens, completionTokens: outputTokens)]
            }
            return []

        case "message_stop":
            return [.done]

        case "error":
            let message = (json["error"] as? [String: Any])?["message"] as? String ?? "Anthropic stream error"
            throw LLMClientError.serverError(statusCode: 200, message: message)

        default:
            return []
        }
    }
}

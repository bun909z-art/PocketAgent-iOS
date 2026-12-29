import Foundation

enum MessageRole: String, Codable, Sendable {
    case system
    case user
    case assistant
}

/// Optional execution metadata attached to an assistant turn.
struct MessageMetrics: Codable, Hashable, Sendable {
    var modelName: String
    var channelName: String
    var agentName: String
    var durationSeconds: Double
    var thinkingDurationSeconds: Double?
    var promptTokens: Int?
    var completionTokens: Int?
}

struct ChatMessage: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var role: MessageRole
    var content: String
    var reasoning: String
    var createdAt: Date
    var isStreaming: Bool
    var isError: Bool
    var metrics: MessageMetrics?

    init(
        id: UUID = UUID(),
        role: MessageRole,
        content: String,
        reasoning: String = "",
        createdAt: Date = Date(),
        isStreaming: Bool = false,
        isError: Bool = false,
        metrics: MessageMetrics? = nil
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.reasoning = reasoning
        self.createdAt = createdAt
        self.isStreaming = isStreaming
        self.isError = isError
        self.metrics = metrics
    }
}

struct ChatSession: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var title: String
    var agentID: UUID
    var channelID: UUID?
    var modelOverride: String?
    var messages: [ChatMessage]
    var isPinned: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String = "",
        agentID: UUID,
        channelID: UUID? = nil,
        modelOverride: String? = nil,
        messages: [ChatMessage] = [],
        isPinned: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.agentID = agentID
        self.channelID = channelID
        self.modelOverride = modelOverride
        self.messages = messages
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var previewText: String {
        if let last = messages.last(where: { !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return last.content.replacingOccurrences(of: "\n", with: " ")
        }
        return ""
    }

    func exportAsMarkdown(agentName: String) -> String {
        var lines: [String] = []
        let heading = title.isEmpty ? "PocketAgent Session" : title
        lines.append("# \(heading)")
        lines.append("")
        lines.append("- Agent: \(agentName)")
        lines.append("- Updated: \(ISO8601DateFormatter().string(from: updatedAt))")
        lines.append("")
        lines.append("---")
        lines.append("")
        for message in messages {
            let speaker: String
            switch message.role {
            case .user: speaker = "User"
            case .assistant: speaker = message.metrics?.agentName ?? agentName
            case .system: speaker = "System"
            }
            lines.append("### \(speaker)")
            lines.append("")
            if !message.reasoning.isEmpty {
                lines.append("<details><summary>Reasoning</summary>")
                lines.append("")
                lines.append(message.reasoning)
                lines.append("")
                lines.append("</details>")
                lines.append("")
            }
            lines.append(message.content)
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }
}

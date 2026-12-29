import Foundation
import SwiftUI

/// Reasoning effort preference for models that support extended thinking or reasoning.
enum ReasoningEffort: String, Codable, CaseIterable, Identifiable, Sendable {
    case off
    case low
    case medium
    case high

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .off: return "Off"
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }

    var anthropicBudgetTokens: Int? {
        switch self {
        case .off: return nil
        case .low: return 2048
        case .medium: return 8192
        case .high: return 16384
        }
    }
}

/// Configurable AI Agent persona that binds a system prompt and parameters
/// to any shared Model Channel.
struct AgentProfile: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var shortBadge: String
    var tagline: String
    var iconName: String
    var accentHex: String
    var systemPrompt: String
    /// Optional preferred channel; when nil, uses the globally active channel.
    var preferredChannelID: UUID?
    /// Optional preferred model override on the selected channel.
    var preferredModel: String?
    var temperature: Double
    var maxTokens: Int
    var reasoningEffort: ReasoningEffort
    var isBuiltIn: Bool

    init(
        id: UUID = UUID(),
        name: String,
        shortBadge: String,
        tagline: String,
        iconName: String,
        accentHex: String,
        systemPrompt: String,
        preferredChannelID: UUID? = nil,
        preferredModel: String? = nil,
        temperature: Double = 0.7,
        maxTokens: Int = 4096,
        reasoningEffort: ReasoningEffort = .medium,
        isBuiltIn: Bool = false
    ) {
        self.id = id
        self.name = name
        self.shortBadge = shortBadge
        self.tagline = tagline
        self.iconName = iconName
        self.accentHex = accentHex
        self.systemPrompt = systemPrompt
        self.preferredChannelID = preferredChannelID
        self.preferredModel = preferredModel
        self.temperature = temperature
        self.maxTokens = maxTokens
        self.reasoningEffort = reasoningEffort
        self.isBuiltIn = isBuiltIn
    }

    var accentColor: Color {
        Color(hexString: accentHex)
    }

    static func defaultAgents() -> [AgentProfile] {
        [
            AgentProfile(
                name: "DeepSeek Harness",
                shortBadge: "DSH",
                tagline: "Coding, architecture & deep reasoning",
                iconName: "terminal.fill",
                accentHex: "#2563EB",
                systemPrompt: """
                You are an expert software engineering and reasoning agent running in PocketAgent on iOS.
                Give concise, technically rigorous answers with clean, runnable code blocks.
                When debugging or designing systems, state root causes, trade-offs, and concrete steps clearly.
                Match the user's language automatically.
                """,
                temperature: 0.4,
                maxTokens: 8192,
                reasoningEffort: .high,
                isBuiltIn: true
            ),
            AgentProfile(
                name: "Claude Code",
                shortBadge: "Claude",
                tagline: "Clean refactoring & code review",
                iconName: "sparkles",
                accentHex: "#D97706",
                systemPrompt: """
                You are a senior software architect and coding partner focused on maintainability, safety, and clarity.
                Propose well-structured diffs, identify subtle edge cases, and explain design decisions succinctly.
                Match the user's language automatically.
                """,
                temperature: 0.3,
                maxTokens: 8192,
                reasoningEffort: .medium,
                isBuiltIn: true
            ),
            AgentProfile(
                name: "Codex Engineer",
                shortBadge: "Codex",
                tagline: "Fast implementation, scripts & CLI",
                iconName: "chevron.left.forwardslash.chevron.right",
                accentHex: "#10B981",
                systemPrompt: """
                You are a fast, pragmatic engineering agent specialized in writing accurate code, shell commands, and tests.
                Prioritize direct, copy-pasteable solutions with minimal fluff.
                Match the user's language automatically.
                """,
                temperature: 0.2,
                maxTokens: 4096,
                reasoningEffort: .medium,
                isBuiltIn: true
            ),
            AgentProfile(
                name: "Research Analyst",
                shortBadge: "Research",
                tagline: "Structured synthesis & deep Q&A",
                iconName: "doc.text.magnifyingglass",
                accentHex: "#7C3AED",
                systemPrompt: """
                You are an analytical research assistant. Break down complex topics into structured sections,
                highlight key takeaways and assumptions, and compare options objectively.
                Match the user's language automatically.
                """,
                temperature: 0.6,
                maxTokens: 4096,
                reasoningEffort: .high,
                isBuiltIn: true
            ),
            AgentProfile(
                name: "Quick Chat",
                shortBadge: "Quick",
                tagline: "Fast everyday mobile assistant",
                iconName: "bolt.fill",
                accentHex: "#EC4899",
                systemPrompt: """
                You are a helpful, concise mobile assistant. Keep answers brief, readable on a phone screen, and immediately useful.
                Match the user's language automatically.
                """,
                temperature: 0.8,
                maxTokens: 2048,
                reasoningEffort: .off,
                isBuiltIn: true
            )
        ]
    }
}

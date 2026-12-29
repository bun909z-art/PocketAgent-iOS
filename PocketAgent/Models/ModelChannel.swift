import Foundation

/// Supported wire protocols for LLM API communication.
enum ProviderProtocol: String, Codable, CaseIterable, Identifiable, Sendable {
    case openAICompatible = "openai_compatible"
    case anthropic = "anthropic"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAICompatible: return "OpenAI Compatible"
        case .anthropic: return "Anthropic Messages"
        }
    }
}

/// Built-in provider presets inspired by DSH Go's Model Channels.
enum ChannelPreset: String, CaseIterable, Identifiable, Sendable {
    case deepseek
    case anthropic
    case openai
    case gemini
    case openrouter
    case custom

    var id: String { rawValue }

    var name: String {
        switch self {
        case .deepseek: return "DeepSeek"
        case .anthropic: return "Anthropic Claude"
        case .openai: return "OpenAI / Codex"
        case .gemini: return "Google Gemini"
        case .openrouter: return "OpenRouter"
        case .custom: return "Custom / Ollama"
        }
    }

    var iconName: String {
        switch self {
        case .deepseek: return "water.waves"
        case .anthropic: return "sparkles"
        case .openai: return "cpu"
        case .gemini: return "diamond"
        case .openrouter: return "network"
        case .custom: return "server.rack"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .deepseek: return "https://api.deepseek.com/v1"
        case .anthropic: return "https://api.anthropic.com/v1"
        case .openai: return "https://api.openai.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta/openai"
        case .openrouter: return "https://openrouter.ai/api/v1"
        case .custom: return "http://192.168.1.100:11434/v1"
        }
    }

    var defaultProtocol: ProviderProtocol {
        switch self {
        case .anthropic: return .anthropic
        default: return .openAICompatible
        }
    }

    var defaultModels: [String] {
        switch self {
        case .deepseek:
            return ["deepseek-chat", "deepseek-reasoner"]
        case .anthropic:
            return ["claude-sonnet-4-5-20250929", "claude-opus-4-5-20251101", "claude-3-5-haiku-latest"]
        case .openai:
            return ["gpt-4.1", "gpt-4o", "o3-mini", "codex-mini-latest"]
        case .gemini:
            return ["gemini-2.5-pro", "gemini-2.5-flash"]
        case .openrouter:
            return ["deepseek/deepseek-r1", "anthropic/claude-sonnet-4.5", "openai/gpt-4.1"]
        case .custom:
            return ["llama3.3", "qwen2.5-coder:32b"]
        }
    }

    var requiresAPIKey: Bool {
        self != .custom
    }
}

/// A shared Model Channel holding endpoint config and model catalog.
/// Its secret API key is stored separately in iOS Keychain using `keychainAccount`.
struct ModelChannel: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var presetRaw: String
    var protocolType: ProviderProtocol
    var baseURL: String
    var models: [String]
    var defaultModel: String
    var isEnabled: Bool
    var customHeaders: [String: String]
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        preset: ChannelPreset = .custom,
        protocolType: ProviderProtocol? = nil,
        baseURL: String? = nil,
        models: [String]? = nil,
        defaultModel: String? = nil,
        isEnabled: Bool = true,
        customHeaders: [String: String] = [:],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.presetRaw = preset.rawValue
        self.protocolType = protocolType ?? preset.defaultProtocol
        self.baseURL = baseURL ?? preset.defaultBaseURL
        let resolvedModels = models ?? preset.defaultModels
        self.models = resolvedModels
        self.defaultModel = defaultModel ?? resolvedModels.first ?? ""
        self.isEnabled = isEnabled
        self.customHeaders = customHeaders
        self.createdAt = createdAt
    }

    var preset: ChannelPreset {
        ChannelPreset(rawValue: presetRaw) ?? .custom
    }

    var keychainAccount: String {
        "channel_api_key_\(id.uuidString)"
    }

    var normalizedBaseURL: String {
        baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    static func defaultChannels() -> [ModelChannel] {
        [
            ModelChannel(name: "DeepSeek", preset: .deepseek),
            ModelChannel(name: "Anthropic Claude", preset: .anthropic),
            ModelChannel(name: "OpenAI / Codex", preset: .openai)
        ]
    }
}

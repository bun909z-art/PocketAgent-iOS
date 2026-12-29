import Foundation
import SwiftUI
import UIKit

enum AppTab: Int, Hashable {
    case chat
    case sessions
    case channels
    case agents
    case settings
}

@MainActor
final class AppState: ObservableObject {
    private enum StorageKeys {
        static let channels = "channels.json"
        static let agents = "agents.json"
        static let sessions = "sessions.json"
        static let preferences = "preferences.json"
    }

    @Published var channels: [ModelChannel]
    @Published var agents: [AgentProfile]
    @Published var sessions: [ChatSession]
    @Published var preferences: AppPreferences {
        didSet { persistPreferences() }
    }

    @Published var selectedSessionID: UUID?
    @Published var selectedTab: AppTab = .chat

    // Live chat runtime state
    @Published var isGenerating: Bool = false
    @Published var queuedMessages: [String] = []
    @Published var channelKeyRevision: Int = 0

    private let persistence: PersistenceService
    private let keychain: KeychainService
    private let llmClient: LLMClient
    private var streamingTask: Task<Void, Never>?

    init(
        persistence: PersistenceService = .shared,
        keychain: KeychainService = .shared,
        llmClient: LLMClient = .shared
    ) {
        self.persistence = persistence
        self.keychain = keychain
        self.llmClient = llmClient

        let loadedChannels = persistence.load([ModelChannel].self, from: StorageKeys.channels)
            ?? ModelChannel.defaultChannels()
        let loadedAgents = persistence.load([AgentProfile].self, from: StorageKeys.agents)
            ?? AgentProfile.defaultAgents()
        let loadedPrefs = persistence.load(AppPreferences.self, from: StorageKeys.preferences)
            ?? AppPreferences()
        var loadedSessions = persistence.load([ChatSession].self, from: StorageKeys.sessions) ?? []

        // Recover any messages left marked as streaming after an abrupt app termination.
        for sIdx in loadedSessions.indices {
            for mIdx in loadedSessions[sIdx].messages.indices {
                if loadedSessions[sIdx].messages[mIdx].isStreaming {
                    loadedSessions[sIdx].messages[mIdx].isStreaming = false
                }
            }
        }

        self.channels = loadedChannels.isEmpty ? ModelChannel.defaultChannels() : loadedChannels
        self.agents = loadedAgents.isEmpty ? AgentProfile.defaultAgents() : loadedAgents
        self.preferences = loadedPrefs
        self.sessions = loadedSessions

        if self.preferences.activeChannelID == nil {
            self.preferences.activeChannelID = self.channels.first?.id
        }
        if self.preferences.activeAgentID == nil {
            self.preferences.activeAgentID = self.agents.first?.id
        }

        if let recent = self.sessions.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
            self.selectedSessionID = recent.id
        } else if let defaultAgent = self.agents.first {
            let initial = ChatSession(agentID: defaultAgent.id)
            self.sessions = [initial]
            self.selectedSessionID = initial.id
            persistSessions()
        }
    }

    var l10n: L10n {
        L10n(language: preferences.language)
    }

    var accentColor: Color {
        preferences.accentPalette.color
    }

    // MARK: - Current Session & Resolution

    var currentSessionIndex: Int? {
        guard let id = selectedSessionID else { return nil }
        return sessions.firstIndex(where: { $0.id == id })
    }

    var currentSession: ChatSession? {
        guard let idx = currentSessionIndex else { return nil }
        return sessions[idx]
    }

    var currentAgent: AgentProfile {
        if let session = currentSession,
           let matched = agents.first(where: { $0.id == session.agentID }) {
            return matched
        }
        if let activeID = preferences.activeAgentID,
           let matched = agents.first(where: { $0.id == activeID }) {
            return matched
        }
        return agents.first ?? AgentProfile.defaultAgents()[0]
    }

    func resolvedChannel(for session: ChatSession? = nil, agent: AgentProfile? = nil) -> ModelChannel? {
        let targetSession = session ?? currentSession
        let targetAgent = agent ?? currentAgent

        if let sid = targetSession?.channelID,
           let channel = channels.first(where: { $0.id == sid && $0.isEnabled }) {
            return channel
        }
        if let aid = targetAgent.preferredChannelID,
           let channel = channels.first(where: { $0.id == aid && $0.isEnabled }) {
            return channel
        }
        if let globalID = preferences.activeChannelID,
           let channel = channels.first(where: { $0.id == globalID && $0.isEnabled }) {
            return channel
        }
        if let configured = channels.first(where: { $0.isEnabled && hasUsableCredentials(for: $0) }) {
            return configured
        }
        return channels.first(where: { $0.isEnabled }) ?? channels.first
    }

    func resolvedModel(for session: ChatSession? = nil, agent: AgentProfile? = nil, channel: ModelChannel? = nil) -> String {
        let targetSession = session ?? currentSession
        let targetAgent = agent ?? currentAgent
        let targetChannel = channel ?? resolvedChannel(for: targetSession, agent: targetAgent)

        if let override = targetSession?.modelOverride, !override.isEmpty {
            return override
        }
        if let preferred = targetAgent.preferredModel, !preferred.isEmpty,
           targetChannel?.models.contains(preferred) == true || targetAgent.preferredChannelID == targetChannel?.id {
            return preferred
        }
        return targetChannel?.defaultModel ?? targetChannel?.models.first ?? "deepseek-chat"
    }

    var hasAnyReadyChannel: Bool {
        channels.contains(where: { $0.isEnabled && hasUsableCredentials(for: $0) })
    }

    // MARK: - Keychain Credential Helpers

    func apiKey(for channel: ModelChannel) -> String {
        keychain.load(account: channel.keychainAccount) ?? ""
    }

    func hasAPIKey(for channel: ModelChannel) -> Bool {
        _ = channelKeyRevision
        return keychain.hasSecret(for: channel.keychainAccount)
    }

    func hasUsableCredentials(for channel: ModelChannel) -> Bool {
        !channel.preset.requiresAPIKey || hasAPIKey(for: channel)
    }

    func setAPIKey(_ key: String, for channel: ModelChannel) {
        keychain.save(secret: key, for: channel.keychainAccount)
        channelKeyRevision &+= 1
    }

    // MARK: - Session Operations

    @discardableResult
    func createNewSession(agent: AgentProfile? = nil, switchToChat: Bool = true) -> ChatSession {
        stopGeneration()
        let chosenAgent = agent ?? currentAgent
        let session = ChatSession(
            agentID: chosenAgent.id,
            channelID: chosenAgent.preferredChannelID,
            modelOverride: chosenAgent.preferredModel
        )
        sessions.insert(session, at: 0)
        selectedSessionID = session.id
        preferences.activeAgentID = chosenAgent.id
        persistSessions()
        if switchToChat {
            selectedTab = .chat
        }
        triggerLightHaptic()
        return session
    }

    func selectSession(_ session: ChatSession) {
        if selectedSessionID != session.id {
            stopGeneration()
            selectedSessionID = session.id
        }
        selectedTab = .chat
    }

    func switchAgent(to agent: AgentProfile) {
        preferences.activeAgentID = agent.id
        guard let idx = currentSessionIndex else {
            createNewSession(agent: agent)
            return
        }
        sessions[idx].agentID = agent.id
        if let preferredChannel = agent.preferredChannelID {
            sessions[idx].channelID = preferredChannel
        }
        sessions[idx].modelOverride = agent.preferredModel
        sessions[idx].updatedAt = Date()
        persistSessions()
        triggerLightHaptic()
    }

    func setActiveChannelAndModel(channelID: UUID, model: String) {
        preferences.activeChannelID = channelID
        if let idx = currentSessionIndex {
            sessions[idx].channelID = channelID
            sessions[idx].modelOverride = model
            sessions[idx].updatedAt = Date()
            persistSessions()
        }
        if let chIdx = channels.firstIndex(where: { $0.id == channelID }) {
            channels[chIdx].defaultModel = model
            if !channels[chIdx].models.contains(model) {
                channels[chIdx].models.insert(model, at: 0)
            }
            persistChannels()
        }
        triggerLightHaptic()
    }

    func togglePin(sessionID: UUID) {
        guard let idx = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        sessions[idx].isPinned.toggle()
        persistSessions()
    }

    func renameSession(sessionID: UUID, title: String) {
        guard let idx = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        sessions[idx].title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        sessions[idx].updatedAt = Date()
        persistSessions()
    }

    func clearCurrentSessionMessages() {
        stopGeneration()
        guard let idx = currentSessionIndex else { return }
        sessions[idx].messages.removeAll()
        sessions[idx].title = ""
        sessions[idx].updatedAt = Date()
        persistSessions()
    }

    func deleteSession(sessionID: UUID) {
        if selectedSessionID == sessionID {
            stopGeneration()
        }
        sessions.removeAll { $0.id == sessionID }
        if selectedSessionID == sessionID {
            if let next = sessions.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
                selectedSessionID = next.id
            } else {
                let fresh = ChatSession(agentID: currentAgent.id)
                sessions = [fresh]
                selectedSessionID = fresh.id
            }
        }
        persistSessions()
    }

    func deleteMessage(messageID: UUID) {
        guard let sIdx = currentSessionIndex else { return }
        if sessions[sIdx].messages.first(where: { $0.id == messageID })?.isStreaming == true {
            stopGeneration()
        }
        sessions[sIdx].messages.removeAll { $0.id == messageID }
        sessions[sIdx].updatedAt = Date()
        persistSessions()
    }

    // MARK: - Channel & Agent CRUD

    func upsertChannel(_ channel: ModelChannel, apiKey: String?) {
        if let idx = channels.firstIndex(where: { $0.id == channel.id }) {
            channels[idx] = channel
        } else {
            channels.append(channel)
        }
        if let apiKey {
            setAPIKey(apiKey, for: channel)
        }
        if preferences.activeChannelID == nil {
            preferences.activeChannelID = channel.id
        }
        persistChannels()
    }

    func deleteChannel(_ channel: ModelChannel) {
        keychain.delete(account: channel.keychainAccount)
        channelKeyRevision &+= 1
        channels.removeAll { $0.id == channel.id }
        if preferences.activeChannelID == channel.id {
            preferences.activeChannelID = channels.first?.id
        }
        persistChannels()
    }

    func upsertAgent(_ agent: AgentProfile) {
        if let idx = agents.firstIndex(where: { $0.id == agent.id }) {
            agents[idx] = agent
        } else {
            agents.append(agent)
        }
        persistAgents()
    }

    func deleteAgent(_ agent: AgentProfile) {
        guard agents.count > 1 else { return }
        agents.removeAll { $0.id == agent.id }
        if preferences.activeAgentID == agent.id {
            preferences.activeAgentID = agents.first?.id
        }
        persistAgents()
    }

    func testChannel(_ channel: ModelChannel, overrideKey: String? = nil) async -> ChannelTestResult {
        let key = overrideKey ?? apiKey(for: channel)
        return await llmClient.testChannel(channel, apiKey: key)
    }

    // MARK: - Chat Execution (Streaming + Queue + Steer)

    func submitUserText(_ rawText: String, steerIfBusy: Bool = false) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        if isGenerating {
            if steerIfBusy {
                steerWith(text)
            } else {
                queuedMessages.append(text)
                triggerLightHaptic()
            }
            return
        }

        dispatchTurn(userText: text)
    }

    func steerWith(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        cancelStreamingTaskOnly()
        queuedMessages.removeAll()
        dispatchTurn(userText: trimmed)
    }

    func removeQueuedMessage(at index: Int) {
        guard queuedMessages.indices.contains(index) else { return }
        queuedMessages.remove(at: index)
    }

    func stopGeneration() {
        cancelStreamingTaskOnly()
        queuedMessages.removeAll()
    }

    func regenerateLastResponse() {
        guard !isGenerating, let sIdx = currentSessionIndex else { return }
        while let last = sessions[sIdx].messages.last, last.role == .assistant {
            sessions[sIdx].messages.removeLast()
        }
        guard sessions[sIdx].messages.last?.role == .user else { return }
        runCompletionForCurrentSession()
    }

    private func cancelStreamingTaskOnly() {
        streamingTask?.cancel()
        streamingTask = nil
        isGenerating = false
        if let sIdx = currentSessionIndex {
            for mIdx in sessions[sIdx].messages.indices where sessions[sIdx].messages[mIdx].isStreaming {
                sessions[sIdx].messages[mIdx].isStreaming = false
            }
            persistSessions()
        }
    }

    private func dispatchTurn(userText: String) {
        if currentSessionIndex == nil {
            createNewSession(switchToChat: false)
        }
        guard let sIdx = currentSessionIndex else { return }

        let userMessage = ChatMessage(role: .user, content: userText)
        sessions[sIdx].messages.append(userMessage)
        if sessions[sIdx].title.isEmpty {
            sessions[sIdx].title = Self.generateTitle(from: userText)
        }
        sessions[sIdx].updatedAt = Date()
        persistSessions()
        triggerLightHaptic()

        runCompletionForCurrentSession()
    }

    private func runCompletionForCurrentSession() {
        guard let sIdx = currentSessionIndex else { return }
        let sessionSnapshot = sessions[sIdx]
        let agent = currentAgent

        guard let channel = resolvedChannel(for: sessionSnapshot, agent: agent) else {
            appendErrorMessage(l10n.noKeyTitle, toSessionID: sessionSnapshot.id)
            return
        }

        let model = resolvedModel(for: sessionSnapshot, agent: agent, channel: channel)
        let key = apiKey(for: channel)
        if channel.preset.requiresAPIKey && key.isEmpty {
            appendErrorMessage(
                l10n.t(
                    "Kênh \"\(channel.name)\" chưa có API Key. Hãy mở tab Kênh Model để nhập key một lần và dùng chung cho mọi Agent.",
                    "Channel \"\(channel.name)\" is missing an API Key. Open Model Channels to enter your key once and share it across Agents."
                ),
                toSessionID: sessionSnapshot.id
            )
            return
        }

        let placeholder = ChatMessage(
            role: .assistant,
            content: "",
            reasoning: "",
            isStreaming: true
        )
        sessions[sIdx].messages.append(placeholder)
        let assistantMessageID = placeholder.id
        let targetSessionID = sessionSnapshot.id
        let historyForRequest = sessionSnapshot.messages

        isGenerating = true
        let startTime = Date()
        let maxBufferBytes = 2 * 1024 * 1024
        let uiFlushInterval: TimeInterval = 0.05

        let requestConfig = LLMRequestConfig(
            channel: channel,
            apiKey: key,
            model: model,
            systemPrompt: agent.systemPrompt,
            messages: historyForRequest,
            temperature: agent.temperature,
            maxTokens: agent.maxTokens,
            reasoningEffort: agent.reasoningEffort
        )

        streamingTask = Task { [weak self] in
            guard let self else { return }
            var firstReasoningAt: Date?
            var thinkingDuration: Double?
            var promptTokens: Int?
            var completionTokens: Int?
            var pendingReasoning = ""
            var pendingContent = ""
            var totalStreamedBytes = 0
            var lastFlushAt = Date.distantPast

            @MainActor func flushPendingIfNeeded(force: Bool) {
                guard !pendingReasoning.isEmpty || !pendingContent.isEmpty else { return }
                let now = Date()
                if !force && now.timeIntervalSince(lastFlushAt) < uiFlushInterval {
                    return
                }
                let rChunk = pendingReasoning
                let cChunk = pendingContent
                pendingReasoning = ""
                pendingContent = ""
                lastFlushAt = now
                self.mutateMessage(sessionID: targetSessionID, messageID: assistantMessageID) { msg in
                    if !rChunk.isEmpty { msg.reasoning += rChunk }
                    if !cChunk.isEmpty { msg.content += cChunk }
                }
            }

            do {
                let stream = self.llmClient.streamChat(config: requestConfig)
                for try await event in stream {
                    try Task.checkCancellation()
                    switch event {
                    case .reasoningDelta(let delta):
                        if firstReasoningAt == nil {
                            firstReasoningAt = Date()
                        }
                        if totalStreamedBytes < maxBufferBytes {
                            pendingReasoning += delta
                            totalStreamedBytes += delta.utf8.count
                            flushPendingIfNeeded(force: false)
                        }

                    case .contentDelta(let delta):
                        if let reasoningStart = firstReasoningAt, thinkingDuration == nil {
                            thinkingDuration = Date().timeIntervalSince(reasoningStart)
                        }
                        if totalStreamedBytes < maxBufferBytes {
                            pendingContent += delta
                            totalStreamedBytes += delta.utf8.count
                            flushPendingIfNeeded(force: false)
                        }

                    case .usage(let prompt, let completion):
                        if let prompt { promptTokens = prompt }
                        if let completion { completionTokens = completion }

                    case .done:
                        break
                    }
                }

                flushPendingIfNeeded(force: true)
                let totalDuration = Date().timeIntervalSince(startTime)
                self.mutateMessage(sessionID: targetSessionID, messageID: assistantMessageID) { msg in
                    msg.isStreaming = false
                    msg.metrics = MessageMetrics(
                        modelName: model,
                        channelName: channel.name,
                        agentName: agent.name,
                        durationSeconds: totalDuration,
                        thinkingDurationSeconds: thinkingDuration,
                        promptTokens: promptTokens,
                        completionTokens: completionTokens
                    )
                    if msg.content.isEmpty && msg.reasoning.isEmpty {
                        msg.content = self.l10n.t("(Không có nội dung phản hồi)", "(Empty response)")
                    }
                }
            } catch is CancellationError {
                flushPendingIfNeeded(force: true)
                self.mutateMessage(sessionID: targetSessionID, messageID: assistantMessageID) { msg in
                    msg.isStreaming = false
                }
            } catch {
                flushPendingIfNeeded(force: true)
                self.mutateMessage(sessionID: targetSessionID, messageID: assistantMessageID) { msg in
                    msg.isStreaming = false
                    msg.isError = true
                    if msg.content.isEmpty {
                        msg.content = error.localizedDescription
                    } else {
                        msg.content += "\n\n---\n\(error.localizedDescription)"
                    }
                }
            }

            self.isGenerating = false
            self.streamingTask = nil
            self.touchSession(targetSessionID)
            self.persistSessions()

            if !self.queuedMessages.isEmpty {
                let nextPrompt = self.queuedMessages.removeFirst()
                self.dispatchTurn(userText: nextPrompt)
            }
        }
    }

    private func mutateMessage(sessionID: UUID, messageID: UUID, _ mutate: (inout ChatMessage) -> Void) {
        guard let sIdx = sessions.firstIndex(where: { $0.id == sessionID }),
              let mIdx = sessions[sIdx].messages.firstIndex(where: { $0.id == messageID }) else {
            return
        }
        mutate(&sessions[sIdx].messages[mIdx])
    }

    private func appendErrorMessage(_ text: String, toSessionID sessionID: UUID) {
        guard let sIdx = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        sessions[sIdx].messages.append(
            ChatMessage(role: .assistant, content: text, isStreaming: false, isError: true)
        )
        sessions[sIdx].updatedAt = Date()
        persistSessions()
    }

    private func touchSession(_ sessionID: UUID) {
        guard let sIdx = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        sessions[sIdx].updatedAt = Date()
    }

    private func triggerLightHaptic() {
        guard preferences.hapticFeedbackEnabled else { return }
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    static func generateTitle(from prompt: String) -> String {
        let singleLine = prompt
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if singleLine.count <= 42 {
            return singleLine
        }
        return String(singleLine.prefix(42)) + "…"
    }

    // MARK: - Persistence

    private func persistChannels() {
        persistence.save(channels, to: StorageKeys.channels)
    }

    private func persistAgents() {
        persistence.save(agents, to: StorageKeys.agents)
    }

    private func persistSessions() {
        persistence.save(sessions, to: StorageKeys.sessions)
    }

    private func persistPreferences() {
        persistence.save(preferences, to: StorageKeys.preferences)
    }
}

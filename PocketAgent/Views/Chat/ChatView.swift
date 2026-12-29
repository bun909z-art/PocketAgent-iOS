import SwiftUI

struct ChatView: View {
    @EnvironmentObject private var appState: AppState
    @State private var draftText: String = ""
    @State private var showModelPicker: Bool = false
    @State private var showClearAlert: Bool = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                AgentSwitcherBar {
                    showModelPicker = true
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if !appState.hasAnyReadyChannel {
                                setupChannelBanner
                            }

                            if let session = appState.currentSession, !session.messages.isEmpty {
                                let lastAssistantID = session.messages.last(where: { $0.role == .assistant })?.id
                                ForEach(session.messages) { message in
                                    MessageBubbleView(
                                        message: message,
                                        agent: appState.currentAgent,
                                        isLastAssistantMessage: message.id == lastAssistantID,
                                        canRegenerate: !appState.isGenerating,
                                        autoExpandThinking: appState.preferences.autoExpandThinking,
                                        l10n: appState.l10n,
                                        onRegenerate: {
                                            appState.regenerateLastResponse()
                                        },
                                        onDelete: {
                                            appState.deleteMessage(messageID: message.id)
                                        }
                                    )
                                    .id(message.id)
                                }
                            } else {
                                emptyStateView
                            }

                            Color.clear
                                .frame(height: 4)
                                .id("bottom-anchor")
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .background(Color(.systemGroupedBackground))
                    .onChange(of: scrollTriggerToken) { _ in
                        guard appState.preferences.streamSmoothScroll else { return }
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo("bottom-anchor", anchor: .bottom)
                        }
                    }
                }

                ComposerBarView(
                    text: $draftText,
                    isGenerating: appState.isGenerating,
                    queuedMessages: appState.queuedMessages,
                    l10n: appState.l10n,
                    onSendOrQueue: {
                        let text = draftText
                        draftText = ""
                        appState.submitUserText(text, steerIfBusy: false)
                    },
                    onSteer: {
                        let text = draftText
                        draftText = ""
                        appState.submitUserText(text, steerIfBusy: true)
                    },
                    onStop: {
                        appState.stopGeneration()
                    },
                    onRemoveQueued: { idx in
                        appState.removeQueuedMessage(at: idx)
                    }
                )
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        appState.createNewSession()
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                    .accessibilityLabel(appState.l10n.newChat)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showModelPicker = true
                        } label: {
                            Label(appState.l10n.t("Đổi Kênh / Model", "Switch Channel / Model"), systemImage: "cpu")
                        }

                        if let session = appState.currentSession, !session.messages.isEmpty {
                            ShareLink(
                                item: session.exportAsMarkdown(agentName: appState.currentAgent.name),
                                subject: Text(session.title.isEmpty ? "PocketAgent Chat" : session.title)
                            ) {
                                Label(appState.l10n.exportMarkdown, systemImage: "square.and.arrow.up")
                            }

                            Divider()

                            Button(role: .destructive) {
                                showClearAlert = true
                            } label: {
                                Label(appState.l10n.clearChat, systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showModelPicker) {
                ModelPickerSheet()
                    .presentationDetents([.medium, .large])
            }
            .alert(appState.l10n.clearChat, isPresented: $showClearAlert) {
                Button(appState.l10n.cancel, role: .cancel) {}
                Button(appState.l10n.delete, role: .destructive) {
                    appState.clearCurrentSessionMessages()
                }
            } message: {
                Text(appState.l10n.t("Xóa toàn bộ tin nhắn trong phiên hiện tại?", "Remove all messages in this session?"))
            }
        }
    }

    private var navigationTitle: String {
        if let title = appState.currentSession?.title, !title.isEmpty {
            return title
        }
        return appState.currentAgent.name
    }

    private var scrollTriggerToken: String {
        guard let last = appState.currentSession?.messages.last else { return "empty" }
        return "\(last.id.uuidString)-\(last.content.count)-\(last.reasoning.count)"
    }

    private var setupChannelBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "key.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)
                Text(appState.l10n.noKeyTitle)
                    .font(.subheadline.weight(.semibold))
            }
            Text(appState.l10n.noKeySubtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
            Button {
                appState.selectedTab = .channels
            } label: {
                Text(appState.l10n.configureChannel)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.28), lineWidth: 1)
        )
    }

    private var emptyStateView: some View {
        VStack(spacing: 18) {
            Image(systemName: appState.currentAgent.iconName)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 68, height: 68)
                .background(appState.currentAgent.accentColor.gradient)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: appState.currentAgent.accentColor.opacity(0.3), radius: 10, y: 4)

            VStack(spacing: 6) {
                Text(appState.currentAgent.name)
                    .font(.title3.weight(.bold))
                Text(appState.currentAgent.tagline)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 8) {
                ForEach(starterPrompts, id: \.self) { prompt in
                    Button {
                        draftText = prompt
                    } label: {
                        HStack {
                            Text(prompt)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "arrow.up.left")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
        }
        .padding(.vertical, 28)
    }

    private var starterPrompts: [String] {
        if appState.preferences.language == .vietnamese {
            return [
                "Phân tích kiến trúc và đề xuất cách tối ưu SwiftUI cho app iOS",
                "Viết một hàm Swift async/await gọi REST API có retry và timeout",
                "So sánh DeepSeek Reasoner và Claude Sonnet cho tác vụ lập trình"
            ]
        }
        return [
            "Review a SwiftUI architecture and suggest clean state management",
            "Write a Swift async/await HTTP helper with exponential backoff retry",
            "Compare DeepSeek Reasoner vs Claude Sonnet for coding workflows"
        ]
    }
}

import SwiftUI

struct AgentsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var editingAgent: AgentProfile?
    @State private var isCreatingNew: Bool = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(appState.agents) { agent in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) {
                                Image(systemName: agent.iconName)
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(width: 40, height: 40)
                                    .background(agent.accentColor.gradient)
                                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(agent.name)
                                            .font(.subheadline.weight(.semibold))
                                        Text(agent.shortBadge)
                                            .font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(agent.accentColor.opacity(0.14))
                                            .foregroundStyle(agent.accentColor)
                                            .clipShape(Capsule())
                                    }
                                    Text(agent.tagline)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()
                            }

                            HStack(spacing: 10) {
                                Label(channelDescription(for: agent), systemImage: "network")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)

                                Spacer()

                                Button {
                                    appState.createNewSession(agent: agent, switchToChat: true)
                                } label: {
                                    Text(appState.l10n.t("Chat ngay", "Start Chat"))
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(agent.accentColor)
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    isCreatingNew = false
                                    editingAgent = agent
                                } label: {
                                    Image(systemName: "slider.horizontal.3")
                                        .font(.caption.weight(.semibold))
                                        .padding(7)
                                        .background(Color(.tertiarySystemBackground))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                        .swipeActions(edge: .trailing) {
                            if appState.agents.count > 1 {
                                Button(role: .destructive) {
                                    appState.deleteAgent(agent)
                                } label: {
                                    Label(appState.l10n.delete, systemImage: "trash")
                                }
                            }
                        }
                    }
                } footer: {
                    Text(
                        appState.l10n.t(
                            "Mỗi Agent có thể gắn riêng một Kênh Model hoặc tự động dùng chung Kênh mặc định của bạn.",
                            "Each Agent can bind to a specific Model Channel or automatically inherit your shared default Channel."
                        )
                    )
                }
            }
            .navigationTitle(appState.l10n.tabAgents)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isCreatingNew = true
                        editingAgent = AgentProfile(
                            name: "Custom Agent",
                            shortBadge: "Agent",
                            tagline: "Specialized coding or workflow assistant",
                            iconName: "wand.and.stars",
                            accentHex: "#2563EB",
                            systemPrompt: "You are a helpful AI assistant."
                        )
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(item: $editingAgent) { agent in
                AgentEditorView(agent: agent, isNew: isCreatingNew)
            }
        }
    }

    private func channelDescription(for agent: AgentProfile) -> String {
        if let chID = agent.preferredChannelID,
           let ch = appState.channels.first(where: { $0.id == chID }) {
            let model = agent.preferredModel ?? ch.defaultModel
            return "\(ch.name) • \(model)"
        }
        return appState.l10n.t("Dùng chung kênh mặc định", "Inherits shared channel")
    }
}

import SwiftUI

struct AgentSwitcherBar: View {
    @EnvironmentObject private var appState: AppState
    let onOpenModelPicker: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(appState.agents) { agent in
                        let isSelected = appState.currentAgent.id == agent.id
                        Button {
                            appState.switchAgent(to: agent)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: agent.iconName)
                                    .font(.caption.weight(.semibold))
                                Text(agent.shortBadge)
                                    .font(.caption.weight(.semibold))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                isSelected
                                    ? agent.accentColor
                                    : Color(.secondarySystemBackground)
                            )
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        isSelected ? Color.clear : Color.primary.opacity(0.08),
                                        lineWidth: 1
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
            }

            HStack(spacing: 8) {
                Button(action: onOpenModelPicker) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(channelReadyColor)
                            .frame(width: 7, height: 7)
                        Text(activeChannelLabel)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                        Text("•")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(appState.resolvedModel())
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(.tertiarySystemBackground))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                if appState.currentAgent.reasoningEffort != .off {
                    Label(appState.currentAgent.reasoningEffort.displayName, systemImage: "brain")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(.tertiarySystemBackground))
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
        }
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var activeChannelLabel: String {
        appState.resolvedChannel()?.name ?? appState.l10n.t("Chưa chọn kênh", "No Channel")
    }

    private var channelReadyColor: Color {
        guard let channel = appState.resolvedChannel() else { return .orange }
        return appState.hasUsableCredentials(for: channel) ? .green : .orange
    }
}

import SwiftUI

struct ChannelsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var editingChannel: ModelChannel?
    @State private var isCreatingNew: Bool = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(appState.channels) { channel in
                        Button {
                            isCreatingNew = false
                            editingChannel = channel
                        } label: {
                            channelRow(channel)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                appState.deleteChannel(channel)
                            } label: {
                                Label(appState.l10n.delete, systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    Text(appState.l10n.t("Kênh API dùng chung", "Shared Model Channels"))
                } footer: {
                    Text(
                        appState.l10n.t(
                            "API Key được lưu cục bộ trong iOS Keychain (không đồng bộ ra ngoài) và dùng chung cho mọi Agent.",
                            "API keys are stored locally in iOS Keychain (device-only) and shared across all Agents."
                        )
                    )
                }

                Section(appState.l10n.t("Thêm nhanh nhà cung cấp", "Quick Add Provider")) {
                    ForEach(ChannelPreset.allCases) { preset in
                        Button {
                            isCreatingNew = true
                            editingChannel = ModelChannel(name: preset.name, preset: preset)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: preset.iconName)
                                    .foregroundStyle(Color.accentColor)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text(preset.defaultBaseURL)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle(appState.l10n.tabChannels)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isCreatingNew = true
                        editingChannel = ModelChannel(name: "Custom OpenAI", preset: .custom)
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(item: $editingChannel) { channel in
                ChannelEditorView(channel: channel, isNew: isCreatingNew)
            }
        }
    }

    private func channelRow(_ channel: ModelChannel) -> some View {
        let ready = appState.hasUsableCredentials(for: channel)
        let isGlobalActive = appState.preferences.activeChannelID == channel.id

        return HStack(spacing: 12) {
            Image(systemName: channel.preset.iconName)
                .font(.title3)
                .foregroundStyle(ready ? Color.accentColor : Color.secondary)
                .frame(width: 36, height: 36)
                .background((ready ? Color.accentColor : Color.secondary).opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(channel.name)
                        .font(.subheadline.weight(.semibold))
                    if isGlobalActive {
                        Text(appState.l10n.t("Mặc định", "Default"))
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.16))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(Capsule())
                    }
                }

                Text(channel.defaultModel)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Label(
                        ready
                            ? (channel.preset.requiresAPIKey ? appState.l10n.t("Đã lưu Key", "Key Saved") : appState.l10n.t("Không cần Key", "Local / No Key"))
                            : appState.l10n.t("Chưa có API Key", "API Key Needed"),
                        systemImage: ready ? "checkmark.shield.fill" : "exclamationmark.triangle.fill"
                    )
                    .font(.caption2)
                    .foregroundStyle(ready ? Color.green : Color.orange)

                    Text("• \(channel.models.count) models")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .opacity(channel.isEnabled ? 1.0 : 0.5)
    }
}

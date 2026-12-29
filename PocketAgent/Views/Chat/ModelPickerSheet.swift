import SwiftUI

struct ModelPickerSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var customModelInput: String = ""
    @State private var selectedChannelID: UUID?

    var body: some View {
        NavigationStack {
            List {
                ForEach(appState.channels.filter(\.isEnabled)) { channel in
                    Section {
                        ForEach(channel.models, id: \.self) { model in
                            Button {
                                appState.setActiveChannelAndModel(channelID: channel.id, model: model)
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(model)
                                            .font(.body.monospaced())
                                            .foregroundStyle(.primary)
                                        Text(channel.protocolType.displayName)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if isSelected(channel: channel, model: model) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                            }
                        }
                    } header: {
                        HStack(spacing: 6) {
                            Image(systemName: channel.preset.iconName)
                            Text(channel.name)
                            Spacer()
                            if appState.hasUsableCredentials(for: channel) {
                                Text(appState.l10n.t("Sẵn sàng", "Ready"))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.green)
                            } else {
                                Text(appState.l10n.t("Thiếu Key", "No Key"))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }

                if let activeChannel = targetChannelForCustom {
                    Section(appState.l10n.t("Dùng Model ID tùy chỉnh", "Use Custom Model ID")) {
                        HStack {
                            TextField("e.g. deepseek-reasoner", text: $customModelInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.body.monospaced())
                            Button(appState.l10n.t("Áp dụng", "Apply")) {
                                let trimmed = customModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                appState.setActiveChannelAndModel(channelID: activeChannel.id, model: trimmed)
                                dismiss()
                            }
                            .disabled(customModelInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }
            }
            .navigationTitle(appState.l10n.t("Chọn Kênh & Model", "Select Channel & Model"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(appState.l10n.done) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        dismiss()
                        appState.selectedTab = .channels
                    } label: {
                        Label(appState.l10n.tabChannels, systemImage: "key.horizontal")
                    }
                }
            }
            .onAppear {
                selectedChannelID = appState.resolvedChannel()?.id
            }
        }
    }

    private var targetChannelForCustom: ModelChannel? {
        if let id = selectedChannelID, let ch = appState.channels.first(where: { $0.id == id }) {
            return ch
        }
        return appState.resolvedChannel()
    }

    private func isSelected(channel: ModelChannel, model: String) -> Bool {
        appState.resolvedChannel()?.id == channel.id && appState.resolvedModel() == model
    }
}

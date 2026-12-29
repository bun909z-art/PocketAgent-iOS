import SwiftUI

struct ChannelEditorView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let isNew: Bool
    @State private var draft: ModelChannel
    @State private var apiKeyInput: String = ""
    @State private var revealKey: Bool = false
    @State private var newModelName: String = ""

    @State private var isTesting: Bool = false
    @State private var testResult: ChannelTestResult?

    init(channel: ModelChannel, isNew: Bool) {
        self.isNew = isNew
        _draft = State(initialValue: channel)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(appState.l10n.t("Thông tin kết nối", "Connection")) {
                    TextField(appState.l10n.t("Tên kênh", "Channel Name"), text: $draft.name)

                    Picker(appState.l10n.t("Giao thức API", "API Protocol"), selection: $draft.protocolType) {
                        ForEach(ProviderProtocol.allCases) { proto in
                            Text(proto.displayName).tag(proto)
                        }
                    }

                    TextField("Base URL", text: $draft.baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .font(.callout.monospaced())

                    Toggle(appState.l10n.t("Kích hoạt kênh", "Enabled"), isOn: $draft.isEnabled)
                }

                Section {
                    HStack {
                        if revealKey {
                            TextField("sk-...", text: $apiKeyInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.callout.monospaced())
                        } else {
                            SecureField("sk-...", text: $apiKeyInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.callout.monospaced())
                        }
                        Button {
                            revealKey.toggle()
                        } label: {
                            Image(systemName: revealKey ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        Task { await runConnectionTest() }
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView()
                                    .padding(.trailing, 4)
                            } else {
                                Image(systemName: "bolt.shield")
                            }
                            Text(appState.l10n.t("Kiểm tra kết nối & tải Models", "Test Connection & Fetch Models"))
                        }
                    }
                    .disabled(isTesting || draft.normalizedBaseURL.isEmpty)

                    if let result = testResult {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: result.success ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                .foregroundStyle(result.success ? Color.green : Color.red)
                            Text(result.message)
                                .font(.caption)
                                .foregroundStyle(result.success ? Color.green : Color.red)
                        }
                    }
                } header: {
                    Text("API Key (iOS Keychain)")
                } footer: {
                    Text(
                        appState.l10n.t(
                            "Khóa được mã hóa cục bộ trong Keychain của thiết bị. Để trống nếu dùng máy chủ cục bộ như Ollama.",
                            "Encrypted locally in device Keychain. Leave blank for local servers like Ollama."
                        )
                    )
                }

                Section(appState.l10n.t("Danh sách Model", "Models")) {
                    HStack {
                        TextField(appState.l10n.t("Thêm Model ID...", "Add model ID..."), text: $newModelName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.callout.monospaced())
                        Button {
                            addCustomModel()
                        } label: {
                            Image(systemName: "plus.circle.fill")
                        }
                        .disabled(newModelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    ForEach(draft.models, id: \.self) { model in
                        Button {
                            draft.defaultModel = model
                        } label: {
                            HStack {
                                Text(model)
                                    .font(.callout.monospaced())
                                    .foregroundStyle(.primary)
                                Spacer()
                                if draft.defaultModel == model {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                    .onDelete { indexSet in
                        draft.models.remove(atOffsets: indexSet)
                        if !draft.models.contains(draft.defaultModel) {
                            draft.defaultModel = draft.models.first ?? ""
                        }
                    }
                }

                if !isNew {
                    Section {
                        Button {
                            appState.preferences.activeChannelID = draft.id
                            saveAndClose()
                        } label: {
                            Label(
                                appState.l10n.t("Đặt làm Kênh mặc định", "Set as Default Channel"),
                                systemImage: "star.fill"
                            )
                        }

                        Button(role: .destructive) {
                            appState.deleteChannel(draft)
                            dismiss()
                        } label: {
                            Label(appState.l10n.t("Xóa Kênh này", "Delete Channel"), systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle(isNew ? appState.l10n.t("Thêm Kênh Model", "Add Model Channel") : draft.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(appState.l10n.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(appState.l10n.save) { saveAndClose() }
                        .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.normalizedBaseURL.isEmpty)
                }
            }
            .onAppear {
                if !isNew {
                    apiKeyInput = appState.apiKey(for: draft)
                }
            }
        }
    }

    private func addCustomModel() {
        let trimmed = newModelName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !draft.models.contains(trimmed) {
            draft.models.insert(trimmed, at: 0)
        }
        draft.defaultModel = trimmed
        newModelName = ""
    }

    private func runConnectionTest() async {
        isTesting = true
        let result = await appState.testChannel(draft, overrideKey: apiKeyInput)
        testResult = result
        if result.success && !result.discoveredModels.isEmpty {
            let merged = Array(NSOrderedSet(array: draft.models + result.discoveredModels)) as? [String] ?? draft.models
            draft.models = Array(merged.prefix(40))
            if draft.defaultModel.isEmpty {
                draft.defaultModel = draft.models.first ?? ""
            }
        }
        isTesting = false
    }

    private func saveAndClose() {
        if draft.defaultModel.isEmpty, let first = draft.models.first {
            draft.defaultModel = first
        }
        appState.upsertChannel(draft, apiKey: apiKeyInput)
        dismiss()
    }
}

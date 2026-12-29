import SwiftUI

struct AgentEditorView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let isNew: Bool
    @State private var draft: AgentProfile

    private let symbolOptions = [
        "terminal.fill", "sparkles", "chevron.left.forwardslash.chevron.right",
        "doc.text.magnifyingglass", "bolt.fill", "cpu.fill",
        "wand.and.stars", "hammer.fill", "globe", "brain.head.profile"
    ]

    private let colorOptions = [
        "#2563EB", "#D97706", "#10B981", "#7C3AED", "#EC4899", "#E11D48"
    ]

    init(agent: AgentProfile, isNew: Bool) {
        self.isNew = isNew
        _draft = State(initialValue: agent)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(appState.l10n.t("Hồ sơ Agent", "Agent Identity")) {
                    TextField(appState.l10n.t("Tên Agent", "Agent Name"), text: $draft.name)
                    TextField(appState.l10n.t("Nhãn ngắn (trên thanh chuyển)", "Short Badge"), text: $draft.shortBadge)
                    TextField(appState.l10n.t("Mô tả ngắn", "Tagline"), text: $draft.tagline)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(symbolOptions, id: \.self) { symbol in
                                Button {
                                    draft.iconName = symbol
                                } label: {
                                    Image(systemName: symbol)
                                        .font(.callout.weight(.semibold))
                                        .foregroundStyle(draft.iconName == symbol ? Color.white : Color.primary)
                                        .frame(width: 34, height: 34)
                                        .background(draft.iconName == symbol ? draft.accentColor : Color(.tertiarySystemBackground))
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    HStack(spacing: 12) {
                        ForEach(colorOptions, id: \.self) { hex in
                            Button {
                                draft.accentHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hexString: hex))
                                    .frame(width: 28, height: 28)
                                    .overlay {
                                        if draft.accentHex.caseInsensitiveCompare(hex) == .orderedSame {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(appState.l10n.t("Gắn Kênh Model (tùy chọn)", "Model Binding (Optional)")) {
                    Picker(appState.l10n.t("Kênh ưu tiên", "Preferred Channel"), selection: $draft.preferredChannelID) {
                        Text(appState.l10n.t("Dùng chung kênh mặc định", "Use Global Default")).tag(UUID?.none)
                        ForEach(appState.channels) { channel in
                            Text(channel.name).tag(UUID?.some(channel.id))
                        }
                    }
                    .onChange(of: draft.preferredChannelID) { _ in
                        draft.preferredModel = nil
                    }

                    if let channelID = draft.preferredChannelID,
                       let channel = appState.channels.first(where: { $0.id == channelID }) {
                        Picker(appState.l10n.t("Model ưu tiên", "Preferred Model"), selection: $draft.preferredModel) {
                            Text(appState.l10n.t("Mặc định của kênh (\(channel.defaultModel))", "Channel Default (\(channel.defaultModel))"))
                                .tag(String?.none)
                            ForEach(channel.models, id: \.self) { model in
                                Text(model).tag(String?.some(model))
                            }
                        }
                    }
                }

                Section(appState.l10n.t("Tham số suy luận", "Inference Parameters")) {
                    Picker(appState.l10n.t("Mức độ suy luận (Reasoning)", "Reasoning Effort"), selection: $draft.reasoningEffort) {
                        ForEach(ReasoningEffort.allCases) { level in
                            Text(level.displayName).tag(level)
                        }
                    }

                    VStack(alignment: .leading) {
                        HStack {
                            Text("Temperature")
                            Spacer()
                            Text(String(format: "%.2f", draft.temperature))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $draft.temperature, in: 0.0...1.5, step: 0.05)
                    }

                    Stepper(value: $draft.maxTokens, in: 512...32768, step: 512) {
                        HStack {
                            Text("Max Tokens")
                            Spacer()
                            Text("\(draft.maxTokens)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("System Prompt") {
                    TextEditor(text: $draft.systemPrompt)
                        .frame(minHeight: 140)
                        .font(.callout)
                }
            }
            .navigationTitle(isNew ? appState.l10n.t("Tạo Agent mới", "New Agent") : draft.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(appState.l10n.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(appState.l10n.save) {
                        if draft.shortBadge.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            draft.shortBadge = String(draft.name.prefix(8))
                        }
                        appState.upsertAgent(draft)
                        dismiss()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack {
            Form {
                Section(appState.l10n.t("Ngôn ngữ & Giao diện", "Language & Appearance")) {
                    Picker(appState.l10n.t("Ngôn ngữ", "Language"), selection: $appState.preferences.language) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }

                    Picker(appState.l10n.t("Chế độ sáng/tối", "Appearance"), selection: $appState.preferences.appearanceMode) {
                        Text(appState.l10n.t("Theo hệ thống", "System")).tag(AppearanceMode.system)
                        Text(appState.l10n.t("Sáng", "Light")).tag(AppearanceMode.light)
                        Text(appState.l10n.t("Tối", "Dark")).tag(AppearanceMode.dark)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text(appState.l10n.t("Màu chủ đạo", "Accent Theme"))
                            .font(.subheadline)
                        HStack(spacing: 14) {
                            ForEach(AccentPalette.allCases) { palette in
                                Button {
                                    appState.preferences.accentPalette = palette
                                } label: {
                                    Circle()
                                        .fill(palette.color)
                                        .frame(width: 30, height: 30)
                                        .overlay {
                                            if appState.preferences.accentPalette == palette {
                                                Image(systemName: "checkmark")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(palette.name)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(appState.l10n.t("Trải nghiệm Chat", "Chat Behavior")) {
                    Toggle(
                        appState.l10n.t("Tự mở rộng khối suy luận (Thinking)", "Auto-Expand Reasoning Blocks"),
                        isOn: $appState.preferences.autoExpandThinking
                    )

                    Toggle(
                        appState.l10n.t("Tự cuộn khi đang stream", "Auto-Scroll During Streaming"),
                        isOn: $appState.preferences.streamSmoothScroll
                    )

                    Toggle(
                        appState.l10n.t("Phản hồi rung (Haptics)", "Haptic Feedback"),
                        isOn: $appState.preferences.hapticFeedbackEnabled
                    )
                }

                Section(appState.l10n.t("Bảo mật & Quyền riêng tư", "Privacy & Security")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(
                            appState.l10n.t("Lưu trữ cục bộ trên thiết bị", "On-Device Storage Only"),
                            systemImage: "lock.shield.fill"
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)

                        Text(
                            appState.l10n.t(
                                "Tất cả API key được lưu trong iOS Keychain cục bộ. Yêu cầu gọi model gửi thẳng đến nhà cung cấp bạn đã cấu hình, không đi qua máy chủ trung gian.",
                                "All API keys are stored locally in iOS Keychain. Model traffic goes directly to your configured providers with zero third-party proxy."
                            )
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section(appState.l10n.t("Giới thiệu", "About")) {
                    HStack {
                        Text("PocketAgent iOS")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(appState.l10n.t("Lấy cảm hứng từ DSH Go", "Inspired by DSH Go"))
                            .font(.subheadline.weight(.medium))
                        Text(
                            appState.l10n.t(
                                "Ứng dụng SwiftUI thuần nhẹ cho iPhone/iPad: đa Agent, chia sẻ Kênh Model, streaming suy luận và điều hướng giữa chừng.",
                                "Lightweight native SwiftUI client for iPhone/iPad: multi-Agent profiles, shared Model Channels, streaming reasoning, and mid-run steer/queue."
                            )
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
            .navigationTitle(appState.l10n.tabSettings)
        }
    }
}

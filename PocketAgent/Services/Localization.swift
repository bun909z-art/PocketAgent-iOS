import Foundation

enum AppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case vietnamese = "vi"
    case english = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .vietnamese: return "Tiếng Việt"
        case .english: return "English"
        }
    }
}

/// Lightweight bilingual localization helper (Vietnamese & English).
struct L10n: Sendable {
    let language: AppLanguage

    func t(_ vi: String, _ en: String) -> String {
        language == .vietnamese ? vi : en
    }

    // Tabs
    var tabChat: String { t("Trò chuyện", "Chat") }
    var tabSessions: String { t("Phiên", "Sessions") }
    var tabChannels: String { t("Kênh Model", "Channels") }
    var tabAgents: String { t("Agents", "Agents") }
    var tabSettings: String { t("Cài đặt", "Settings") }

    // Chat
    var newChat: String { t("Phiên mới", "New Chat") }
    var inputPlaceholder: String { t("Nhắn cho Agent...", "Message Agent...") }
    var queuePlaceholder: String { t("Nhập để xếp hàng hoặc điều hướng...", "Type to queue or steer mid-run...") }
    var thinkingLive: String { t("Đang suy nghĩ...", "Thinking...") }
    var thinkingTitle: String { t("Quá trình suy nghĩ", "Reasoning") }
    var steerAction: String { t("Điều hướng", "Steer") }
    var queueAction: String { t("Xếp hàng", "Queue") }
    var queuedBanner: String { t("Tin nhắn đang chờ gửi sau lượt này", "Queued for next turn") }
    var noKeyTitle: String { t("Chưa cấu hình API Key", "API Key Not Configured") }
    var noKeySubtitle: String {
        t(
            "Nhập API key một lần trong Kênh Model (DeepSeek, Claude, OpenAI...) để dùng chung cho mọi Agent.",
            "Enter an API key once under Model Channels (DeepSeek, Claude, OpenAI...) to share it across all Agents."
        )
    }
    var configureChannel: String { t("Cấu hình Kênh Model", "Configure Model Channel") }
    var copy: String { t("Sao chép", "Copy") }
    var copied: String { t("Đã chép", "Copied") }
    var regenerate: String { t("Tạo lại", "Regenerate") }
    var delete: String { t("Xóa", "Delete") }
    var cancel: String { t("Hủy", "Cancel") }
    var save: String { t("Lưu", "Save") }
    var done: String { t("Xong", "Done") }
    var clearChat: String { t("Xóa nội dung phiên", "Clear Messages") }
    var exportMarkdown: String { t("Xuất Markdown", "Export Markdown") }
}

# PocketAgent iOS

Ứng dụng iOS thuần **SwiftUI** gọn nhẹ lấy cảm hứng từ [DSH Go](https://github.com/ccch1mneyyy/dsh-Go) — mang đa AI Coding Agent và Model vào túi của bạn trên iPhone & iPad (iOS 16.0+).

> **Lưu ý bản quyền & thương hiệu:** PocketAgent là mã nguồn SwiftUI viết mới hoàn toàn (giấy phép MIT), không dùng tên thương hiệu hay linh vật thuộc quyền riêng của DSH Go.

## Tính năng chính

- **Kênh Model dùng chung (Model Channels):** Nhập API Key một lần và chia sẻ cho mọi Agent. Hỗ trợ sẵn:
  - **DeepSeek** (`deepseek-chat`, `deepseek-reasoner`)
  - **Anthropic Claude** (`claude-sonnet-4-5`, `claude-opus-4-5`, `claude-3-5-haiku` — hỗ trợ giao thức Anthropic Messages chuẩn + Extended Thinking)
  - **OpenAI / Codex** (`gpt-4.1`, `gpt-4o`, `o3-mini`, `codex-mini-latest`)
  - **Google Gemini** (OpenAI-compatible endpoint)
  - **OpenRouter** & **Ollama / Custom OpenAI-compatible** (hỗ trợ cả mạng LAN `http://...`)
  - Nút **Kiểm tra kết nối & tải Models** tự động đo độ trễ và lấy danh sách model từ `/models`.
- **Bảo mật iOS Keychain:** API Key được lưu cục bộ trên thiết bị bằng `SecItemAdd` (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`), không lưu plaintext trong JSON/UserDefaults và không qua server trung gian.
- **Chuyển nhanh đa Agent (Multi-Agent Switcher):** 5 Agent cấu hình sẵn (*DeepSeek Harness*, *Claude Code*, *Codex Engineer*, *Research Analyst*, *Quick Chat*) + cho phép tạo/tùy chỉnh Agent riêng (system prompt, temperature, max tokens, reasoning effort, gắn kênh/model ưu tiên).
- **Streaming thời gian thực + Khối suy luận (Reasoning/Thinking):**
  - Hỗ trợ đồng thời `reasoning_content` (DeepSeek Reasoner), `thinking_delta` (Claude Extended Thinking) và tag `<think>...</think>` (Ollama/OpenRouter).
  - Hiển thị thẻ suy luận đóng/mở gọn gàng kèm thời gian suy luận.
- **Xếp hàng & Điều hướng giữa chừng (Queue & Steer Mid-Run):** Khi Agent đang trả lời, bạn có thể nhập tiếp tin nhắn để **Xếp hàng** (tự gửi ngay khi xong lượt) hoặc **Điều hướng** (dừng lượt hiện tại và gửi chỉ dẫn mới lập tức).
- **Hiển thị Markdown & Code Block chuẩn iOS:** Hỗ trợ tiêu đề, danh sách, trích dẫn, khối mã cuộn ngang kèm nút **Sao chép** và xuất toàn bộ phiên ra Markdown.
- **Song ngữ Tiếng Việt / English & 6 bảng màu chủ đạo** (Deep Ocean, Terracotta, Emerald, Violet Nebula, Amber Solar, Rose Quartz).
- **Không phụ thuộc thư viện ngoài:** 100% Apple frameworks (`SwiftUI`, `Foundation`, `Security`, `UIKit`), build cực nhanh và kích thước `.ipa` rất nhỏ.

---

## Cách Build & Cài lên iPhone

### Cách 1: Tự động build file `.ipa` miễn phí bằng GitHub Actions (Không cần máy Mac)

1. Tạo một repository mới trên GitHub và đẩy toàn bộ thư mục `PocketAgent-iOS` lên nhánh `main`.
2. Mở tab **Actions** → chọn workflow **Build iOS IPA** (tự động chạy khi push hoặc bấm **Run workflow**).
3. Chờ vài phút trên runner `macos-15`, tải artifact **`PocketAgent-ios-unsigned-ipa`** chứa `PocketAgent-ios-unsigned.ipa`.
4. Cài `.ipa` lên iPhone bằng một trong các công cụ tự ký (sideload):
   - **[SideStore](https://sidestore.io/)** hoặc **[AltStore](https://altstore.io/)** (dùng Apple ID miễn phí, tự gia hạn 7 ngày)
   - **[Sideloadly](https://sideloadly.io/)** (từ Windows/macOS qua cáp USB)
   - Hoặc **TrollStore / ESign / Feather** nếu thiết bị hỗ trợ.

> Khi đẩy tag dạng `v1.0.0`, workflow cũng sẽ tự động đính kèm file `PocketAgent-ios-unsigned.ipa` và `SHA256SUMS` vào GitHub Release.

### Cách 2: Mở và chạy trực tiếp bằng Xcode trên macOS

Yêu cầu: macOS + Xcode 15/16+ (khuyến nghị Xcode 16).

1. Mở file `PocketAgent.xcodeproj` bằng Xcode.
2. Chọn target **PocketAgent** → tab **Signing & Capabilities**:
   - Chọn **Team** của bạn (có thể dùng Apple ID Personal Team miễn phí).
   - Đổi **Bundle Identifier** thành một định danh duy nhất (ví dụ: `com.yourname.pocketagent`).
3. Kết nối iPhone (bật **Developer Mode** trong *Settings → Privacy & Security*) và bấm **Run (⌘R)**.

*(Tùy chọn)* Nếu bạn thêm file mới và muốn tái tạo `.xcodeproj` bằng [XcodeGen](https://github.com/yonaskolb/XcodeGen):
```bash
brew install xcodegen
xcodegen generate
```

---

## Cấu trúc mã nguồn

```text
PocketAgent-iOS/
├── PocketAgent.xcodeproj/         # Xcode project & shared scheme (mở và build trực tiếp)
├── project.yml                    # Cấu hình XcodeGen (tùy chọn)
├── .github/workflows/
│   └── build-ios-ipa.yml          # CI macos-15 chạy unit test & đóng gói unsigned .ipa
├── PocketAgent/
│   ├── App/                       # PocketAgentApp, AppState (chat engine + queue/steer)
│   ├── Models/                    # ModelChannel, AgentProfile, ChatSession, AppTheme
│   ├── Services/                  # KeychainService, PersistenceService, StreamingParser, LLMClient, MarkdownParser, Localization
│   ├── Views/                     # Chat, Sessions, Channels, Agents, Settings
│   ├── Assets.xcassets/           # AppIcon 1024x1024 & AccentColor
│   └── Info.plist
└── PocketAgentTests/              # Unit tests cho SSE parsers, Markdown parser, request builders
```

import SwiftUI

struct ThinkingBlockView: View {
    let reasoning: String
    let isStreaming: Bool
    let durationSeconds: Double?
    let autoExpand: Bool
    let l10n: L10n

    @State private var isExpanded: Bool = false
    @State private var hasUserToggled: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                hasUserToggled = true
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    if isStreaming {
                        ProgressView()
                            .scaleEffect(0.7)
                    } else {
                        Image(systemName: "brain.head.profile")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text(headerTitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider()
                    .padding(.horizontal, 12)

                Text(reasoning)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
        }
        .background(Color(.tertiarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .onAppear {
            if !hasUserToggled {
                isExpanded = autoExpand || isStreaming
            }
        }
        .onChange(of: isStreaming) { stillStreaming in
            if !stillStreaming && !hasUserToggled && !autoExpand {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded = false
                }
            }
        }
    }

    private var headerTitle: String {
        if isStreaming {
            return l10n.thinkingLive
        }
        if let durationSeconds, durationSeconds > 0 {
            return String(format: "%@ (%.1fs)", l10n.thinkingTitle, durationSeconds)
        }
        return l10n.thinkingTitle
    }
}

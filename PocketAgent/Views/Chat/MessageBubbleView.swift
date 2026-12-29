import SwiftUI
import UIKit

struct MessageBubbleView: View {
    let message: ChatMessage
    let agent: AgentProfile
    let isLastAssistantMessage: Bool
    let canRegenerate: Bool
    let autoExpandThinking: Bool
    let l10n: L10n
    let onRegenerate: () -> Void
    let onDelete: () -> Void

    @State private var copied = false

    var body: some View {
        if message.role == .user {
            userBubble
        } else {
            assistantCard
        }
    }

    private var userBubble: some View {
        HStack {
            Spacer(minLength: 44)
            Text(message.content)
                .font(.body)
                .foregroundStyle(.white)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.accentColor)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contextMenu {
                    Button {
                        UIPasteboard.general.string = message.content
                    } label: {
                        Label(l10n.copy, systemImage: "doc.on.doc")
                    }
                    Button(role: .destructive, action: onDelete) {
                        Label(l10n.delete, systemImage: "trash")
                    }
                }
        }
    }

    private var assistantCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: message.isError ? "exclamationmark.triangle.fill" : agent.iconName)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(message.isError ? Color.red : agent.accentColor)
                    .clipShape(Circle())

                Text(message.metrics?.agentName ?? agent.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)

                if let modelName = message.metrics?.modelName {
                    Text(modelName)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                if message.isStreaming {
                    ProgressView()
                        .scaleEffect(0.75)
                }
            }

            if !message.reasoning.isEmpty {
                ThinkingBlockView(
                    reasoning: message.reasoning,
                    isStreaming: message.isStreaming && message.content.isEmpty,
                    durationSeconds: message.metrics?.thinkingDurationSeconds,
                    autoExpand: autoExpandThinking,
                    l10n: l10n
                )
            }

            if !message.content.isEmpty {
                if message.isError {
                    Text(message.content)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    MarkdownMessageView(text: message.content, l10n: l10n)
                }
            } else if message.isStreaming && message.reasoning.isEmpty {
                HStack(spacing: 6) {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text(l10n.t("Đang kết nối Agent...", "Connecting to Agent..."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            if !message.isStreaming {
                HStack(spacing: 14) {
                    Button {
                        UIPasteboard.general.string = message.content
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.impactOccurred()
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copied = false
                        }
                    } label: {
                        Label(
                            copied ? l10n.copied : l10n.copy,
                            systemImage: copied ? "checkmark" : "doc.on.doc"
                        )
                        .font(.caption)
                        .foregroundStyle(copied ? Color.green : Color.secondary)
                    }
                    .buttonStyle(.plain)

                    if isLastAssistantMessage && canRegenerate {
                        Button(action: onRegenerate) {
                            Label(l10n.regenerate, systemImage: "arrow.clockwise")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    if let metrics = message.metrics {
                        Text(metricsFooter(metrics))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .contextMenu {
            Button {
                UIPasteboard.general.string = message.content
            } label: {
                Label(l10n.copy, systemImage: "doc.on.doc")
            }
            if isLastAssistantMessage && canRegenerate {
                Button(action: onRegenerate) {
                    Label(l10n.regenerate, systemImage: "arrow.clockwise")
                }
            }
            Button(role: .destructive, action: onDelete) {
                Label(l10n.delete, systemImage: "trash")
            }
        }
    }

    private func metricsFooter(_ metrics: MessageMetrics) -> String {
        var parts: [String] = [String(format: "%.1fs", metrics.durationSeconds)]
        if let completion = metrics.completionTokens {
            parts.append("\(completion) tok")
        }
        return parts.joined(separator: " • ")
    }
}

import SwiftUI

struct ComposerBarView: View {
    @Binding var text: String
    let isGenerating: Bool
    let queuedMessages: [String]
    let l10n: L10n
    let onSendOrQueue: () -> Void
    let onSteer: () -> Void
    let onStop: () -> Void
    let onRemoveQueued: (Int) -> Void

    @FocusState private var isFocused: Bool

    private var hasText: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 8) {
            if !queuedMessages.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "text.badge.plus")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                        Text("\(l10n.queuedBanner) (\(queuedMessages.count))")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    ForEach(Array(queuedMessages.enumerated()), id: \.offset) { index, item in
                        HStack(spacing: 8) {
                            Text(item)
                                .font(.caption)
                                .lineLimit(1)
                                .foregroundStyle(.primary)
                            Spacer()
                            Button {
                                onRemoveQueued(index)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(.tertiarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
            }

            HStack(alignment: .bottom, spacing: 8) {
                TextField(
                    isGenerating ? l10n.queuePlaceholder : l10n.inputPlaceholder,
                    text: $text,
                    axis: .vertical
                )
                .lineLimit(1...6)
                .focused($isFocused)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                if isGenerating {
                    if hasText {
                        Button(action: onSendOrQueue) {
                            Image(systemName: "text.badge.plus")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.accentColor)
                                .clipShape(Circle())
                        }
                        .accessibilityLabel(l10n.queueAction)

                        Button(action: onSteer) {
                            Image(systemName: "bolt.horizontal.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.orange)
                                .clipShape(Circle())
                        }
                        .accessibilityLabel(l10n.steerAction)
                    }

                    Button(action: onStop) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.red)
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Stop")
                } else {
                    Button {
                        onSendOrQueue()
                        isFocused = false
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(hasText ? Color.accentColor : Color.gray.opacity(0.35))
                            .clipShape(Circle())
                    }
                    .disabled(!hasText)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(Color(.systemBackground))
        .overlay(alignment: .top) {
            Divider()
        }
    }
}

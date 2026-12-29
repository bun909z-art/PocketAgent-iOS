import SwiftUI

struct SessionsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var searchText: String = ""
    @State private var renamingSession: ChatSession?
    @State private var renameDraft: String = ""

    var body: some View {
        NavigationStack {
            List {
                if !pinnedSessions.isEmpty {
                    Section(appState.l10n.t("Đã ghim", "Pinned")) {
                        ForEach(pinnedSessions) { session in
                            sessionRow(session)
                        }
                    }
                }

                Section(appState.l10n.t("Gần đây", "Recent")) {
                    if recentSessions.isEmpty {
                        Text(appState.l10n.t("Chưa có phiên nào khớp tìm kiếm.", "No matching sessions."))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(recentSessions) { session in
                            sessionRow(session)
                        }
                    }
                }
            }
            .searchable(
                text: $searchText,
                prompt: appState.l10n.t("Tìm theo tiêu đề hoặc nội dung...", "Search title or messages...")
            )
            .navigationTitle(appState.l10n.tabSessions)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        appState.createNewSession()
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(appState.l10n.newChat)
                }
            }
            .alert(
                appState.l10n.t("Đổi tên phiên", "Rename Session"),
                isPresented: Binding(
                    get: { renamingSession != nil },
                    set: { if !$0 { renamingSession = nil } }
                )
            ) {
                TextField(appState.l10n.t("Tên phiên", "Session title"), text: $renameDraft)
                Button(appState.l10n.cancel, role: .cancel) {
                    renamingSession = nil
                }
                Button(appState.l10n.save) {
                    if let target = renamingSession {
                        appState.renameSession(sessionID: target.id, title: renameDraft)
                    }
                    renamingSession = nil
                }
            }
        }
    }

    private var filteredSessions: [ChatSession] {
        let sorted = appState.sessions.sorted { $0.updatedAt > $1.updatedAt }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return sorted }
        return sorted.filter { session in
            session.title.lowercased().contains(query)
                || session.messages.contains(where: { $0.content.lowercased().contains(query) })
        }
    }

    private var pinnedSessions: [ChatSession] {
        filteredSessions.filter(\.isPinned)
    }

    private var recentSessions: [ChatSession] {
        filteredSessions.filter { !$0.isPinned }
    }

    private func agentFor(_ session: ChatSession) -> AgentProfile {
        appState.agents.first(where: { $0.id == session.agentID }) ?? appState.currentAgent
    }

    private func sessionRow(_ session: ChatSession) -> some View {
        let agent = agentFor(session)
        let isActive = appState.selectedSessionID == session.id

        return Button {
            appState.selectSession(session)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: agent.iconName)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(agent.accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(session.title.isEmpty ? appState.l10n.newChat : session.title)
                            .font(.subheadline.weight(isActive ? .bold : .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer()
                        Text(session.updatedAt, style: .relative)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    Text(session.previewText.isEmpty ? agent.tagline : session.previewText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Text(agent.shortBadge)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(agent.accentColor)
                        Text("• \(session.messages.count) \(appState.l10n.t("tin nhắn", "msgs"))")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                appState.togglePin(sessionID: session.id)
            } label: {
                Label(
                    session.isPinned ? appState.l10n.t("Bỏ ghim", "Unpin") : appState.l10n.t("Ghim", "Pin"),
                    systemImage: session.isPinned ? "pin.slash" : "pin"
                )
            }
            .tint(.orange)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                appState.deleteSession(sessionID: session.id)
            } label: {
                Label(appState.l10n.delete, systemImage: "trash")
            }

            Button {
                renameDraft = session.title
                renamingSession = session
            } label: {
                Label(appState.l10n.t("Đổi tên", "Rename"), systemImage: "pencil")
            }
            .tint(.blue)
        }
    }
}

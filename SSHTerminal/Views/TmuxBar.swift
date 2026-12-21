import SwiftUI

/// Toolbar bar for tmux controls: new session, detach, and a session picker.
struct TmuxBar: View {
    @ObservedObject var service: TmuxService

    /// Name used when creating a new session.
    var defaultSessionName: String = "main"

    var body: some View {
        HStack(spacing: 12) {
            Button {
                service.attachOrCreate(session: defaultSessionName)
            } label: {
                Label("New session", systemImage: "plus.square")
            }
            .buttonStyle(.bordered)

            Button {
                service.detach()
            } label: {
                Label("Detach", systemImage: "arrow.down.right.and.arrow.up.left")
            }
            .buttonStyle(.bordered)

            Menu {
                if service.sessions.isEmpty {
                    Text("No sessions")
                } else {
                    ForEach(service.sessions, id: \.self) { name in
                        Button(name) {
                            service.attachOrCreate(session: name)
                        }
                    }
                }

                Divider()

                Button {
                    service.refreshSessions()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            } label: {
                Label("Sessions", systemImage: "list.bullet.rectangle")
            }
            .buttonStyle(.bordered)

            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.bar)
    }
}

#Preview {
    TmuxBar(service: TmuxService.makePreviewService())
        .padding()
}

private extension TmuxService {
    static func makePreviewService() -> TmuxService {
        struct PreviewSender: CommandSending {
            func send(_ command: String) { print("sent: \(command)") }
        }
        let service = TmuxService(sender: PreviewSender())
        service.sessions = ["main", "build"]
        return service
    }
}

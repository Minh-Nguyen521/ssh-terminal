import Foundation
import SwiftUI

/// Protocol abstraction for sending raw bytes/commands over the SSH PTY.
/// NOTE: SSHManager already has `func send(_ command: String)` — it just needs
/// to declare conformance: `extension SSHManager: CommandSending {}`.
/// (That wire-up is done separately; see PHASE3_5_NOTES.md.)
protocol CommandSending {
    func send(_ command: String)
}

/// Manages tmux interaction over an SSH session.
@MainActor
final class TmuxService: ObservableObject {

    /// Receives raw commands (the connected SSHManager).
    private var sender: CommandSending

    /// Placeholder sender used at construction time before the SSH session exists.
    struct NoopSender: CommandSending {
        func send(_ command: String) {}
    }

    @Published var sessions: [String] = []

    /// tmux prefix key (Ctrl-B) as an escape sequence.
    private static let prefix = "\u{02}"

    init(sender: CommandSending = NoopSender()) {
        self.sender = sender
    }

    /// Swap in the real sender once the SSH session is connected.
    func setSender(_ sender: CommandSending) {
        self.sender = sender
    }

    // MARK: - Session lifecycle

    /// Attach to `session`, creating it if it doesn't exist (`tmux new -A -s`).
    func attachOrCreate(session: String) {
        sender.send("tmux new -A -s \(Self.escapeSessionName(session))\n")
    }

    /// Send a tmux command: prefix (Ctrl-B) followed by the command key(s).
    func sendTmuxCommand(_ cmd: String) {
        sender.send(Self.prefix + cmd)
    }

    /// Detach from the current tmux session (Ctrl-B then 'd').
    func detach() {
        sendTmuxCommand("d")
    }

    /// List known sessions. The raw `tmux list-sessions` output lands in the
    /// PTY stream; the app filters/parses it when rendering (see
    /// `parseSessions(from:)`), but we also re-read cached names here.
    func refreshSessions() {
        sender.send("tmux list-sessions\n")
    }

    // MARK: - Parsing

    /// Parse `tmux list-sessions` output lines like:
    ///   `main: 1 windows (created Mon Nov 24 10:00:00 2026)`
    /// Skips error lines such as `no server running on /tmp/tmux-501/default`.
    static func parseSessions(from output: String) -> [String] {
        var result: [String] = []
        for line in output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if trimmed.lowercased().contains("no server running") { continue }
            guard let colon = trimmed.firstIndex(of: ":") else { continue }
            let name = String(trimmed[..<colon]).trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            if !result.contains(name) {
                result.append(name)
            }
        }
        return result
    }

    // MARK: - Helpers

    private static func escapeSessionName(_ name: String) -> String {
        // Escape characters that would break the shell command.
        name.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: " ", with: "\\ ")
    }
}

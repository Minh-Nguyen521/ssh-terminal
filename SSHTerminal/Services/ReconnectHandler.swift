import Foundation

/// Abstraction over SSH connection so ReconnectHandler doesn't depend on
/// the concrete SSHManager type.
protocol SSHConnecting {
    func connect(host: String, port: Int, user: String, password: String) async
}

/// Holds the parameters of the last successful connection so the UI can
/// offer a "reconnect" action.
struct ReconnectHandler {
    struct ConnectionParams {
        var host: String
        var port: Int
        var user: String
    }

    private(set) var lastParams: ConnectionParams?

    private let keychain: KeychainStore

    init(keychain: KeychainStore = KeychainStore()) {
        self.keychain = keychain
    }

    mutating func recordConnection(host: String, port: Int, user: String) {
        lastParams = ConnectionParams(host: host, port: port, user: user)
    }

    mutating func clear() {
        lastParams = nil
    }

    /// Reads the saved password for the last connection (if any) from Keychain.
    func savedPassword() -> String? {
        guard let p = lastParams else { return nil }
        return keychain.readPassword(forHost: p.host, port: p.port, username: p.user)
    }

    /// Reconnects using the recorded params and saved password.
    /// Throws if no recorded params, no saved password, or the connection fails.
    func reconnect(using connect: (String, Int, String, String) async -> Void) async {
        guard let p = lastParams else { return }
        guard let password = keychain.readPassword(forHost: p.host, port: p.port, username: p.user) else { return }
        await connect(p.host, p.port, p.user, password)
    }

    enum ReconnectError: LocalizedError {
        case noPreviousConnection
        case noSavedPassword

        var errorDescription: String? {
            switch self {
            case .noPreviousConnection:
                return "No previous connection to reconnect to."
            case .noSavedPassword:
                return "No saved password found in Keychain for this host."
            }
        }
    }
}

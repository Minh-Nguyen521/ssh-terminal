import SwiftUI
import SwiftData

@main
struct SSHTerminalApp: App {
    @StateObject private var ssh = SSHManager()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                RootView(ssh: ssh)
            }
        }
        .modelContainer(for: HostProfile.self)
    }
}

struct RootView: View {
    @ObservedObject var ssh: SSHManager
    @State private var isConnected = false

    var body: some View {
        if isConnected {
            TerminalView(ssh: ssh, isConnected: $isConnected)
        } else {
            HostListView { profile, password in
                guard let password else { return }
                Task {
                    await ssh.connect(
                        host: profile.host,
                        port: profile.port,
                        user: profile.username,
                        password: password
                    )
                    if case .connected = ssh.state {
                        isConnected = true
                    }
                }
            }
        }
    }
}

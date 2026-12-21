import SwiftUI
import SwiftData

struct HostListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\HostProfile.lastUsedAt, order: .reverse)]) private var hosts: [HostProfile]

    private let keychain = KeychainStore()

    /// Called when the user taps a host. Provides the profile plus the
    /// password read from Keychain (nil if none saved).
    let onSelect: (HostProfile, String?) -> Void

    @State private var showingAddHost = false
    @State private var editingProfile: HostProfile?
    @State private var connectionError: String?

    var body: some View {
        NavigationStack {
            Group {
                if hosts.isEmpty {
                    ContentUnavailableView(
                        "No Saved Hosts",
                        systemImage: "server.rack",
                        description: Text("Tap + to add your first SSH host.")
                    )
                } else {
                    List {
                        ForEach(hosts) { host in
                            Button {
                                select(host)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(host.name)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text("\(host.username)@\(host.host):\(String(host.port))")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    delete(host)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                Button {
                                    editingProfile = host
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Hosts")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddHost = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showingAddHost) {
                AddHostView()
            }
            .sheet(item: $editingProfile) { profile in
                AddHostView(editingProfile: profile)
            }
            .alert("Connection Error", isPresented: Binding(
                get: { connectionError != nil },
                set: { _ in connectionError = nil }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(connectionError ?? "")
            }
        }
    }

    private func select(_ host: HostProfile) {
        if let password = keychain.readPassword(forHost: host.host, port: host.port, username: host.username) {
            host.lastUsedAt = Date()
            onSelect(host, password)
        } else {
            connectionError = "No password saved for this host. Edit the host to add one."
        }
    }

    private func delete(_ host: HostProfile) {
        try? keychain.delete(forHost: host.host, port: host.port, username: host.username)
        modelContext.delete(host)
        try? modelContext.save()
    }
}

import SwiftUI
import SwiftData

struct AddHostView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    /// Pass an existing profile to edit, or nil to create a new one.
    let editingProfile: HostProfile?

    let keychain = KeychainStore()

    @State private var name: String = ""
    @State private var host: String = ""
    @State private var port: String = "22"
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var errorMessage: String?
    @State private var showPassword = false

    init(editingProfile: HostProfile? = nil) {
        self.editingProfile = editingProfile
        if let p = editingProfile {
            _name = State(initialValue: p.name)
            _host = State(initialValue: p.host)
            _port = State(initialValue: String(p.port))
            _username = State(initialValue: p.username)
        }
    }

    private var trimmedHost: String { host.trimmingCharacters(in: .whitespaces) }
    private var trimmedUsername: String { username.trimmingCharacters(in: .whitespaces) }
    private var portNumber: Int? { Int(port.trimmingCharacters(in: .whitespaces)) }

    private func validate() -> String? {
        if trimmedHost.isEmpty { return "Host is required." }
        if trimmedUsername.isEmpty { return "Username is required." }
        if portNumber == nil { return "Port must be a number." }
        if let p = portNumber, p <= 0 || p > 65535 { return "Port must be between 1 and 65535." }
        if editingProfile == nil && password.isEmpty { return "Password is required." }
        return nil
    }

    private func save() {
        if let error = validate() {
            errorMessage = error
            return
        }
        guard let portNum = portNumber else { return }

        do {
            if let profile = editingProfile {
                profile.name = name.trimmingCharacters(in: .whitespaces).isEmpty
                    ? "\(trimmedUsername)@\(trimmedHost)" : name.trimmingCharacters(in: .whitespaces)
                profile.host = trimmedHost
                profile.port = portNum
                profile.username = trimmedUsername
                profile.lastUsedAt = Date()
                // Update stored password only if the user typed a new one
                if !password.isEmpty {
                    try keychain.save(password: password, forHost: trimmedHost, port: portNum, username: trimmedUsername)
                }
            } else {
                let displayName = name.trimmingCharacters(in: .whitespaces).isEmpty
                    ? "\(trimmedUsername)@\(trimmedHost)" : name.trimmingCharacters(in: .whitespaces)
                let profile = HostProfile(
                    name: displayName,
                    host: trimmedHost,
                    port: portNum,
                    username: trimmedUsername
                )
                modelContext.insert(profile)
                try keychain.save(password: password, forHost: trimmedHost, port: portNum, username: trimmedUsername)
            }
            try modelContext.save()
            dismiss()
        } catch {
            errorMessage = "Failed to save: \(error.localizedDescription)"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Connection") {
                    TextField("Name (optional)", text: $name)
                        .autocorrectionDisabled()
                    TextField("Host", text: $host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("Port", text: $port)
                        .keyboardType(.numberPad)
                    TextField("Username", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section(editingProfile == nil ? "Authentication" : "Password (leave blank to keep saved)") {
                    HStack {
                        Group {
                            if showPassword {
                                TextField("Password", text: $password)
                            } else {
                                SecureField("Password", text: $password)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        Button {
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.borderless)
                    }
                }
                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle(editingProfile == nil ? "Add Host" : "Edit Host")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                }
            }
        }
    }
}

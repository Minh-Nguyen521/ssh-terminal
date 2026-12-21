import SwiftUI

struct SettingsView: View {

    @AppStorage("fontSize") private var fontSize: Double = 13
    @AppStorage("theme") private var themeRaw: String = AppTheme.system.rawValue
    @AppStorage("defaultTmuxSession") private var defaultTmuxSession: String = "main"
    @AppStorage("autoAttachTmux") private var autoAttachTmux: Bool = false

    private var theme: Binding<AppTheme> {
        Binding(
            get: { AppTheme(rawValue: themeRaw) ?? .system },
            set: { themeRaw = $0.rawValue }
        )
    }

    var body: some View {
        Form {
            Section("Terminal") {
                VStack(alignment: .leading) {
                    LabeledContent("Font Size", value: "\(Int(fontSize)) pt")
                    Slider(value: $fontSize, in: 10...18, step: 1)
                }

                Picker("Theme", selection: theme) {
                    ForEach(AppTheme.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }
            }

            Section {
                TextField("Session name", text: $defaultTmuxSession)
                Toggle("Auto-attach tmux on connect", isOn: $autoAttachTmux)
            } header: {
                Text("tmux")
            } footer: {
                Text("When enabled, connections automatically run `tmux attach -t <session> || tmux new -s <session>`.")
            }

            Section {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")
            }
        }
        .navigationTitle("Settings")
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}

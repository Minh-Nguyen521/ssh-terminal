import SwiftUI
import SwiftTerm
import UIKit
import UniformTypeIdentifiers

// MARK: - UIKit wrapper for SwiftTerm

struct TerminalEmulatorView: UIViewRepresentable {
    /// Raw bytes -> SSH stdin
    let sendData: (Data) -> Void
    /// Terminal resize -> SSH window-change
    let sizeChanged: (Int, Int) -> Void
    /// Raw bytes from SSH stdout -> terminal; nil until SSHManager provides it
    let byteStream: AsyncStream<Data>?

    func makeUIView(context: Context) -> SwiftTerm.TerminalView {
        let terminal = SwiftTerm.TerminalView(frame: .zero)
        terminal.terminalDelegate = context.coordinator
        terminal.backgroundColor = .black
        terminal.tintColor = .white
        terminal.font = UIFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        terminal.becomeFirstResponder()

        if let stream = byteStream {
            context.coordinator.startReading(from: stream, terminal: terminal)
        }
        return terminal
    }

    func updateUIView(_ uiView: SwiftTerm.TerminalView, context: Context) {
        if let stream = byteStream, !context.coordinator.hasStarted {
            context.coordinator.startReading(from: stream, terminal: uiView)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(sendData: sendData, sizeChanged: sizeChanged)
    }

    final class Coordinator: NSObject, TerminalViewDelegate {
        private let sendData: (Data) -> Void
        private let sizeChanged: (Int, Int) -> Void
        private var readTask: Task<Void, Never>?
        private(set) var hasStarted = false

        init(sendData: @escaping (Data) -> Void, sizeChanged: @escaping (Int, Int) -> Void) {
            self.sendData = sendData
            self.sizeChanged = sizeChanged
        }

        func startReading(from stream: AsyncStream<Data>, terminal: SwiftTerm.TerminalView) {
            hasStarted = true
            readTask?.cancel()
            readTask = Task {
                for await data in stream {
                    guard !Task.isCancelled else { return }
                    terminal.feed(byteArray: [UInt8](data)[...])
                }
            }
        }

        // MARK: TerminalViewDelegate

        func send(source: SwiftTerm.TerminalView, data: ArraySlice<UInt8>) {
            sendData(Data(data))
        }

        func sizeChanged(source: SwiftTerm.TerminalView, newCols: Int, newRows: Int) {
            sizeChanged(newCols, newRows)
        }

        func scrolled(source: SwiftTerm.TerminalView, position: Double) {}

        func setTerminalTitle(source: SwiftTerm.TerminalView, title: String) {}

        func hostCurrentDirectoryUpdate(source: SwiftTerm.TerminalView, directory: String?) {}

        func requestOpenLink(source: SwiftTerm.TerminalView, link: String, params: [String: String]) {
            guard let url = URL(string: link) else { return }
            UIApplication.shared.open(url)
        }

        func bell(source: SwiftTerm.TerminalView) {
            UIDevice.current.playInputClick()
        }

        func clipboardCopy(source: SwiftTerm.TerminalView, content: Data) {
            UIPasteboard.general.setData(content, forPasteboardType: UTType.utf8PlainText.identifier)
        }

        func clipboardRead(source: SwiftTerm.TerminalView) -> Data? {
            UIPasteboard.general.data(forPasteboardType: UTType.utf8PlainText.identifier)
        }

        func iTermContent(source: SwiftTerm.TerminalView, content: ArraySlice<UInt8>) {}

        func rangeChanged(source: SwiftTerm.TerminalView, startY: Int, endY: Int) {}
    }
}

// MARK: - SwiftUI screen

struct TerminalView: View {
    @ObservedObject var ssh: SSHManager
    @Binding var isConnected: Bool

    @State private var byteStream: AsyncStream<Data>?
    @StateObject private var tmux = TmuxService(sender: TmuxService.NoopSender())

    var body: some View {
        VStack(spacing: 0) {
            TerminalEmulatorView(
                sendData: { ssh.send(data: $0) },
                sizeChanged: { cols, rows in ssh.resize(cols: cols, rows: rows) },
                byteStream: byteStream
            )
            .background(Color.black)
            TmuxBar(service: tmux, defaultSessionName: defaultTmuxSession)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .navigationTitle("Terminal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Đã kết nối")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
            ToolbarItemGroup(placement: .keyboard) {
                key("^C", data: [0x03])
                key("Esc", data: [0x1B])
                key("Tab", data: [0x09])
                key("↑", data: [0x1B, 0x5B, 0x41])
                key("↓", data: [0x1B, 0x5B, 0x42])
                key("←", data: [0x1B, 0x5B, 0x44])
                key("→", data: [0x1B, 0x5B, 0x43])
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Thoát") {
                    ssh.disconnect()
                    isConnected = false
                }
            }
        }
        .task {
            if byteStream == nil {
                byteStream = await ssh.byteOutput
            }
            if autoAttachTmux {
                tmux.attachOrCreate(session: defaultTmuxSession)
            }
        }
        .onAppear {
            tmux.setSender(ssh)
        }
        .onChange(of: ssh.output) { newValue in
            let parsed = TmuxService.parseSessions(from: newValue)
            if parsed != tmux.sessions {
                tmux.sessions = parsed
            }
        }
    }

    @AppStorage("defaultTmuxSession") private var defaultTmuxSession = "main"
    @AppStorage("autoAttachTmux") private var autoAttachTmux = true

    private func key(_ label: String, data: [UInt8]) -> some View {
        Button(label) {
            ssh.send(data: Data(data))
        }
        .buttonStyle(.bordered)
    }
}

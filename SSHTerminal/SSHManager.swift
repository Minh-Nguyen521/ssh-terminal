import Foundation
import Citadel
import NIOCore
import NIOSSH

enum SSHSessionState {
    case disconnected
    case connecting
    case connected
    case failed(String)
}

actor PTYShell {
    private var stdinWriter: TTYStdinWriter?
    private var outputContinuations: [UUID: AsyncStream<String>.Continuation] = [:]
    private var byteContinuations: [UUID: AsyncStream<Data>.Continuation] = [:]

    func attach(stdinWriter: TTYStdinWriter) {
        self.stdinWriter = stdinWriter
    }

    var output: AsyncStream<String> {
        AsyncStream { continuation in
            let id = UUID()
            outputContinuations[id] = continuation
            continuation.onTermination = { _ in
                Task { await self.removeContinuation(id) }
            }
        }
    }

    var byteOutput: AsyncStream<Data> {
        AsyncStream { continuation in
            let id = UUID()
            byteContinuations[id] = continuation
            continuation.onTermination = { _ in
                Task { await self.removeByteContinuation(id) }
            }
        }
    }

    private func removeContinuation(_ id: UUID) {
        outputContinuations[id] = nil
    }

    private func removeByteContinuation(_ id: UUID) {
        byteContinuations[id] = nil
    }

    func emitOutput(_ text: String) {
        for continuation in outputContinuations.values {
            continuation.yield(text)
        }
    }

    func emitBytes(_ data: Data) {
        for continuation in byteContinuations.values {
            continuation.yield(data)
        }
    }

    func finishOutput() {
        for continuation in outputContinuations.values {
            continuation.finish()
        }
        outputContinuations.removeAll()
        for continuation in byteContinuations.values {
            continuation.finish()
        }
        byteContinuations.removeAll()
    }

    func write(_ data: String) async throws {
        var buffer = ByteBuffer(bytes: Array(data.utf8))
        try await stdinWriter?.write(buffer)
    }

    func write(_ data: Data) async throws {
        var buffer = ByteBuffer(bytes: Array(data))
        try await stdinWriter?.write(buffer)
    }

    func resize(cols: Int, rows: Int) async throws {
        try await stdinWriter?.changeSize(cols: cols, rows: rows, pixelWidth: 0, pixelHeight: 0)
    }
}

@MainActor
final class SSHManager: ObservableObject {
    @Published var state: SSHSessionState = .disconnected
    @Published var output: String = ""

    private var client: SSHClient?
    private var shell = PTYShell()
    private var shellTask: Task<Void, Never>?
    private var outputBuffer: String = ""

    func connect(host: String, port: Int = 22, user: String, password: String) async {
        state = .connecting
        output = ""
        outputBuffer = ""

        do {
            let client = try await SSHClient.connect(
                host: host,
                port: port,
                authenticationMethod: .passwordBased(username: user, password: password),
                hostKeyValidator: .acceptAnything(),
                reconnect: .never
            )
            self.client = client
            await startShell(on: client)
            state = .connected
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    private func startShell(on client: SSHClient) async {
        let shell = self.shell
        let shellTask = Task {
            do {
                try await client.withPTY(
                    SSHChannelRequestEvent.PseudoTerminalRequest(
                        wantReply: true,
                        term: "xterm-256color",
                        terminalCharacterWidth: 90,
                        terminalRowHeight: 40,
                        terminalPixelWidth: 0,
                        terminalPixelHeight: 0,
                        terminalModes: .init([.ECHO: 1])
                    ),
                    environment: []
                ) { ttyOutput, ttyStdinWriter in
                    await shell.attach(stdinWriter: ttyStdinWriter)
                    for try await event in ttyOutput {
                        switch event {
                        case .stdout(let buffer), .stderr(let buffer):
                            guard let bytes = buffer.getBytes(at: buffer.readerIndex, length: buffer.readableBytes) else { continue }
                            let data = Data(bytes)
                            await shell.emitBytes(data)
                            if let text = String(data: data, encoding: .utf8) {
                                await shell.emitOutput(text)
                            }
                        }
                    }
                    await shell.finishOutput()
                }
                await MainActor.run {
                    if case .connected = self.state { self.state = .disconnected }
                }
            } catch {
                await MainActor.run {
                    self.state = .failed(error.localizedDescription)
                }
            }
        }
        self.shellTask = shellTask

        let stream = await shell.output
        Task { @MainActor in
            for await chunk in stream {
                appendOutput(chunk)
            }
        }
    }

    private func appendOutput(_ chunk: String) {
        guard !chunk.isEmpty else { return }
        outputBuffer += chunk
        if outputBuffer.count > 200_000 {
            outputBuffer = String(outputBuffer.suffix(200_000))
        }
        output = outputBuffer
    }

    /// Raw byte stream from the remote PTY, for feeding an emulator directly.
    var byteOutput: AsyncStream<Data> {
        get async {
            await shell.byteOutput
        }
    }

    func send(_ command: String) {
        let shell = self.shell
        Task {
            try? await shell.write(command)
        }
    }

    /// Sends raw bytes (control sequences, escape codes) to the remote PTY.
    func send(data: Data) {
        let shell = self.shell
        Task {
            try? await shell.write(data)
        }
    }

    func sendCtrlC() {
        send(data: Data([0x03]))
    }

    /// Sends a window-change request for the PTY.
    func resize(cols: Int, rows: Int) {
        let shell = self.shell
        Task {
            try? await shell.resize(cols: cols, rows: rows)
        }
    }

    func disconnect() {
        shellTask?.cancel()
        let client = self.client
        self.client = nil
        state = .disconnected
        Task {
            await shell.finishOutput()
            try? await client?.close()
        }
    }
}

extension SSHManager: CommandSending {}
extension SSHManager: SSHConnecting {}

import Foundation

/// Discovers SSH servers on the local network via Bonjour (`_ssh._tcp.`).
@MainActor
final class BonjourDiscovery: NSObject, ObservableObject {

    struct DiscoveredHost: Equatable, Identifiable {
        let id = UUID()
        let name: String
        let host: String
        let port: Int

        static func == (lhs: DiscoveredHost, rhs: DiscoveredHost) -> Bool {
            lhs.name == rhs.name && lhs.host == rhs.host && lhs.port == rhs.port
        }
    }

    @Published private(set) var discoveredHosts: [DiscoveredHost] = []
    @Published private(set) var isBrowsing = false

    private let browser = NetServiceBrowser()
    private var services: [NetService] = []

    override init() {
        super.init()
        browser.delegate = self
    }

    func start() {
        guard !isBrowsing else { return }
        isBrowsing = true
        browser.searchForServices(ofType: "_ssh._tcp.", inDomain: "local.")
    }

    func stop() {
        browser.stop()
        services.forEach { $0.delegate = nil }
        services.removeAll()
        isBrowsing = false
    }

    private func removeHost(matching service: NetService) {
        if let index = discoveredHosts.firstIndex(where: {
            $0.name == service.name
        }) {
            discoveredHosts.remove(at: index)
        }
    }
}

extension BonjourDiscovery: NetServiceBrowserDelegate {

    nonisolated func netServiceBrowser(_ browser: NetServiceBrowser,
                                       didFind service: NetService,
                                       moreComing: Bool) {
        Task { @MainActor in
            guard !self.services.contains(where: { $0 == service }) else { return }
            service.delegate = self
            self.services.append(service)
            service.resolve(withTimeout: 5.0)
        }
    }

    nonisolated func netServiceBrowser(_ browser: NetServiceBrowser,
                                       didRemove service: NetService,
                                       moreComing: Bool) {
        Task { @MainActor in
            self.services.removeAll { $0 == service }
            self.removeHost(matching: service)
        }
    }

    nonisolated func netServiceBrowserDidStopSearch(_ browser: NetServiceBrowser) {
        Task { @MainActor in
            self.isBrowsing = false
        }
    }

    nonisolated func netServiceBrowser(_ browser: NetServiceBrowser,
                                       didNotSearch errorDict: [String: NSNumber]) {
        Task { @MainActor in
            self.isBrowsing = false
        }
    }
}

extension BonjourDiscovery: NetServiceDelegate {

    nonisolated func netServiceDidResolveAddress(_ sender: NetService) {
        guard let host = sender.hostName,
              let data = sender.addresses?.first,
              let (hostIP, port) = Self.parseAddress(data) else { return }

        let entry = DiscoveredHost(name: sender.name,
                                   host: hostIP ?? host,
                                   port: port)

        Task { @MainActor in
            guard !self.discoveredHosts.contains(entry) else { return }
            self.discoveredHosts.append(entry)
        }
    }

    nonisolated func netService(_ sender: NetService,
                                didNotResolve errorDict: [String: NSNumber]) {
        Task { @MainActor in
            self.services.removeAll { $0 == sender }
        }
    }

    /// Extracts the IPv4/IPv6 address and port from a raw sockaddr.
    nonisolated private static func parseAddress(_ data: Data) -> (ip: String?, port: Int)? {
        return data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> (String?, Int)? in
            guard let base = raw.baseAddress else { return nil }
            let family = base.load(as: UInt8.self)
            switch Int32(family) {
            case AF_INET:
                guard raw.count >= MemoryLayout<sockaddr_in>.size else { return nil }
                let sock = base.assumingMemoryBound(to: sockaddr_in.self).pointee
                let port = Int(UInt16(bigEndian: sock.sin_port))
                var addr = sock.sin_addr
                var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                inet_ntop(AF_INET, &addr, &buf, socklen_t(INET_ADDRSTRLEN))
                return (String(cString: buf), port)
            case AF_INET6:
                guard raw.count >= MemoryLayout<sockaddr_in6>.size else { return nil }
                let sock = base.assumingMemoryBound(to: sockaddr_in6.self).pointee
                let port = Int(UInt16(bigEndian: sock.sin6_port))
                var addr = sock.sin6_addr
                var buf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
                inet_ntop(AF_INET6, &addr, &buf, socklen_t(INET6_ADDRSTRLEN))
                return (String(cString: buf), port)
            default:
                return nil
            }
        }
    }
}

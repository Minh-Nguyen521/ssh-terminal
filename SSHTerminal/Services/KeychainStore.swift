import Foundation
import Security

struct KeychainStore {
    static let service = "com.minh.sshterminal"

    private let service: String

    init(service: String = KeychainStore.service) {
        self.service = service
    }

    private func makeAttributes(account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    private func account(host: String, port: Int, username: String) -> String {
        "\(username)@\(host):\(port)"
    }

    // MARK: - CRUD

    func save(password: String, forHost host: String, port: Int, username: String) throws {
        let account = account(host: host, port: port, username: username)
        var attributes = makeAttributes(account: account)
        attributes[kSecValueData as String] = Data(password.utf8)

        // Delete existing item first to avoid errSecDuplicateItem
        SecItemDelete(makeAttributes(account: account) as CFDictionary)

        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }

    func readPassword(forHost host: String, port: Int, username: String) -> String? {
        var query = makeAttributes(account: account(host: host, port: port, username: username))
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func delete(forHost host: String, port: Int, username: String) throws {
        let status = SecItemDelete(makeAttributes(account: account(host: host, port: port, username: username)) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}

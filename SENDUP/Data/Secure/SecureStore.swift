import Foundation
import Security

/// Small key → data store for secrets (NFR-002). Production uses the Keychain; tests use memory.
protocol SecureStore: Sendable {
    func data(for key: String) -> Data?
    func set(_ data: Data?, for key: String)
}

extension SecureStore {
    func value<T: Decodable>(_ type: T.Type, for key: String) -> T? {
        data(for: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    func setValue<T: Encodable>(_ value: T?, for key: String) {
        set(value.flatMap { try? JSONEncoder().encode($0) }, for: key)
    }
}

/// Generic-password Keychain items, readable only while the device is unlocked and never
/// migrated to another device through backups (`…ThisDeviceOnly`).
struct KeychainStore: SecureStore {
    let service: String

    init(service: String = "mn.sendup.app.auth") { self.service = service }

    private func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key]
    }

    func data(for key: String) -> Data? {
        var query = query(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    func set(_ data: Data?, for key: String) {
        SecItemDelete(query(key) as CFDictionary)
        guard let data else { return }
        var item = query(key)
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }
}

/// Test and preview store.
final class InMemorySecureStore: SecureStore, @unchecked Sendable {
    private var storage: [String: Data] = [:]
    private let lock = NSLock()

    init() {}

    func data(for key: String) -> Data? { lock.withLock { storage[key] } }
    func set(_ data: Data?, for key: String) { lock.withLock { storage[key] = data } }
}

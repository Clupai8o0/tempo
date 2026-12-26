import Foundation
import Security
import TempoCore

/// One profile's tokens in the Keychain. They stay on this phone: no iCloud Keychain, and no use in a backup on another one.
struct Keychain: TokenVault {
    struct Fault: Error {
        let status: OSStatus
    }

    private static let service = "com.clupai.tempo.account"
    let profile: DeviceProfile.ID

    private var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: Self.service, kSecAttrAccount: profile]
    }

    func load() throws -> AccountTokens? {
        var query = item
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        switch status {
        case errSecSuccess:
            // Something unreadable is as good as nothing: the person signs in again.
            return (found as? Data).flatMap { try? JSONDecoder().decode(AccountTokens.self, from: $0) }
        case errSecItemNotFound:
            return nil
        default:
            throw Fault(status: status)
        }
    }

    func save(_ tokens: AccountTokens) throws {
        let values: [CFString: Any] = [
            kSecValueData: try JSONEncoder().encode(tokens), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(item as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(item.merging(values) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else {
            throw Fault(status: status)
        }
    }

    func clear() throws {
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw Fault(status: status)
        }
    }

    /// The Keychain outlives a deleted app. A fresh install starts with nobody signed in.
    static func clearAll() {
        SecItemDelete([kSecClass: kSecClassGenericPassword, kSecAttrService: service] as CFDictionary)
    }
}

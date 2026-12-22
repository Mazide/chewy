import Foundation
import Security
import Synchronization

/// A word this phone keeps through launches and through installing the app again. It is not copied to other devices.
nonisolated struct KeychainWord: Sendable {
    let service, account: String
    private var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account]
    }

    /// The keychain shows nothing now, for example before the phone is unlocked for the first time after a restart.
    /// That says nothing about whether there is a word.
    nonisolated struct Closed: Error {}

    /// `nil`: there is no such word.
    func read() throws -> String? {
        var query = item
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var found: CFTypeRef?
        switch SecItemCopyMatching(query as CFDictionary, &found) {
        case errSecSuccess: return (found as? Data).flatMap { String(data: $0, encoding: .utf8) }
        case errSecItemNotFound: return nil
        default: throw Closed()
        }
    }
    var kept: String? { try? read() }

    /// `nil` forgets the word. `false`: the keychain did not take it.
    @discardableResult func keep(_ word: String?) -> Bool {
        SecItemDelete(item as CFDictionary)
        guard let word else { return true }
        var entry = item
        entry[kSecValueData] = Data(word.utf8)
        entry[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(entry as CFDictionary, nil) == errSecSuccess
    }
}

/// The random name of this phone for the analysis server. By it the server counts the analyses of a day and finds
/// what to delete when the person takes everything back, even after the app was installed again.
nonisolated enum Installation {
    static let word = KeychainWord(service: "chewy.installation", account: "id")
    private static let known = Mutex<String?>(nil)

    /// Throws while the keychain is closed. A new name must not take the place of one that only cannot be read:
    /// what was sent under it could never be found again.
    @Sendable static func name() throws -> String? {
        try known.withLock { known in
            if let known { return known }
            var name = try word.read()
            if name.flatMap(UUID.init) == nil {
                name = UUID().uuidString
                guard word.keep(name) else { throw KeychainWord.Closed() }
            }
            known = name
            return name
        }
    }
}

import Foundation
import Security

/// A word this phone keeps through launches and through installing the app again. It is not copied to other devices.
nonisolated struct KeychainWord: Sendable {
    let service, account: String
    private var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account]
    }

    var kept: String? {
        var query = item
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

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
    static let id: String = {
        let word = KeychainWord(service: "chewy.installation", account: "id")
        if let kept = word.kept, UUID(uuidString: kept) != nil { return kept }
        let new = UUID().uuidString
        word.keep(new)
        return new
    }()
}

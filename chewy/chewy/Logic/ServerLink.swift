import Foundation
import Security

/// Where the analysis server is and the word that opens it.
nonisolated struct ServerLink: Equatable, Sendable {
    /// For example `https://mac.example.ts.net:8444`.
    let base: URL
    /// The server's shared secret, if it asks for one.
    let token: String?

    /// One line as the server's phone launcher prints it: `https://host:8444/#token=…`.
    /// A bare address has no token. Only this computer may be reached without TLS:
    /// anywhere else the photos and the token would travel in the open.
    init?(line: String) {
        let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = URLComponents(string: text), let scheme = parts.scheme?.lowercased(),
            let host = parts.host?.lowercased(), !host.isEmpty,
            parts.user == nil, parts.password == nil, parts.query == nil,
            parts.path.isEmpty || parts.path == "/"
        else { return nil }
        let local = host == "127.0.0.1" || host == "localhost"
        guard scheme == "https" || (scheme == "http" && local) else { return nil }
        var word: String?
        if let fragment = parts.fragment, !fragment.isEmpty {
            guard fragment.hasPrefix("token=") else { return nil }
            let value = String(fragment.dropFirst("token=".count))
            guard Self.isToken(value) else { return nil }
            word = value
        }
        var address = URLComponents()
        address.scheme = scheme
        address.host = host
        address.port = parts.port
        guard let base = address.url else { return nil }
        self.base = base
        token = word
    }

    /// The same line again, as it is kept.
    var line: String { base.absoluteString + (token.map { "/#token=" + $0 } ?? "") }
    /// What a screen may show: never the token.
    var name: String { base.host() ?? base.absoluteString }

    /// Nothing that could end a header or a URL early.
    private static func isToken(_ text: String) -> Bool {
        let allowed = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._~-"
        return (16...256).contains(text.count) && text.allSatisfy(allowed.contains)
    }
}

/// The link the person gave this phone lives in the keychain: it holds a secret,
/// it stays through launches, and it is not copied to other devices.
extension ServerLink {
    private static var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "chewy.analysis-server", kSecAttrAccount: "link"]
    }

    static var kept: ServerLink? {
        var query = item
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data,
            let line = String(data: data, encoding: .utf8)
        else { return nil }
        return ServerLink(line: line)
    }

    /// `nil` forgets the link. `false`: the keychain did not take it.
    @discardableResult static func keep(_ link: ServerLink?) -> Bool {
        SecItemDelete(item as CFDictionary)
        guard let link else { return true }
        var entry = item
        entry[kSecValueData] = Data(link.line.utf8)
        entry[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(entry as CFDictionary, nil) == errSecSuccess
    }
}

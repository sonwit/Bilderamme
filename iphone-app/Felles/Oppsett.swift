import Foundation
import Security

/// Adressen og tokenet til serveren, delt mellom appen og widgeten.
enum Oppsett {
    static let gruppe = "group.no.fugleramme.fugler"
    static let lager = UserDefaults(suiteName: gruppe)!
    static let mappe = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: gruppe)!

    static var adresse: URL? {
        guard let s = lager.string(forKey: "adresse"), !s.isEmpty else { return nil }
        return URL(string: s)
    }

    /// Godtar «192.168.1.10:8090» og full adresse, med eller uten skråstrek bak.
    static func settAdresse(_ tekst: String) {
        var s = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        if !s.isEmpty, !s.contains("://") { s = "http://" + s }
        lager.set(s, forKey: "adresse")
    }

    // Tokenet ligger i nøkkelringen. Widgeten henter også når telefonen er låst.
    private static let nokkel: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "fugleramme",
        kSecAttrAccount as String: "token",
        kSecAttrAccessGroup as String: gruppe,
    ]

    static var token: String {
        get {
            var sporring = nokkel
            sporring[kSecReturnData as String] = true
            var svar: AnyObject?
            guard SecItemCopyMatching(sporring as CFDictionary, &svar) == errSecSuccess,
                  let data = svar as? Data else { return "" }
            return String(decoding: data, as: UTF8.self)
        }
        set {
            SecItemDelete(nokkel as CFDictionary)
            guard !newValue.isEmpty else { return }
            var ny = nokkel
            ny[kSecValueData as String] = Data(newValue.utf8)
            ny[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(ny as CFDictionary, nil)
        }
    }
}

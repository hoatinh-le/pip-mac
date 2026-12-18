//
//  KeychainStore.swift
//  Pip
//
//  Stores API keys in the user's login Keychain as generic passwords
//  (service "io.github.hoatinh-le.pip.apikey"). Keys never leave this Mac
//  except in the request to their own provider, and are never logged.
//

import Foundation
import Security

struct KeychainStore {
    enum Account: String {
        case anthropic
    }

    enum KeychainError: Error {
        case unexpectedStatus(OSStatus)
    }

    /// The store the app uses. Tests use a separate service name.
    ///
    /// When the app is only hosting unit tests it must not read the user's real
    /// key: a fresh debug build has a new code signature, so macOS shows a
    /// Keychain access prompt that blocks launch until someone answers it.
    static let appKeys = KeychainStore(
        service: isHostingTests || isUICaptureRun ? "io.github.hoatinh-le.pip.apikey.test-host" : "io.github.hoatinh-le.pip.apikey"
    )

    /// DEBUG only: a scripted live UI capture (PIP_UI_CAPTURE=1, see
    /// App/UI/DebugUIHooks.swift) must not read the real key either, or the
    /// launch blocks on the same Keychain prompt.
    static var isUICaptureRun: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["PIP_UI_CAPTURE"] == "1"
        #else
        return false
        #endif
    }

    static var isHostingTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || ProcessInfo.processInfo.environment["XCTestBundlePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }

    let service: String

    private func baseQuery(for account: Account) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account.rawValue,
        ]
    }

    /// Saves (or replaces) the secret for this account.
    func save(_ secret: String, for account: Account) throws {
        let secretData = Data(secret.utf8)
        let updateStatus = SecItemUpdate(
            baseQuery(for: account) as CFDictionary,
            [kSecValueData as String: secretData] as CFDictionary
        )
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(updateStatus)
        }

        var addQuery = baseQuery(for: account)
        addQuery[kSecValueData as String] = secretData
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        addQuery[kSecAttrLabel as String] = "Pip: \(account.rawValue) API key"
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainError.unexpectedStatus(addStatus)
        }
    }

    /// Returns the secret, or nil when there is none.
    func read(_ account: Account) -> String? {
        var query = baseQuery(for: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let secretData = result as? Data else {
            return nil
        }
        return String(data: secretData, encoding: .utf8)
    }

    /// Removes the secret. Removing something that isn't there is fine.
    func delete(_ account: Account) throws {
        let status = SecItemDelete(baseQuery(for: account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }
}

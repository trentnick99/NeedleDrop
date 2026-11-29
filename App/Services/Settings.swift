import Foundation
import Observation
import Security

/// Stores the Claude API key in the iOS Keychain (never in the code or the repository).
enum Keychain {
    private static let service = "com.trentnick99.needledrop"
    private static let account = "claude-api-key"

    static func read() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func save(_ value: String) -> Bool {
        delete()
        guard !value.isEmpty, let data = value.data(using: .utf8) else { return true }
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

enum ClaudeModel: String, CaseIterable, Identifiable {
    case sonnet = "claude-sonnet-5-5"
    case haiku = "claude-haiku-5-5"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .sonnet: "Sonnet 5.5 — best matches"
        case .haiku: "Haiku 5.5 — cheaper"
        }
    }

    var costNote: String {
        switch self {
        case .sonnet: "About 10¢ per lookup."
        case .haiku: "About 4¢ per lookup."
        }
    }
}

@MainActor
@Observable
final class AppSettings {
    var apiKey: String {
        didSet { Keychain.save(apiKey.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    var model: ClaudeModel {
        didSet { UserDefaults.standard.set(model.rawValue, forKey: "model") }
    }

    var hasAPIKey: Bool { !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init() {
        apiKey = Keychain.read() ?? ""
        model = UserDefaults.standard.string(forKey: "model").flatMap(ClaudeModel.init(rawValue:)) ?? .sonnet
    }

    var finder: SceneFinder? {
        guard hasAPIKey else { return nil }
        return SceneFinder(client: ClaudeClient(apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
                                                model: model.rawValue))
    }
}

import Foundation
import Observation

/// In-app language selection. Keys are the English source strings.
@Observable
final class LanguageManager {
    static let shared = LanguageManager()

    struct Language: Identifiable, Hashable {
        let code: String
        let name: String
        var id: String { code }
    }

    static let supported: [Language] = [
        .init(code: "en", name: "English"),
        .init(code: "tr", name: "Türkçe"),
        .init(code: "de", name: "Deutsch"),
        .init(code: "fr", name: "Français"),
        .init(code: "es", name: "Español"),
        .init(code: "it", name: "Italiano"),
        .init(code: "pt-BR", name: "Português (Brasil)"),
        .init(code: "ru", name: "Русский"),
    ]

    private static let key = "appLanguage"

    /// nil = follow the system language.
    var selected: String? {
        didSet {
            UserDefaults.standard.set(selected, forKey: Self.key)
            bundle = Self.bundle(for: effectiveCode)
        }
    }

    @ObservationIgnored private(set) var bundle: Bundle = .main

    init() {
        selected = UserDefaults.standard.string(forKey: Self.key)
        bundle = Self.bundle(for: effectiveCode)
    }

    var effectiveCode: String {
        if let selected, Self.supported.contains(where: { $0.code == selected }) { return selected }
        let preferred = Bundle.preferredLocalizations(from: Self.supported.map(\.code), forPreferences: Locale.preferredLanguages)
        return preferred.first ?? "en"
    }

    var locale: Locale { Locale(identifier: effectiveCode) }

    private static func bundle(for code: String) -> Bundle {
        if let path = Bundle.main.path(forResource: code, ofType: "lproj"), let b = Bundle(path: path) { return b }
        return .main
    }
}

/// Localises `key` (English source text) into the language chosen in Settings.
func L(_ key: String, _ args: CVarArg...) -> String {
    let manager = LanguageManager.shared
    let format = manager.bundle.localizedString(forKey: key, value: key, table: nil)
    guard !args.isEmpty else { return format }
    return String(format: format, locale: manager.locale, arguments: args)
}

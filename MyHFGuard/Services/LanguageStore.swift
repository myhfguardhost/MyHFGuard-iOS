import Foundation
import Observation

/// The language chosen inside the app. Every page reads it, so a change shows everywhere at once.
@MainActor
@Observable
final class LanguageStore {
    static let shared = LanguageStore(defaults: AppConfig.isTesting ? UserDefaults(suiteName: "automatic-tests")! : .standard)

    private static let key = "appLanguage"
    private let defaults: UserDefaults
    private(set) var current: AppLanguage
    /// False until the patient picks a language on this phone.
    private(set) var isChosen: Bool

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: Self.key).flatMap(AppLanguage.init)
        current = saved ?? .english
        isChosen = saved != nil
    }

    func choose(_ language: AppLanguage) {
        current = language
        isChosen = true
        defaults.set(language.rawValue, forKey: Self.key)
    }

    /// Use the language saved in the patient's profile when none was picked on this phone.
    func adoptProfileLanguage(_ code: String?) {
        guard !isChosen, let language = code.flatMap(AppLanguage.init) else { return }
        current = language
    }
}

/// A text in all four languages, so a message already on screen follows a language change.
struct LocalText: Equatable {
    let en: String, ms: String, zh: String, ta: String

    init(_ en: String, _ ms: String, _ zh: String, _ ta: String) {
        self.en = en; self.ms = ms; self.zh = zh; self.ta = ta
    }

    @MainActor var text: String { LanguageStore.shared.current.text(en, ms, zh, ta) }

    static func + (a: LocalText, b: LocalText) -> LocalText {
        LocalText("\(a.en) \(b.en)", "\(a.ms) \(b.ms)", "\(a.zh)\(b.zh)", "\(a.ta) \(b.ta)")
    }
}

/// Shorthand for a text in the current language.
@MainActor
func tr(_ en: String, _ ms: String, _ zh: String, _ ta: String) -> String {
    LanguageStore.shared.current.text(en, ms, zh, ta)
}

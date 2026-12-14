import Foundation

/// Preferences live in the keyboard's own sandbox. Only explicitly saved words persist.
struct KeyboardPreferences {
    private let storage = UserDefaults.standard

    var corrections: Bool {
        get { storage.object(forKey: "corrections") as? Bool ?? true }
        nonmutating set { storage.set(newValue, forKey: "corrections") }
    }
    var capitals: Bool {
        get { storage.object(forKey: "capitals") as? Bool ?? true }
        nonmutating set { storage.set(newValue, forKey: "capitals") }
    }
    var feedback: Bool {
        get { storage.bool(forKey: "feedback") }
        nonmutating set { storage.set(newValue, forKey: "feedback") }
    }
    var personal: [String] {
        get { storage.stringArray(forKey: "personal") ?? [] }
        nonmutating set { storage.set(Array(newValue.suffix(500)), forKey: "personal") }
    }
}

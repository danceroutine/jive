import Foundation
import Observation

/// The app is the only writer. Publish a complete file before changing any visible switches.
@MainActor @Observable
final class KeyboardSettingsStore {
    private let file: URL?
    private let local: UserDefaults
    private(set) var preferences: KeyboardPreferences
    var saveFailed = false

    init(file: URL? = KeyboardPreferences.sharedFile, local: UserDefaults = .standard) {
        self.file = file
        self.local = local
        if let existing = KeyboardPreferences.read(from: file) {
            preferences = existing
        } else {
            var initial = KeyboardPreferences()
            // Preserve switches set in the app before it used an App Group.
            for option in KeyboardPreferences.Option.allCases {
                initial[option] = local.object(forKey: option.rawValue) as? Bool ?? option.defaultValue
            }
            preferences = initial
            if let file, !FileManager.default.fileExists(atPath: file.path) {
                publish(initial)
            }
        }
    }

    func set(_ option: KeyboardPreferences.Option, enabled: Bool) {
        var next = preferences
        next[option] = enabled
        publish(next)
    }

    func forgetWords() {
        var next = preferences
        next.forgetWordsRequest = UUID()
        publish(next)
    }

    private func publish(_ next: KeyboardPreferences) {
        do {
            guard let file else { throw CocoaError(.fileNoSuchFile) }
            try JSONEncoder().encode(next).write(to: file, options: .atomic)
            SavedWords(storage: local).applyReset(next.forgetWordsRequest)
            preferences = next
            saveFailed = false
        } catch {
            saveFailed = true
        }
    }
}

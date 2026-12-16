import Foundation

/// Only the containing app publishes this snapshot. The keyboard can read it without Full Access.
struct KeyboardPreferences: Codable, Equatable {
    static let attribution = "Powered by FUTO Swipe"
    static let sharedFile = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: "group.com.dumplingtechnologies.jive"
    )?.appending(path: "KeyboardPreferences.json")

    enum Option: String, CaseIterable {
        case swipeAssistance, corrections, capitals, feedback

        var title: String {
            switch self {
            case .swipeAssistance: "Swipe Assistance"
            case .corrections: "Auto-Correction"
            case .capitals: "Auto-Capitalization"
            case .feedback: "Haptics"
            }
        }

        var defaultValue: Bool { self != .feedback }
    }

    private var options: [String: Bool] = [:]
    var forgetWordsRequest: UUID?

    subscript(option: Option) -> Bool {
        get { options[option.rawValue] ?? option.defaultValue }
        set { options[option.rawValue] = newValue }
    }

    static func read(from file: URL?) -> Self? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }
}

/// The shared file never contains words. Each keyboard acknowledges a reset in its own sandbox.
struct SavedWords {
    let storage: UserDefaults

    init(storage: UserDefaults = .standard) {
        self.storage = storage
    }

    var personal: [String] {
        get { storage.stringArray(forKey: "personal") ?? [] }
        nonmutating set { storage.set(Array(newValue.suffix(500)), forKey: "personal") }
    }

    func applyReset(_ request: UUID?) {
        guard let request, storage.string(forKey: "lastWordReset") != request.uuidString else { return }
        storage.removeObject(forKey: "personal")
        storage.set(request.uuidString, forKey: "lastWordReset")
    }
}

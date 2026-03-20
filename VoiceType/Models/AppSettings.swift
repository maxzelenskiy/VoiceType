import Foundation

@Observable
final class AppSettings {
    enum Language: String, CaseIterable {
        case auto = "auto"
        case russian = "ru"
        case english = "en"

        var displayName: String {
            switch self {
            case .auto: "Auto-detect"
            case .russian: "Русский"
            case .english: "English"
            }
        }
    }

    var language: Language {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }

    var postProcessingEnabled: Bool {
        didSet { UserDefaults.standard.set(postProcessingEnabled, forKey: "postProcessingEnabled") }
    }

    var launchAtLogin: Bool {
        didSet { UserDefaults.standard.set(launchAtLogin, forKey: "launchAtLogin") }
    }

    // Hotkey modifiers stored as raw values
    var hotkeyKeyCode: UInt16 {
        didSet { UserDefaults.standard.set(Int(hotkeyKeyCode), forKey: "hotkeyKeyCode") }
    }

    var hotkeyModifiers: UInt64 {
        didSet { UserDefaults.standard.set(hotkeyModifiers, forKey: "hotkeyModifiers") }
    }

    init() {
        let defaults = UserDefaults.standard
        self.language = Language(rawValue: defaults.string(forKey: "language") ?? "auto") ?? .auto
        self.postProcessingEnabled = defaults.object(forKey: "postProcessingEnabled") as? Bool ?? true
        self.launchAtLogin = defaults.bool(forKey: "launchAtLogin")
        // Default: Option (0x3A = 58) key code for Space is 49, modifier flag for Option
        self.hotkeyKeyCode = UInt16(defaults.object(forKey: "hotkeyKeyCode") as? Int ?? 49) // Space
        self.hotkeyModifiers = defaults.object(forKey: "hotkeyModifiers") as? UInt64 ?? 0x00080000 // Option
    }
}

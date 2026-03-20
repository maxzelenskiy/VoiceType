import SwiftUI
import Carbon.HIToolbox

struct SettingsView: View {
    @Bindable var appState: AppState
    @State private var apiKeyText = ""
    @State private var hasAPIKey = false
    @State private var isRecordingHotkey = false
    @State private var showAPIKeyField = false

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gear") }

            apiTab
                .tabItem { Label("API", systemImage: "key") }
        }
        .frame(width: 450, height: 350)
        .onAppear {
            hasAPIKey = KeychainHelper.getAPIKey() != nil
        }
    }

    private var generalTab: some View {
        Form {
            Section("Voice Recognition") {
                Picker("Language", selection: $appState.settings.language) {
                    ForEach(AppSettings.Language.allCases, id: \.self) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }

                Toggle("Post-process with LLM", isOn: $appState.settings.postProcessingEnabled)
                    .help("Fix punctuation and formatting after transcription")
            }

            Section("Hotkey") {
                HStack {
                    Text("Current:")
                        .foregroundStyle(.secondary)
                    Text(hotkeyDisplayName)
                        .fontWeight(.medium)
                    Spacer()
                    Button(isRecordingHotkey ? "Press keys..." : "Change") {
                        appState.hotkeyManager.pause()
                        isRecordingHotkey = true
                    }
                    .disabled(isRecordingHotkey)
                }
                .background {
                    if isRecordingHotkey {
                        HotkeyRecorderView { keyCode, modifiers in
                            appState.settings.hotkeyKeyCode = keyCode
                            appState.settings.hotkeyModifiers = modifiers
                            appState.hotkeyManager.updateHotkey(keyCode: keyCode, modifiers: modifiers)
                            appState.hotkeyManager.resume()
                            isRecordingHotkey = false
                        } onCancel: {
                            appState.hotkeyManager.resume()
                            isRecordingHotkey = false
                        }
                        .frame(width: 0, height: 0)
                    }
                }
                Text("Hold to record, release to transcribe and paste")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("System") {
                Toggle("Launch at login", isOn: $appState.settings.launchAtLogin)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private var apiTab: some View {
        Form {
            Section("OpenAI API Key") {
                if hasAPIKey && !showAPIKeyField {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("API key configured")
                                .fontWeight(.medium)
                            Text("Connected to OpenAI")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Replace") {
                            showAPIKeyField = true
                        }
                        Button("Remove") {
                            KeychainHelper.deleteAPIKey()
                            hasAPIKey = false
                            apiKeyText = ""
                        }
                        .foregroundStyle(.red)
                    }
                } else {
                    SecureField("Enter API key", text: $apiKeyText)
                        .onSubmit { saveAPIKey() }

                    HStack {
                        Button("Save API Key") { saveAPIKey() }
                            .disabled(apiKeyText.isEmpty)
                        if showAPIKeyField {
                            Button("Cancel") {
                                showAPIKeyField = false
                                apiKeyText = ""
                            }
                        }
                    }
                }
            }

            Section("Info") {
                Text("Uses Whisper for transcription ($0.006/min)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Uses GPT-4o-mini for post-processing (when enabled)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Link("Get API key at platform.openai.com",
                     destination: URL(string: "https://platform.openai.com/api-keys")!)
                    .font(.caption)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func saveAPIKey() {
        guard !apiKeyText.isEmpty else { return }
        KeychainHelper.saveAPIKey(apiKeyText)
        hasAPIKey = true
        showAPIKeyField = false
        apiKeyText = ""
    }

    private var hotkeyDisplayName: String {
        var parts: [String] = []
        let mods = appState.settings.hotkeyModifiers
        if mods & UInt64(CGEventFlags.maskControl.rawValue) != 0 { parts.append("⌃") }
        if mods & UInt64(CGEventFlags.maskAlternate.rawValue) != 0 { parts.append("⌥") }
        if mods & UInt64(CGEventFlags.maskShift.rawValue) != 0 { parts.append("⇧") }
        if mods & UInt64(CGEventFlags.maskCommand.rawValue) != 0 { parts.append("⌘") }
        parts.append(keyCodeName(appState.settings.hotkeyKeyCode))
        return parts.joined(separator: " + ")
    }

    private func keyCodeName(_ keyCode: UInt16) -> String {
        let names: [UInt16: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X",
            8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R",
            16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6",
            23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0",
            30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P",
            36: "Return", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";",
            42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".",
            48: "Tab", 49: "Space", 50: "`", 51: "Delete",
            53: "Escape",
            96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8",
            101: "F9", 103: "F11", 105: "F13", 107: "F14",
            109: "F10", 111: "F12", 113: "F15",
            115: "Home", 116: "Page Up", 117: "Forward Delete",
            118: "F4", 119: "End", 120: "F2", 121: "Page Down", 122: "F1",
            123: "←", 124: "→", 125: "↓", 126: "↑",
        ]
        return names[keyCode] ?? "Key \(keyCode)"
    }
}

struct HotkeyRecorderView: NSViewRepresentable {
    let onRecord: (UInt16, UInt64) -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> HotkeyCapture {
        let view = HotkeyCapture(onRecord: onRecord, onCancel: onCancel)
        DispatchQueue.main.async {
            view.window?.makeFirstResponder(view)
        }
        return view
    }

    func updateNSView(_ nsView: HotkeyCapture, context: Context) {}
}

final class HotkeyCapture: NSView {
    let onRecord: (UInt16, UInt64) -> Void
    let onCancel: () -> Void
    private var currentModifiers: UInt64 = 0

    init(onRecord: @escaping (UInt16, UInt64) -> Void, onCancel: @escaping () -> Void) {
        self.onRecord = onRecord
        self.onCancel = onCancel
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            onCancel()
            return
        }
        let flags = UInt64(event.modifierFlags.rawValue)
        let mask = CGEventFlags.maskControl.rawValue |
            CGEventFlags.maskAlternate.rawValue |
            CGEventFlags.maskShift.rawValue |
            CGEventFlags.maskCommand.rawValue
        onRecord(event.keyCode, flags & mask)
    }

    override func flagsChanged(with event: NSEvent) {
        let flags = UInt64(event.modifierFlags.rawValue)
        let mask = CGEventFlags.maskControl.rawValue |
            CGEventFlags.maskAlternate.rawValue |
            CGEventFlags.maskShift.rawValue |
            CGEventFlags.maskCommand.rawValue
        currentModifiers = flags & mask
    }
}

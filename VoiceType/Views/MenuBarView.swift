import SwiftUI

struct MenuBarView: View {
    let appState: AppState

    var body: some View {
        if !appState.hasAccessibility {
            Button("Grant Accessibility Access...") {
                HotkeyManager.checkAccessibility(prompt: true)
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                    NSWorkspace.shared.open(url)
                }
            }
            .foregroundStyle(.orange)
            Text("Hotkeys require Accessibility permission")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if appState.isRecording {
            Text("Recording...")
                .foregroundStyle(.red)
        } else if appState.isProcessing {
            Text("Processing...")
        } else {
            Text("Ready — \(hotkeyDisplayName) to record")
        }

        Divider()

        if let text = appState.lastTranscription {
            Text("Last: \(text.prefix(60))\(text.count > 60 ? "..." : "")")
                .font(.caption)
        }

        if let error = appState.lastError {
            Text("Error: \(error)")
                .foregroundStyle(.red)
                .font(.caption)
        }

        Divider()

        Button("Settings...") {
            NSApplication.shared.activate(ignoringOtherApps: true)
            if #available(macOS 14, *) {
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            } else {
                NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
            }
            // Bring settings window to front after a brief delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                for window in NSApplication.shared.windows {
                    if window.title.contains("Settings") || window.title.contains("Preferences") || window.identifier?.rawValue == "com_apple_SwiftUI_Settings_window" {
                        window.makeKeyAndOrderFront(nil)
                        window.orderFrontRegardless()
                        break
                    }
                }
            }
        }

        Button("Quit") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private var hotkeyDisplayName: String {
        var parts: [String] = []
        let mods = appState.settings.hotkeyModifiers
        if mods & UInt64(CGEventFlags.maskControl.rawValue) != 0 { parts.append("⌃") }
        if mods & UInt64(CGEventFlags.maskAlternate.rawValue) != 0 { parts.append("⌥") }
        if mods & UInt64(CGEventFlags.maskShift.rawValue) != 0 { parts.append("⇧") }
        if mods & UInt64(CGEventFlags.maskCommand.rawValue) != 0 { parts.append("⌘") }

        let keyNames: [UInt16: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X",
            8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R",
            16: "Y", 17: "T", 31: "O", 32: "U", 34: "I", 35: "P",
            36: "Return", 37: "L", 38: "J", 40: "K", 45: "N", 46: "M",
            48: "Tab", 49: "Space", 53: "Esc",
        ]
        parts.append(keyNames[appState.settings.hotkeyKeyCode] ?? "Key \(appState.settings.hotkeyKeyCode)")
        return parts.joined(separator: "")
    }
}

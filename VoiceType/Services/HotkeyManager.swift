import Cocoa
import Carbon.HIToolbox

final class HotkeyManager {
    var onKeyDown: (() -> Void)?
    var onKeyUp: (() -> Void)?
    var onAccessibilityGranted: (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isKeyHeld = false

    // Default: Option + Space
    private var targetKeyCode: UInt16 = 49 // Space
    private var targetModifiers: UInt64 = 0x00080000 // Option

    /// Returns true if Accessibility access is granted, false otherwise.
    /// When `prompt` is true, shows the system dialog asking the user to grant access.
    @discardableResult
    static func checkAccessibility(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func register(settings: AppSettings? = nil) {
        if let settings {
            targetKeyCode = settings.hotkeyKeyCode
            targetModifiers = settings.hotkeyModifiers
        }

        // Prompt for Accessibility on first launch, then check silently
        if !HotkeyManager.checkAccessibility(prompt: true) {
            print("Accessibility permission not granted yet. Waiting...")
            // Poll until permission is granted (user may toggle it in System Settings)
            pollForAccessibility()
            return
        }

        createEventTap()
    }

    private func pollForAccessibility() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            if HotkeyManager.checkAccessibility(prompt: false) {
                self?.onAccessibilityGranted?()
                self?.createEventTap()
            } else {
                self?.pollForAccessibility()
            }
        }
    }

    private func createEventTap() {
        // Don't recreate if already active
        if eventTap != nil { return }

        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue) | (1 << CGEventType.flagsChanged.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: { proxy, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else { return Unmanaged.passRetained(event) }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
                return manager.handleEvent(proxy: proxy, type: type, event: event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            print("Failed to create event tap even after Accessibility was granted. Retrying...")
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                self?.createEventTap()
            }
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        print("Event tap created successfully. Hotkey is active.")
    }

    func updateHotkey(keyCode: UInt16, modifiers: UInt64) {
        targetKeyCode = keyCode
        targetModifiers = modifiers
    }

    func pause() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
    }

    func resume() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    func unregister() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        isKeyHeld = false
    }

    private func handleEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // Re-enable tap if disabled by system
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passRetained(event)
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let modifierFlags = event.flags.rawValue

        // Check if this is our hotkey
        let modifiersMatch = (modifierFlags & targetModifiers) == targetModifiers
        let keyMatches = keyCode == targetKeyCode

        if type == .keyDown && keyMatches && modifiersMatch {
            if !isKeyHeld {
                isKeyHeld = true
                DispatchQueue.main.async { [weak self] in
                    self?.onKeyDown?()
                }
            }
            return nil // Consume the event
        }

        if type == .keyUp && keyCode == targetKeyCode && isKeyHeld {
            isKeyHeld = false
            DispatchQueue.main.async { [weak self] in
                self?.onKeyUp?()
            }
            return nil // Consume the event
        }

        // If modifier key is released while held, also trigger keyUp
        if type == .flagsChanged && isKeyHeld {
            let modStillHeld = (modifierFlags & targetModifiers) == targetModifiers
            if !modStillHeld {
                isKeyHeld = false
                DispatchQueue.main.async { [weak self] in
                    self?.onKeyUp?()
                }
            }
        }

        return Unmanaged.passRetained(event)
    }
}

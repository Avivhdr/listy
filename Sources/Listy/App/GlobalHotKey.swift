import Cocoa
import Carbon.HIToolbox

// =============================================
// GlobalHotKey
// =============================================
//
// Registers one of Listy's global shortcuts (open the list, quick add) with Carbon's Hot Key Manager so it fires
// system-wide — even while another app is frontmost, or a full-screen space is active — without
// requesting Accessibility/Input Monitoring permission. `NSEvent.addGlobalMonitorForEvents` can
// watch key events app-wide too, but macOS gates *that* API behind Input Monitoring consent;
// `RegisterEventHotKey` is the older, permission-free mechanism launcher-style utilities have
// used for exactly this since Carbon, and it's still fully supported.
//
// Thin OS glue only: the combo itself (`KeyCombo`, Model/) is what's unit-tested. Each instance
// owns one combo under its own hot key id, and its handler passes on presses that belong to a
// sibling instance, so several can be registered at once.
final class GlobalHotKey {
    /// Fired on the main thread whenever the registered combo is pressed.
    var onPress: (() -> Void)?

    private static var nextHotKeyID: UInt32 = 1
    private let hotKeyID: UInt32
    private let signature: FourCharCode = GlobalHotKey.makeSignature()

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    init() {
        hotKeyID = GlobalHotKey.nextHotKeyID
        GlobalHotKey.nextHotKeyID += 1
    }

    /// Registers `combo`, replacing any combo this instance previously registered. Returns false
    /// when the system refuses it, which usually means another app already holds that combo.
    @discardableResult
    func register(_ combo: KeyCombo) -> Bool {
        unregister()

        var eventSpec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: OSType(kEventHotKeyPressed))
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, eventRef, userData in
            guard let userData, let eventRef else { return noErr }
            var pressedID = EventHotKeyID()
            GetEventParameter(eventRef, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &pressedID)
            let hotKey = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
            // Another instance's combo: let the event travel on to that instance's handler.
            guard pressedID.id == hotKey.hotKeyID else { return OSStatus(eventNotHandledErr) }
            DispatchQueue.main.async { hotKey.onPress?() }
            return noErr
        }, 1, &eventSpec, selfPtr, &eventHandler)

        let id = EventHotKeyID(signature: signature, id: hotKeyID)
        let status = RegisterEventHotKey(combo.keyCode, combo.carbonModifierMask, id,
                                         GetApplicationEventTarget(), 0, &hotKeyRef)
        return status == noErr
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
        if let eventHandler { RemoveEventHandler(eventHandler) }
        eventHandler = nil
    }

    deinit { unregister() }

    /// "Lsty" as a four-char code — Carbon hot keys are namespaced by signature, so this app's
    /// registration can't collide with another app's Hot Key Manager entry.
    private static func makeSignature() -> FourCharCode {
        "Lsty".utf8.reduce(FourCharCode(0)) { ($0 << 8) + FourCharCode($1) }
    }
}

private extension KeyCombo {
    /// This combo's modifiers as Carbon's bitmask (`cmdKey`, `optionKey`, `controlKey`,
    /// `shiftKey`), the form `RegisterEventHotKey` requires.
    var carbonModifierMask: UInt32 {
        var mask: UInt32 = 0
        if modifiers.contains(.control) { mask |= UInt32(controlKey) }
        if modifiers.contains(.option) { mask |= UInt32(optionKey) }
        if modifiers.contains(.shift) { mask |= UInt32(shiftKey) }
        if modifiers.contains(.command) { mask |= UInt32(cmdKey) }
        return mask
    }
}

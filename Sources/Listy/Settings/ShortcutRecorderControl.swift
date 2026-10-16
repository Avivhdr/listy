import Cocoa
import Carbon.HIToolbox

// =============================================
// ShortcutRecorderControl
// =============================================
//
// A minimal, in-house "click, then press keys" recorder for a global shortcut (open the list,
// quick add). AppKit has no built-in equivalent. Clicking arms a local key-event monitor; the next key press
// that carries at least one modifier becomes the new combo, and Escape (or closing the Settings
// window mid-capture) cancels back to whatever was showing before. A bare key with no modifier is
// ignored rather than accepted — a *global* hotkey with no modifier would swallow that key
// system-wide, in every app, which is never what a "shortcut" should mean.

final class ShortcutRecorderControl: NSButton {
    /// Fired with the newly captured combo once a valid (modifier + key) press lands. Not fired
    /// on cancel — Escape and a closed window both just revert the display.
    var onCapture: ((KeyCombo) -> Void)?

    private var isRecording = false
    private var monitor: Any?
    /// The window recording started in, so a close mid-capture can be un-observed even though
    /// `self.window` may already be nil by the time the notification's handler runs.
    private var observedWindow: NSWindow?
    private var combo: KeyCombo = .openListDefault

    init() {
        super.init(frame: .zero)
        bezelStyle = .rounded
        setButtonType(.momentaryPushIn)
        target = self
        action = #selector(beginRecording)
        translatesAutoresizingMaskIntoConstraints = false
        render()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit { endRecording() }

    /// Show `combo` without entering recording mode — Settings calls this to seed the control
    /// from the current snapshot, or to restore it after a "Default" tap.
    func setCombo(_ combo: KeyCombo) {
        guard !isRecording else { return }
        self.combo = combo
        render()
    }

    @objc private func beginRecording() {
        guard !isRecording, let window = window else { return }
        isRecording = true
        observedWindow = window
        title = "Press keys…"

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self = self else { return event }
            if event.keyCode == UInt16(kVK_Escape) {
                self.endRecording()
                self.render()
                return nil   // swallow the Escape that cancelled recording
            }
            let modifiers = ShortcutRecorderControl.modifiers(from: event.modifierFlags)
            guard !modifiers.isEmpty else { return nil }   // a bare key: ignore, keep listening
            let captured = KeyCombo(keyCode: UInt32(event.keyCode),
                                    modifiers: modifiers,
                                    keyGlyph: ShortcutRecorderControl.glyph(for: event))
            self.combo = captured
            self.endRecording()
            self.render()
            self.onCapture?(captured)
            return nil   // swallow the key itself — it's being captured, not typed
        }

        NotificationCenter.default.addObserver(self, selector: #selector(handleWindowWillClose),
                                                name: NSWindow.willCloseNotification, object: window)
    }

    /// The Settings window closing mid-capture is a cancel, same as Escape — otherwise the local
    /// monitor would keep swallowing every keystroke in the app once the window (and this control
    /// along with it) is gone.
    @objc private func handleWindowWillClose() {
        endRecording()
        render()
    }

    private func endRecording() {
        guard isRecording else { return }
        isRecording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if let observedWindow {
            NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification,
                                                       object: observedWindow)
        }
        observedWindow = nil
    }

    private func render() { title = combo.displayString }

    private static func modifiers(from flags: NSEvent.ModifierFlags) -> KeyModifiers {
        var result: KeyModifiers = []
        if flags.contains(.control) { result.insert(.control) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.shift) { result.insert(.shift) }
        if flags.contains(.command) { result.insert(.command) }
        return result
    }

    /// A best-effort display glyph for the captured key: its own unmodified character, upper-
    /// cased, or a named fallback for keys that produce no printable character.
    private static func glyph(for event: NSEvent) -> String {
        if let named = namedGlyphs[event.keyCode] { return named }
        let chars = event.charactersIgnoringModifiers?.uppercased()
        return (chars?.isEmpty == false) ? chars! : "?"
    }

    /// Keys AppKit renders as blank or a control character via `charactersIgnoringModifiers` —
    /// arrows and the handful of editing keys someone might reasonably pick get a real glyph.
    private static let namedGlyphs: [UInt16: String] = [
        UInt16(kVK_LeftArrow): "\u{2190}", UInt16(kVK_RightArrow): "\u{2192}",
        UInt16(kVK_UpArrow): "\u{2191}", UInt16(kVK_DownArrow): "\u{2193}",
        UInt16(kVK_Space): "Space", UInt16(kVK_Tab): "\u{21E5}",
        UInt16(kVK_Delete): "\u{232B}", UInt16(kVK_Return): "\u{21A9}",
    ]
}

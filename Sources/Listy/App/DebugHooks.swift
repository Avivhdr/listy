#if DEBUG
import Cocoa

// =============================================
// DebugHooks (Debug builds only)
// =============================================
//
// Drives the running app from a terminal without Accessibility or Screen Recording permission,
// so UI changes can be checked in the real app. Commands arrive as distributed notifications
// named "com.avivhadar.Listy.debug" with the command as the object, and go through the same code
// paths as the shortcuts and keys:
//
//   toggle | quick | close | type:<text> | keys:<text> (one key event per character) | enter | down | key:<space|return|delete|up|down|esc>
//   check:<row> | delete:<row> | undo | nextList | addList | copyList:<list index> | appearance:<system|light|dark>
//   snapshot:<path.png>  (renders the card to a PNG) | status:<path.txt>
//   checkUpdates | iconSnapshot:<path.png>  (the menu bar icon)
//
// Example:
//   swift -e 'import Foundation; DistributedNotificationCenter.default().postNotificationName(
//     .init("com.avivhadar.Listy.debug"), object: "toggle", userInfo: nil, deliverImmediately: true)'

final class DebugHooks {
    private let controller: ListController
    private var observer: NSObjectProtocol?

    init(controller: ListController) {
        self.controller = controller
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.avivhadar.Listy.debug"), object: nil, queue: .main
        ) { [weak self] note in
            guard let command = note.object as? String else { return }
            self?.run(command)
        }
    }

    private var card: PanelView { controller.window.card }

    private func run(_ command: String) {
        let parts = command.split(separator: ":", maxSplits: 1).map(String.init)
        let name = parts[0]
        let arg = parts.count > 1 ? parts[1] : ""
        NSLog("Listy debug: %@", command)
        switch name {
        case "toggle": controller.toggle()
        case "quick": controller.toggleQuickAdd()
        case "close": controller.close()
        case "type":
            card.focusCaptureField()
            (card.window?.firstResponder as? NSTextView)?.insertText(arg, replacementRange: NSRange(location: NSNotFound, length: 0))
        case "keys": for ch in arg { key(0, String(ch)) }
        case "enter": key(36, "\r")
        case "down": key(125, "\u{F701}")
        case "key":
            let codes: [String: (UInt16, String)] = ["space": (49, " "), "return": (36, "\r"), "delete": (51, "\u{7f}"),
                                                     "up": (126, "\u{F700}"), "down": (125, "\u{F701}"),
                                                     "esc": (53, "\u{1b}")]
            if let (code, chars) = codes[arg] { key(code, chars) }
        case "check": row(arg)?.beginCheckOff()
        case "delete": if let r = row(arg) { card.onDelete?(r.note.id) }
        case "undo": card.onUndo?()
        case "nextList": card.onCycleList?(1)
        case "addList": card.onAddList?()
        case "copyList":
            let lists = controller.debugNotebook.lists
            if let i = Int(arg), i < lists.count { card.onCopyList?(lists[i].id) }
        case "appearance":
            if let mode = AppearanceMode(rawValue: arg) { controller.update { $0.appearance = mode } }
        case "snapshot": snapshot(to: arg.isEmpty ? "/tmp/listy.png" : arg)
        case "settingsSnapshot":
            guard let view = (NSApp.delegate as? AppDelegate)?.debugSettingsView() else { return }
            view.layoutSubtreeIfNeeded()
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?
                .write(to: URL(fileURLWithPath: arg.isEmpty ? "/tmp/listy-settings.png" : arg))
        case "checkUpdates": (NSApp.delegate as? AppDelegate)?.debugCheckForUpdates()
        case "iconSnapshot":
            guard let image = (NSApp.delegate as? AppDelegate)?.debugStatusItem().image,
                  let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return }
            try? rep.representation(using: .png, properties: [:])?
                .write(to: URL(fileURLWithPath: arg.isEmpty ? "/tmp/listy-icon.png" : arg))
        case "status":
            let app = NSApp.delegate as? AppDelegate
            let lines = [
                "update: \(app?.debugWaitingVersion ?? "none") menu: \(app?.debugStatusItem().titles ?? [])",
                "open: \(controller.isOpen) mode: \(controller.mode)",
                "openListTaken: \(app?.openListTaken ?? false) quickAddTaken: \(app?.quickAddTaken ?? false)",
                "lists: \(controller.debugNotebook.lists.map { "\($0.name)(\($0.count))" })",
                "active: \(controller.debugNotebook.activeList.name) draft: \(controller.state.draft)",
                "card: \(controller.window.cardScreenFrame) saved: \(controller.state.panelTopCentre.map { "\($0)" } ?? "none")",
            ]
            try? lines.joined(separator: "\n").write(toFile: arg.isEmpty ? "/tmp/listy-status.txt" : arg,
                                                     atomically: true, encoding: .utf8)
        default: NSLog("Listy debug: unknown command %@", command)
        }
    }

    private func row(_ index: String) -> NoteRowView? {
        guard let i = Int(index) else { return nil }
        let notes = controller.debugNotebook.activeList.notes
        guard i < notes.count else { return nil }
        return card.findRow(id: notes[i].id)
    }

    /// Send a key event through the window, as if typed.
    private func key(_ code: UInt16, _ chars: String) {
        guard let window = card.window,
              let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                           windowNumber: window.windowNumber, context: nil, characters: chars,
                                           charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code)
        else { return }
        window.sendEvent(event)
    }

    /// Render the window's whole layer tree (card, shadow and all) to a PNG at 2x.
    private func snapshot(to path: String) {
        guard let window = card.window, let content = window.contentView, let layer = content.layer else { return }
        let scale: CGFloat = 2
        let size = content.bounds.size
        guard let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        // A neutral backdrop so the transparent margin and shadow are visible.
        context.setFillColor(NSColor(white: 0.55, alpha: 1).cgColor)
        context.fill(CGRect(x: 0, y: 0, width: size.width * scale, height: size.height * scale))
        context.scaleBy(x: scale, y: scale)
        if content.isFlipped {
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: 1, y: -1)
        }
        layer.presentation()?.render(in: context) ?? layer.render(in: context)
        guard let image = context.makeImage() else { return }
        let rep = NSBitmapImageRep(cgImage: image)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        NSLog("Listy debug: wrote %@", path)
    }
}

extension PanelView {
    /// The row view for a note id, for debug commands.
    func findRow(id: String) -> NoteRowView? {
        var stack: [NSView] = [self]
        while let view = stack.popLast() {
            if let row = view as? NoteRowView, row.note.id == id { return row }
            stack.append(contentsOf: view.subviews)
        }
        return nil
    }
}
#endif

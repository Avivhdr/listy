import Cocoa

// =============================================
// OutsideClickMonitor — "you clicked away, so we're done here"
// =============================================
//
// The panel closes when you click anywhere that isn't the panel. AppKit only delivers mouse events
// to an app's OWN windows, so clicking into another app wouldn't otherwise tell Listy anything.
//
// Mouse-down monitors need no Accessibility permission (only keyboard taps do), so this costs
// the user nothing to grant. Two are required: the global monitor sees clicks in other apps but
// never our own, and the local one sees ours — including our other windows, like Settings, which
// should also count as "away".
//
// Both resolve the click through `NSEvent.mouseLocation` rather than the event's own coordinates:
// a global event carries no window to convert against, and screen space is the only frame the
// panel and another app's window can both be compared in.

final class OutsideClickMonitor {

    /// The screen rects that count as "inside", evaluated per click since the card resizes.
    private let insideRects: () -> [NSRect]
    private let onOutsideClick: () -> Void

    private var globalMonitor: Any?
    private var localMonitor: Any?

    private static let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]

    init(insideRects: @escaping () -> [NSRect], onOutsideClick: @escaping () -> Void) {
        self.insideRects = insideRects
        self.onOutsideClick = onOutsideClick
    }

    deinit { stop() }

    func start() {
        guard globalMonitor == nil, localMonitor == nil else { return }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: Self.clicks) { [weak self] _ in
            self?.handleClick()
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: Self.clicks) { [weak self] event in
            self?.handleClick()
            return event      // pass it through untouched; this is an observer, not an interceptor
        }
    }

    func stop() {
        [globalMonitor, localMonitor].compactMap { $0 }.forEach(NSEvent.removeMonitor)
        globalMonitor = nil
        localMonitor = nil
    }

    private func handleClick() {
        let point = NSEvent.mouseLocation
        let landedOnUs = insideRects().contains { $0.contains(point) }
        if !landedOnUs { onOutsideClick() }
    }
}

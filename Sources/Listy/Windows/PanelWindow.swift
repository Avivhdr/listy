import Cocoa

// =============================================
// PanelWindow
// =============================================
//
// A borderless, non-activating panel that hosts the card. It becomes key so the capture field
// takes typing, but Listy never activates: the app you were in stays frontmost, and when the panel
// orders out, keyboard focus goes straight back to it.
//
// The window is the card plus a transparent margin for the card's shadow. When the card grows, the
// window grows first; when it shrinks, the window follows once the animation is done. The card's
// top edge stays put on screen (see PanelLayout), so a longer list extends downward.
//
// Dragging the card's background moves the panel. Where it was dropped is reported through
// `onMove` and handed back as `topCentre`, so it opens there next time.

final class PanelWindow: NSPanel {

    let card = PanelView()
    private let shadow = NSView()
    private let root = FlippedView()
    private var visibleFrame: CGRect = NSScreen.main?.visibleFrame ?? .zero
    private(set) var isDismissing = false
    /// Where the card's top edge is centred, once the user has dragged it. `nil` is the default spot.
    var topCentre: CGPoint?
    /// The user dropped the panel somewhere new. Reports the card's top-centre point.
    var onMove: ((CGPoint) -> Void)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 480, height: 300),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        // Show on whichever Space is current, over full-screen apps too, and stay out of ⌘` cycling.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        // Moved by hand in drag(), only from the card's background.
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none

        root.wantsLayer = true
        contentView = root

        shadow.wantsLayer = true
        shadow.translatesAutoresizingMaskIntoConstraints = false
        shadow.layer?.cornerRadius = Metrics.cornerRadius
        shadow.layer?.shadowOffset = CGSize(width: 0, height: -10)
        shadow.layer?.shadowRadius = 22
        root.addSubview(shadow)

        card.translatesAutoresizingMaskIntoConstraints = false
        shadow.addSubview(card)
        NSLayoutConstraint.activate([
            shadow.topAnchor.constraint(equalTo: root.topAnchor, constant: Metrics.shadowMargin),
            shadow.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            card.topAnchor.constraint(equalTo: shadow.topAnchor),
            card.bottomAnchor.constraint(equalTo: shadow.bottomAnchor),
            card.leadingAnchor.constraint(equalTo: shadow.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: shadow.trailingAnchor),
        ])

        card.onWillResize = { [weak self] size in self?.fitWindow(to: size) }
        card.onDidResize = { [weak self] size in self?.fitWindow(to: size) }
        card.onBackgroundMouseDown = { [weak self] _ in self?.drag() }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func apply(theme: Theme) {
        appearance = theme.appearance
        shadow.layer?.backgroundColor = theme.colors.surfaceBottom.cgColor
        shadow.layer?.shadowColor = NSColor.black.cgColor
        shadow.layer?.shadowOpacity = Float(theme.colors.shadowAlpha)
        card.apply(theme: theme)
    }

    /// The card's frame on screen, for click-outside checks.
    var cardScreenFrame: NSRect {
        guard isVisible else { return .zero }
        return convertToScreen(shadow.convert(shadow.bounds, to: nil))
    }

    // MARK: - Placement

    /// Size the window around a card of `size`, top edge fixed per PanelLayout.
    private func fitWindow(to size: CGSize, animate: Bool = false) {
        let cardFrame = PanelLayout.frame(size: size, visible: visibleFrame, topCentre: topCentre)
        let m = Metrics.shadowMargin
        let frame = cardFrame.insetBy(dx: -m, dy: -m)
        if frame != self.frame { setFrame(frame, display: true, animate: animate && !Motion.reduced) }
    }

    /// Pick the screen the panel was last dropped on. If it was never moved, or that screen is
    /// gone, use the screen the mouse is on and forget the old spot.
    private func adoptScreen() {
        let screens = NSScreen.screens
        if let point = topCentre,
           let i = PanelLayout.screenIndex(containing: point, in: screens.map(\.frame)) {
            adopt(screens[i])
            return
        }
        topCentre = nil
        let mouse = NSEvent.mouseLocation
        adopt(screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main)
    }

    private func adopt(_ screen: NSScreen?) {
        visibleFrame = screen?.visibleFrame ?? visibleFrame
        card.maxListHeight = PanelLayout.maxListHeight(visible: visibleFrame)
    }

    // MARK: - Dragging

    /// Follow the mouse until it's released, then settle the card fully inside the screen it was
    /// dropped on and report where it ended up. A click without movement does nothing.
    private func drag() {
        let start = NSEvent.mouseLocation
        let origin = frame.origin
        var moved = false
        while let event = nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), event.type == .leftMouseDragged {
            let mouse = NSEvent.mouseLocation
            setFrameOrigin(NSPoint(x: origin.x + mouse.x - start.x, y: origin.y + mouse.y - start.y))
            moved = true
        }
        guard moved else { return }
        let dropped = PanelLayout.topCentre(of: cardScreenFrame)
        let screens = NSScreen.screens
        // Dropped in a gap between displays: settle on the screen it came from.
        if let i = PanelLayout.screenIndex(containing: dropped, in: screens.map(\.frame)) { adopt(screens[i]) }
        let settled = PanelLayout.topCentre(of: PanelLayout.frame(size: card.bounds.size, visible: visibleFrame,
                                                                  topCentre: dropped))
        topCentre = settled
        fitWindow(to: card.bounds.size, animate: true)
        onMove?(settled)
    }

    // MARK: - Summon and dismiss

    /// Show where it was last dropped (or on the mouse's screen) and take key focus without
    /// activating the app.
    func present() {
        isDismissing = false
        adoptScreen()
        let size = card.targetSize()
        fitWindow(to: size)
        root.layoutSubtreeIfNeeded()
        orderFrontRegardless()
        makeKey()
        card.focusCaptureField()
        animateIn()
    }

    /// Fade out, then order out. Focus returns to the frontmost app as soon as we're gone.
    func dismiss(completion: (() -> Void)? = nil) {
        guard isVisible, !isDismissing else { completion?(); return }
        isDismissing = true
        guard let layer = shadow.layer else { finishDismiss(completion); return }
        let duration = Motion.reduced ? Motion.fade : Motion.dismiss
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        let group = CAAnimationGroup()
        var animations: [CAAnimation] = [fade]
        if !Motion.reduced {
            let rise = CABasicAnimation(keyPath: "transform")
            rise.fromValue = CATransform3DIdentity
            rise.toValue = Self.transform(scale: 0.99, dy: 4, size: layer.bounds.size)
            animations.append(rise)
        }
        group.animations = animations
        group.duration = duration
        group.timingFunction = Motion.easeIn
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in self?.finishDismiss(completion) }
        layer.add(group, forKey: "dismiss")
        CATransaction.commit()
    }

    private func finishDismiss(_ completion: (() -> Void)?) {
        guard isDismissing else { return }
        orderOut(nil)
        shadow.layer?.removeAnimation(forKey: "dismiss")
        isDismissing = false
        completion?()
    }

    private func animateIn() {
        guard let layer = shadow.layer else { return }
        layer.removeAnimation(forKey: "dismiss")
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        var animations: [CAAnimation] = [fade]
        if !Motion.reduced {
            let drop = CABasicAnimation(keyPath: "transform")
            drop.fromValue = Self.transform(scale: 0.97, dy: 8, size: layer.bounds.size)
            drop.toValue = CATransform3DIdentity
            animations.append(drop)
        }
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = Motion.reduced ? Motion.fade : Motion.summon
        group.timingFunction = Motion.easeOut
        layer.add(group, forKey: "summon")
    }

    /// Scale about the layer's centre and shift it up by `dy` points (the layer's y axis points up,
    /// and an NSView's layer anchors at its corner, hence the translate sandwich).
    private static func transform(scale: CGFloat, dy: CGFloat, size: CGSize) -> CATransform3D {
        var t = CATransform3DMakeTranslation(size.width / 2, size.height / 2 + dy, 0)
        t = CATransform3DScale(t, scale, scale, 1)
        t = CATransform3DTranslate(t, -size.width / 2, -size.height / 2, 0)
        return t
    }

    // MARK: - Keys the field editor would otherwise eat

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown {
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            // ⌃Tab / ⌃⇧Tab cycle lists.
            if event.keyCode == 48, flags.contains(.control) {
                card.onCycleList?(flags.contains(.shift) ? -1 : 1)
                return
            }
            // ⌘Z restores the last removed note, unless a field wants its own text undo.
            if flags == .command, event.charactersIgnoringModifiers == "z", !card.wantsTextUndo {
                card.onUndo?()
                return
            }
            // ⌘, opens Settings, ⌘W closes like Esc.
            if flags == .command, event.charactersIgnoringModifiers == "," {
                card.onOpenSettings?()
                return
            }
            if flags == .command, event.charactersIgnoringModifiers == "w" {
                card.onRequestClose?()
                return
            }
            // A menu bar app has no Edit menu, so the standard editing keys never reach a text
            // field unless they're routed here.
            if let action = Self.editAction(for: event, flags: flags),
               NSApp.sendAction(action, to: nil, from: self) {
                return
            }
        }
        super.sendEvent(event)
    }

    private static func editAction(for event: NSEvent, flags: NSEvent.ModifierFlags) -> Selector? {
        guard let key = event.charactersIgnoringModifiers?.lowercased() else { return nil }
        switch (flags, key) {
        case (.command, "c"): return #selector(NSText.copy(_:))
        case (.command, "v"): return #selector(NSText.paste(_:))
        case (.command, "x"): return #selector(NSText.cut(_:))
        case (.command, "a"): return #selector(NSText.selectAll(_:))
        case (.command, "z"): return Selector(("undo:"))
        case ([.command, .shift], "z"): return Selector(("redo:"))
        default: return nil
        }
    }
}

import Cocoa

// =============================================
// NoteRowView: one note in the list
// =============================================
//
// [gripper] text [check] [edit] [delete]. The three controls appear on hover or keyboard
// selection. Only the gripper starts a drag (the panel tracks it); the text is selectable, so a
// press on the words highlights them for ⌘C. The pencil swaps the label for an inline editor:
// Return saves, Esc cancels, clicking away saves.
//
// Check-off is the app's one flourish: a highlighter band sweeps across each line of the note,
// the text turns highlighter ink and gets struck through, it holds for a beat, and only then does
// the row report `onCheck`. The panel then collapses the row away. Each band is drawn a little
// differently every time, like a real pen stroke.
//
// Rows are variable height: a note too long for one line wraps. The panel asks
// `fittingWidth(for:)` and `height(for:labelWidth:)` and hands back the width it settled on, so
// the row never sizes itself.

final class NoteRowView: NSView {
    private(set) var note: Note
    private var theme: Theme

    var onCheck: ((String) -> Void)?
    var onDelete: ((String) -> Void)?
    /// Commit an inline edit: the note's id and its new text.
    var onEdit: ((String, String) -> Void)?
    /// A press on the gripper. The panel tracks it for drag-to-reorder.
    var onPress: ((NoteRowView, NSEvent) -> Void)?
    /// VoiceOver "Move up" / "Move down". `delta` is −1 or +1.
    var onMove: ((String, Int) -> Void)?
    /// The inline editor opened or closed, so the panel can route keys correctly.
    var onEditingChanged: ((Bool) -> Void)?

    /// The wrap width the panel settled on for the text.
    var labelWidthHint: CGFloat {
        get { label.preferredMaxLayoutWidth }
        set { label.preferredMaxLayoutWidth = newValue }
    }

    /// Keyboard selection, drawn like hover.
    var isSelected = false { didSet { refreshChrome() } }
    /// True while the check-off sweep runs; the row ignores further input.
    private(set) var isChecking = false

    private let background = CALayer()
    private let handle = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let editField = NSTextField()
    private let checkButton = GlyphButton(symbol: "checkmark", label: "Check off")
    private let editButton = GlyphButton(symbol: "pencil", label: "Edit note")
    private let deleteButton = GlyphButton(symbol: "xmark", label: "Delete note")
    private var trackingArea: NSTrackingArea?
    private var isHovering = false
    private(set) var isEditing = false

    override var isFlipped: Bool { true }

    // MARK: - Metrics

    private static let handleSize: CGFloat = 16
    private static let handleGap: CGFloat = 8
    private static let glyphSize: CGFloat = 22
    private static let glyphGap: CGFloat = 2
    private static let textGlyphGap: CGFloat = 8
    private static let rowInset: CGFloat = 8
    private static let scrollerLane: CGFloat = 4

    /// Everything on the row that isn't the text.
    static let chromeWidth: CGFloat =
        rowInset + handleSize + handleGap
        + textGlyphGap + 3 * glyphSize + 2 * glyphGap + rowInset + scrollerLane

    static func fittingWidth(for text: String) -> CGFloat {
        chromeWidth + ceil((text as NSString).size(withAttributes: [.font: Theme.noteFont]).width) + 2
    }

    static func labelWidth(forRowWidth rowWidth: CGFloat) -> CGFloat {
        max(0, rowWidth - chromeWidth)
    }

    static func height(for text: String, labelWidth: CGFloat) -> CGFloat {
        let bounds = (text as NSString).boundingRect(
            with: NSSize(width: labelWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: Theme.noteFont])
        return max(Metrics.rowMinHeight, ceil(bounds.height) + 2 * Metrics.rowVPadding)
    }

    init(note: Note, labelWidth: CGFloat, theme: Theme) {
        self.note = note
        self.theme = theme
        super.init(frame: .zero)
        wantsLayer = true
        layer?.addSublayer(background)
        background.cornerRadius = Metrics.rowCornerRadius
        setup()
        label.preferredMaxLayoutWidth = labelWidth
        apply(note)
        apply(theme: theme)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        background.frame = bounds
        CATransaction.commit()
    }

    private func setup() {
        let handleImage = NSImage(systemSymbolName: "line.3.horizontal", accessibilityDescription: "Drag to reorder")
        handle.image = handleImage
        handle.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        handle.imageScaling = .scaleProportionallyDown
        handle.setAccessibilityRole(.handle)
        handle.setAccessibilityLabel("Drag to reorder")
        handle.translatesAutoresizingMaskIntoConstraints = false
        addSubview(handle)

        label.font = Theme.noteFont
        label.lineBreakMode = .byWordWrapping
        label.maximumNumberOfLines = 0
        label.isSelectable = true
        label.drawsBackground = false
        // Give the words up before the window grows: `preferredMaxLayoutWidth` decides the wrap.
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        configureEditField()

        for (button, action) in [(checkButton, #selector(checkClicked)),
                                 (editButton, #selector(editClicked)),
                                 (deleteButton, #selector(deleteClicked))] {
            button.target = self
            button.action = action
            button.translatesAutoresizingMaskIntoConstraints = false
            addSubview(button)
        }
        checkButton.style = .check
        deleteButton.style = .danger

        // The gripper and controls ride the first line, so a wrapped note keeps them where a
        // one-line note has them.
        let firstLine = Metrics.rowMinHeight / 2
        NSLayoutConstraint.activate([
            handle.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.rowInset),
            handle.centerYAnchor.constraint(equalTo: topAnchor, constant: firstLine),
            handle.widthAnchor.constraint(equalToConstant: Self.handleSize),
            handle.heightAnchor.constraint(equalToConstant: Self.handleSize),

            label.leadingAnchor.constraint(equalTo: handle.trailingAnchor, constant: Self.handleGap),
            label.trailingAnchor.constraint(equalTo: checkButton.leadingAnchor, constant: -Self.textGlyphGap),
            label.topAnchor.constraint(equalTo: topAnchor, constant: Metrics.rowVPadding),

            editField.leadingAnchor.constraint(equalTo: label.leadingAnchor, constant: -6),
            editField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.rowInset),
            editField.centerYAnchor.constraint(equalTo: topAnchor, constant: firstLine),
            editField.heightAnchor.constraint(equalToConstant: 26),

            deleteButton.trailingAnchor.constraint(equalTo: trailingAnchor,
                                                   constant: -(Self.rowInset + Self.scrollerLane)),
            editButton.trailingAnchor.constraint(equalTo: deleteButton.leadingAnchor, constant: -Self.glyphGap),
            checkButton.trailingAnchor.constraint(equalTo: editButton.leadingAnchor, constant: -Self.glyphGap),
        ])
        for button in [checkButton, editButton, deleteButton] {
            NSLayoutConstraint.activate([
                button.centerYAnchor.constraint(equalTo: topAnchor, constant: firstLine),
                button.widthAnchor.constraint(equalToConstant: Self.glyphSize),
                button.heightAnchor.constraint(equalToConstant: Self.glyphSize),
            ])
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.row)
        refreshChrome()
    }

    private func configureEditField() {
        let cell = InsetTextFieldCell(textCell: "")
        cell.isEditable = true
        cell.isSelectable = true
        cell.usesSingleLineMode = true
        cell.textInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        editField.cell = cell
        editField.font = Theme.noteFont
        editField.isBordered = false
        editField.drawsBackground = false
        editField.focusRingType = .none
        editField.wantsLayer = true
        editField.layer?.cornerRadius = 6
        editField.delegate = self
        editField.isHidden = true
        editField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(editField)
    }

    // MARK: - Rendering

    func apply(_ note: Note) {
        self.note = note
        label.stringValue = note.text
        setAccessibilityLabel(note.text)
    }

    func apply(theme: Theme) {
        self.theme = theme
        appearance = theme.appearance
        label.textColor = theme.colors.text.nsColor
        handle.contentTintColor = theme.colors.glyph.nsColor
        editField.textColor = theme.colors.text.nsColor
        editField.layer?.backgroundColor = theme.colors.field.cgColor
        for button in [checkButton, editButton, deleteButton] { button.theme = theme }
        refreshChrome()
    }

    private func refreshChrome() {
        let lit = (isHovering || isSelected) && !isEditing && !isChecking
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.12)
        background.backgroundColor = lit ? theme.colors.rowSelected.cgColor : NSColor.clear.cgColor
        CATransaction.commit()
        let showControls = lit
        checkButton.isHidden = !showControls
        editButton.isHidden = !showControls
        deleteButton.isHidden = !showControls
        window?.invalidateCursorRects(for: self)
    }

    // MARK: - Mouse

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard !isChecking, let hit = super.hitTest(point) else { return nil }
        if hit === handle || hit === self { return self }
        return hit
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(handle.frame, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        if handle.frame.contains(convert(event.locationInWindow, from: nil)) {
            onPress?(self, event)
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        trackingArea = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) { isHovering = true; refreshChrome() }
    override func mouseExited(with event: NSEvent) { isHovering = false; refreshChrome() }

    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        [
            NSAccessibilityCustomAction(name: "Check off") { [weak self] in self?.beginCheckOff(); return true },
            NSAccessibilityCustomAction(name: "Edit") { [weak self] in self?.beginEditing(); return true },
            NSAccessibilityCustomAction(name: "Delete") { [weak self] in
                guard let self else { return false }
                self.onDelete?(self.note.id)
                return true
            },
            NSAccessibilityCustomAction(name: "Move up") { [weak self] in
                guard let self else { return false }
                self.onMove?(self.note.id, -1)
                return true
            },
            NSAccessibilityCustomAction(name: "Move down") { [weak self] in
                guard let self else { return false }
                self.onMove?(self.note.id, 1)
                return true
            },
        ]
    }

    @objc private func checkClicked() { beginCheckOff() }
    @objc private func editClicked() { beginEditing() }
    @objc private func deleteClicked() { onDelete?(note.id) }

    // MARK: - Check-off

    /// Sweep a highlighter across the note, strike it through, hold, then report `onCheck`.
    func beginCheckOff() {
        guard !isChecking, !isEditing else { return }
        isChecking = true
        refreshChrome()
        guard let host = layer else { onCheck?(note.id); return }

        let lines = lineRects()
        let reduced = Motion.reduced
        let sweep = reduced ? Motion.fade : Motion.checkSweep
        let bands = CALayer()
        bands.frame = bounds
        host.insertSublayer(bands, above: background)

        for (i, line) in lines.enumerated() {
            let band = CAShapeLayer()
            band.frame = bounds
            band.path = Self.strokePath(around: line)
            band.fillColor = theme.colors.highlighter.cgColor
            bands.addSublayer(band)

            if reduced {
                band.opacity = 0
                fade(band, to: 1, duration: sweep)
            } else {
                // Reveal left to right through a mask that grows from the stroke's left edge.
                let mask = CALayer()
                mask.backgroundColor = NSColor.black.cgColor
                mask.anchorPoint = CGPoint(x: 0, y: 0.5)
                mask.frame = line.insetBy(dx: -6, dy: -6)
                band.mask = mask
                let grow = CABasicAnimation(keyPath: "transform.scale.x")
                grow.fromValue = 0.001
                grow.toValue = 1
                grow.duration = sweep
                grow.beginTime = CACurrentMediaTime() + Double(i) * 0.04
                grow.fillMode = .backwards
                grow.timingFunction = Motion.easeInOut
                mask.add(grow, forKey: "sweep")
            }
        }

        // Ink and strike land as the pen reaches the end of the line.
        DispatchQueue.main.asyncAfter(deadline: .now() + sweep * 0.8) { [weak self] in
            guard let self else { return }
            self.label.attributedStringValue = NSAttributedString(string: self.note.text, attributes: [
                .font: Theme.noteFont,
                .foregroundColor: self.theme.colors.onHighlighter.nsColor,
                .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                .strikethroughColor: self.theme.colors.onHighlighter.nsColor,
            ])
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + sweep + Motion.checkHold) { [weak self] in
            guard let self else { return }
            self.onCheck?(self.note.id)
        }
    }

    /// The rect each wrapped line of the label occupies, in this view's coordinates.
    private func lineRects() -> [CGRect] {
        layoutSubtreeIfNeeded()
        let storage = NSTextStorage(string: note.text, attributes: [.font: Theme.noteFont])
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: label.bounds.width > 0 ? label.bounds.width
                                                     : label.preferredMaxLayoutWidth,
                                                     height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 2
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)

        var rects: [CGRect] = []
        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: container)) { _, used, _, _, _ in
            rects.append(used)
        }
        let origin = label.frame.origin
        return rects.map { $0.offsetBy(dx: origin.x, dy: origin.y) }
    }

    /// A highlighter stroke around `line`: a little taller than the text, slightly tilted, with
    /// uneven ends. Random within small bounds, so no two check-offs look identical.
    private static func strokePath(around line: CGRect) -> CGPath {
        func jitter(_ amount: CGFloat) -> CGFloat { CGFloat.random(in: -amount...amount) }
        let r = line.insetBy(dx: -4, dy: -2)
        let tilt = jitter(0.9)
        let topLeft = CGPoint(x: r.minX + jitter(2), y: r.minY + tilt + jitter(0.6))
        let topRight = CGPoint(x: r.maxX + jitter(3), y: r.minY - tilt + jitter(0.6))
        let bottomRight = CGPoint(x: r.maxX + jitter(3), y: r.maxY - tilt + jitter(0.6))
        let bottomLeft = CGPoint(x: r.minX + jitter(2), y: r.maxY + tilt + jitter(0.6))
        let path = CGMutablePath()
        path.move(to: CGPoint(x: topLeft.x + 3, y: topLeft.y))
        path.addLine(to: CGPoint(x: topRight.x - 2, y: topRight.y))
        path.addQuadCurve(to: CGPoint(x: bottomRight.x - 2, y: bottomRight.y),
                          control: CGPoint(x: topRight.x + 2, y: (topRight.y + bottomRight.y) / 2))
        path.addLine(to: CGPoint(x: bottomLeft.x + 3, y: bottomLeft.y))
        path.addQuadCurve(to: CGPoint(x: topLeft.x + 3, y: topLeft.y),
                          control: CGPoint(x: topLeft.x - 1, y: (topLeft.y + bottomLeft.y) / 2))
        path.closeSubpath()
        return path
    }

    // MARK: - Undo wash

    /// A highlighter wash that fades out: "this one came back".
    func flashRestored() {
        guard let host = layer else { return }
        let wash = CAShapeLayer()
        wash.frame = bounds
        wash.fillColor = theme.colors.highlighter.cgColor
        let lines = lineRects()
        let path = CGMutablePath()
        for line in lines { path.addPath(Self.strokePath(around: line)) }
        wash.path = path
        wash.opacity = 0
        host.insertSublayer(wash, above: background)
        let anim = CAKeyframeAnimation(keyPath: "opacity")
        anim.values = [0, 0.55, 0]
        anim.keyTimes = [0, 0.15, 1]
        anim.duration = Motion.reduced ? Motion.fade * 3 : Motion.undoWash
        anim.timingFunctions = [Motion.easeOut, Motion.easeOut]
        CATransaction.begin()
        CATransaction.setCompletionBlock { wash.removeFromSuperlayer() }
        wash.add(anim, forKey: "wash")
        CATransaction.commit()
    }

    private func fade(_ layer: CALayer, to value: Float, duration: TimeInterval) {
        let anim = CABasicAnimation(keyPath: "opacity")
        anim.fromValue = layer.opacity
        anim.toValue = value
        anim.duration = duration
        layer.opacity = value
        layer.add(anim, forKey: "fade")
    }

    // MARK: - Inline editing

    func beginEditing() {
        guard !isEditing, !isChecking else { return }
        isEditing = true
        editField.stringValue = note.text
        label.isHidden = true
        editField.isHidden = false
        refreshChrome()
        window?.makeFirstResponder(editField)
        FieldEditorStyle.apply(to: editField, theme: theme)
        editField.currentEditor()?.selectAll(nil)
        onEditingChanged?(true)
    }

    /// Save the editor's text. Hopped to the next runloop tick because a commit can arrive while
    /// the field editor tears down (click-away), and re-rendering then must not happen re-entrantly.
    private func commitEditing() {
        guard isEditing else { return }
        let id = note.id
        let text = editField.stringValue
        let commit = onEdit
        endEditingUI()
        DispatchQueue.main.async { commit?(id, text) }
    }

    private func cancelEditing() {
        guard isEditing else { return }
        endEditingUI()
    }

    private func endEditingUI() {
        isEditing = false
        editField.isHidden = true
        label.isHidden = false
        if window?.firstResponder === editField.currentEditor() {
            window?.makeFirstResponder(superview?.enclosingPanelView)
        }
        let inWindow = window?.mouseLocationOutsideOfEventStream ?? .zero
        isHovering = bounds.contains(convert(inWindow, from: nil))
        refreshChrome()
        onEditingChanged?(false)
    }
}

extension NoteRowView: NSTextFieldDelegate {
    func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
        guard control === editField else { return false }
        if sel == #selector(insertNewline(_:)) { commitEditing(); return true }
        if sel == #selector(cancelOperation(_:)) { cancelEditing(); return true }
        return false
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard isEditing else { return }
        commitEditing()
    }
}

extension NSView {
    /// The PanelView this view sits inside, if any.
    var enclosingPanelView: PanelView? {
        var view: NSView? = self
        while let current = view {
            if let panel = current as? PanelView { return panel }
            view = current.superview
        }
        return nil
    }
}

// =============================================
// GlyphButton: a small round SF Symbol control
// =============================================

final class GlyphButton: NSControl {
    enum Style { case plain, check, danger }

    var style: Style = .plain { didSet { refresh() } }
    var theme: Theme? { didSet { refresh() } }

    private let imageView = NSImageView()
    private var hovering = false
    private var hoverArea: NSTrackingArea?

    init(symbol: String, label: String, pointSize: CGFloat = 11) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 11
        imageView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        imageView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) != nil ? self : nil }

    override func mouseDown(with event: NSEvent) {
        layer?.setAffineTransform(CGAffineTransform(scaleX: 0.88, y: 0.88))
    }

    override func mouseUp(with event: NSEvent) {
        layer?.setAffineTransform(.identity)
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            sendAction(action, to: target)
        }
    }

    override func accessibilityPerformPress() -> Bool { sendAction(action, to: target) }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        hoverArea = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; refresh() }
    override func mouseExited(with event: NSEvent) { hovering = false; refresh() }

    override func layout() {
        super.layout()
        layer?.cornerRadius = bounds.height / 2
    }

    private func refresh() {
        guard let colors = theme?.colors else { return }
        var fill = NSColor.clear
        var tint = colors.glyph.nsColor
        if hovering {
            switch style {
            case .plain:
                fill = colors.field.nsColor
                tint = colors.text.nsColor
            case .check:
                // Yellow is a fill: the check sits in ink on a highlighter disc.
                fill = colors.highlighter.nsColor
                tint = colors.onHighlighter.nsColor
            case .danger:
                fill = colors.field.nsColor
                tint = colors.danger.nsColor
            }
        }
        layer?.backgroundColor = fill.cgColor
        imageView.contentTintColor = tint
    }
}

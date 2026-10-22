import Cocoa

// =============================================
// PanelView: the card
// =============================================
//
// Top to bottom: the capture field, a hairline rule, the tab strip, the active list. In quick-add
// mode only the field and a caption naming the target list are shown.
//
// It holds no list state. ListController renders a Notebook into it and gets intents back through
// the callbacks. What it does own is presentation: which row the keyboard is on, and the motion
// between one render and the next. Rows are diffed by note id, so a note that leaves collapses
// away, a new one opens in under the field, and the card's own size animates in the same pass.
//
// The card decides its size from its content (`targetSize`) and tells PanelWindow before and after
// it animates there, so the window is never smaller than the card mid-animation.

final class PanelView: NSView {

    enum Mode { case full, quickAdd }

    // MARK: - Intents

    var onAddNote: ((String) -> Void)?
    var onCheck: ((String) -> Void)?
    var onDelete: ((String) -> Void)?
    var onEdit: ((String, String) -> Void)?
    var onReorder: ((String, Int) -> Void)?
    /// A note was dragged onto another list's tab.
    var onMoveNoteToList: ((String, String) -> Void)?
    var onRequestClose: (() -> Void)?
    var onUndo: (() -> Void)?
    var onCycleList: ((Int) -> Void)?
    var onDraftChange: ((String) -> Void)?
    var onOpenSettings: (() -> Void)?

    var onSelectList: ((String) -> Void)?
    var onAddList: (() -> Void)?
    var onRenameList: ((String, String) -> Void)?
    var onDeleteList: ((String) -> Void)?
    var onReorderList: ((String, Int) -> Void)?
    var onSetListAccent: ((String, String?) -> Void)?
    var onCopyList: ((String) -> Void)?

    /// The card is about to animate to `size` (the window grows first), and has finished (the
    /// window shrinks to fit).
    var onWillResize: ((CGSize) -> Void)?
    var onDidResize: ((CGSize) -> Void)?
    /// A press on the card's background (padding, caption, the space around the tabs), which
    /// drags the panel.
    var onBackgroundMouseDown: ((NSEvent) -> Void)?

    // MARK: - State

    private(set) var mode: Mode = .full
    private(set) var theme = Theme(ListyPalette.light)
    private var notebook = Notebook(lists: [])
    private var renderedListID: String?
    private var selection: ListSelection = .field
    /// Set by PanelWindow from the screen: the list scrolls past this.
    var maxListHeight: CGFloat = 400

    // MARK: - Views

    private let field = NSTextField()
    private let caption = NSTextField(labelWithString: "")
    private let rule = NSView()
    private let tabs = ListTabsView()
    private let scrollView = NSScrollView()
    private let listDocument = FlippedView()
    private let listStack = NSStackView()
    private let dropIndicator = DropIndicatorView()
    private let empty = EmptyStateView()

    private var rows: [String: NoteRowView] = [:]
    private var rowHeightConstraints: [String: NSLayoutConstraint] = [:]
    private var collapsing: Set<String> = []
    private var rowHeights: [CGFloat] = []

    private var widthConstraint: NSLayoutConstraint!
    private var heightConstraint: NSLayoutConstraint!
    private var listHeightConstraint: NSLayoutConstraint!
    private var fullModeConstraints: [NSLayoutConstraint] = []

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func makeBackingLayer() -> CALayer { CAGradientLayer() }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: Metrics.cardMinWidth, height: 200))
        wantsLayer = true
        layer?.cornerRadius = Metrics.cornerRadius
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        setup()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setup() {
        let cell = InsetTextFieldCell(textCell: "")
        cell.isEditable = true
        cell.isSelectable = true
        cell.usesSingleLineMode = true
        cell.lineBreakMode = .byTruncatingHead
        field.cell = cell
        field.font = Theme.captureFont
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.delegate = self
        field.setAccessibilityLabel("New note")
        field.translatesAutoresizingMaskIntoConstraints = false
        addSubview(field)

        caption.font = Theme.captionFont
        caption.translatesAutoresizingMaskIntoConstraints = false
        addSubview(caption)

        rule.wantsLayer = true
        rule.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rule)

        tabs.translatesAutoresizingMaskIntoConstraints = false
        tabs.onSelect = { [weak self] in self?.onSelectList?($0) }
        tabs.onAdd = { [weak self] in self?.onAddList?() }
        tabs.onRename = { [weak self] id, name in self?.onRenameList?(id, name) }
        tabs.onDelete = { [weak self] in self?.onDeleteList?($0) }
        tabs.onReorder = { [weak self] id, index in self?.onReorderList?(id, index) }
        tabs.onSetAccent = { [weak self] id, accent in self?.onSetListAccent?(id, accent) }
        tabs.onCopy = { [weak self] in self?.onCopyList?($0) }
        addSubview(tabs)

        listStack.orientation = .vertical
        listStack.alignment = .width
        listStack.distribution = .fill
        listStack.spacing = Metrics.rowGap
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listDocument.translatesAutoresizingMaskIntoConstraints = false
        listDocument.addSubview(listStack)
        listDocument.addSubview(dropIndicator)

        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = listDocument
        addSubview(scrollView)

        empty.translatesAutoresizingMaskIntoConstraints = false
        addSubview(empty)

        let side = Metrics.inset
        let listSide: CGFloat = 10
        widthConstraint = widthAnchor.constraint(equalToConstant: Metrics.cardMinWidth)
        heightConstraint = heightAnchor.constraint(equalToConstant: 200)
        listHeightConstraint = scrollView.heightAnchor.constraint(equalToConstant: 0)

        NSLayoutConstraint.activate([
            widthConstraint, heightConstraint,
            field.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: side - 2),
            field.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -side),
            field.heightAnchor.constraint(equalToConstant: Metrics.captureHeight),

            caption.topAnchor.constraint(equalTo: field.bottomAnchor, constant: -2),
            caption.leadingAnchor.constraint(equalTo: leadingAnchor, constant: side),
            caption.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -side),
        ])
        fullModeConstraints = [
            rule.topAnchor.constraint(equalTo: field.bottomAnchor, constant: Metrics.fieldToRule),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            rule.heightAnchor.constraint(equalToConstant: 1),

            tabs.topAnchor.constraint(equalTo: rule.bottomAnchor, constant: Metrics.ruleToTabs),
            tabs.leadingAnchor.constraint(equalTo: leadingAnchor, constant: side - 4),
            tabs.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -(side - 4)),
            tabs.heightAnchor.constraint(equalToConstant: Metrics.tabsHeight),

            scrollView.topAnchor.constraint(equalTo: tabs.bottomAnchor, constant: Metrics.tabsToList),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: listSide),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -listSide),
            listHeightConstraint,

            empty.topAnchor.constraint(equalTo: scrollView.topAnchor),
            empty.leadingAnchor.constraint(equalTo: leadingAnchor, constant: side),
            empty.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -side),
            empty.heightAnchor.constraint(equalToConstant: Metrics.emptyHeight),

            listStack.topAnchor.constraint(equalTo: listDocument.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: listDocument.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listDocument.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listDocument.bottomAnchor),
            listDocument.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
        ]
        NSLayoutConstraint.activate(fullModeConstraints)
    }

    // MARK: - Theme

    func apply(theme: Theme) {
        self.theme = theme
        appearance = theme.appearance
        if let gradient = layer as? CAGradientLayer {
            gradient.colors = [theme.colors.surfaceTop.cgColor, theme.colors.surfaceBottom.cgColor]
            gradient.startPoint = CGPoint(x: 0.5, y: 0)
            gradient.endPoint = CGPoint(x: 0.5, y: 1)
        }
        layer?.borderColor = theme.colors.rule.cgColor
        rule.layer?.backgroundColor = theme.colors.rule.cgColor
        field.textColor = theme.colors.text.nsColor
        caption.textColor = theme.colors.textDim.nsColor
        dropIndicator.color = theme.colors.highlighter.nsColor
        empty.theme = theme
        tabs.theme = theme
        rows.values.forEach { $0.apply(theme: theme) }
        updatePlaceholder()
        if let editor = field.currentEditor() as? NSTextView, editor.window != nil {
            FieldEditorStyle.apply(to: field, theme: theme)
        }
    }

    private func updatePlaceholder() {
        let list = notebook.activeList
        let name = list.name.isEmpty ? "this list" : list.name
        field.placeholderAttributedString = NSAttributedString(string: "Add to \(name)", attributes: [
            .foregroundColor: theme.colors.placeholder.nsColor,
            .font: Theme.captureFont,
        ])
        let accent = list.accent.map { "\($0) " } ?? ""
        caption.stringValue = "Adds to \(accent)\(name)   ⌃Tab to switch"
    }

    // MARK: - Mode and draft

    func setMode(_ newMode: Mode) {
        mode = newMode
        let full = newMode == .full
        rule.isHidden = !full
        tabs.isHidden = !full
        scrollView.isHidden = !full
        empty.isHidden = !full || !notebook.activeList.notes.isEmpty
        caption.isHidden = full
        selection = .field
        refreshSelection()
        heightConstraint.constant = targetSize().height
        widthConstraint.constant = targetSize().width
    }

    var draft: String {
        get { field.stringValue }
        set { field.stringValue = newValue }
    }

    func focusCaptureField() {
        selection = .field
        refreshSelection()
        window?.makeFirstResponder(field)
        FieldEditorStyle.apply(to: field, theme: theme)
        // Cursor after the draft, never selecting it: you came back to keep typing.
        if let editor = field.currentEditor() {
            editor.selectedRange = NSRange(location: (field.stringValue as NSString).length, length: 0)
        }
    }

    func beginRenamingList(id: String) {
        tabs.beginRename(listID: id)
    }

    // MARK: - Rendering

    /// Render `notebook`. With `animated`, rows that appeared open in, rows that left collapse, and
    /// the card animates to its new size. `restored` rows get the undo wash.
    func render(_ notebook: Notebook, animated: Bool, restored: Set<String> = []) {
        let previous = self.notebook
        self.notebook = notebook
        updatePlaceholder()
        tabs.render(lists: notebook.lists.map { (id: $0.id, name: $0.name, accent: $0.accent, count: $0.count) },
                    activeListID: notebook.activeListID)

        let list = notebook.activeList
        let switchedList = renderedListID != list.id
        renderedListID = list.id
        let animate = animated && !switchedList && window?.isVisible == true && mode == .full
        let rowWidth = Self.rowWidth(for: list)
        let labelWidth = NoteRowView.labelWidth(forRowWidth: rowWidth)
        rowHeights = list.notes.map { NoteRowView.height(for: $0.text, labelWidth: labelWidth) }

        // Leaving rows. A list switch drops them all at once; otherwise they collapse away.
        let keep = Set(list.notes.map(\.id))
        var leaving: [NoteRowView] = []
        for (id, row) in rows where !keep.contains(id) {
            rows[id] = nil
            if animate && !collapsing.contains(id) {
                collapsing.insert(id)
                leaving.append(row)
            } else if !collapsing.contains(id) {
                row.removeFromSuperview()
                rowHeightConstraints[id] = nil
            }
        }

        // Arriving and staying rows, in list order.
        var arriving: [NoteRowView] = []
        for (index, (note, height)) in zip(list.notes, rowHeights).enumerated() {
            let row: NoteRowView
            if let existing = rows[note.id] {
                row = existing
                if existing.note != note { existing.apply(note) }
                rowHeightConstraints[note.id]?.constant = height
            } else {
                row = makeRow(note: note, labelWidth: labelWidth)
                rows[note.id] = row
                let constraint = row.heightAnchor.constraint(equalToConstant: animate ? 0 : height)
                constraint.isActive = true
                rowHeightConstraints[note.id] = constraint
                if animate {
                    row.alphaValue = 0
                    arriving.append(row)
                }
            }
            row.labelWidthHint = labelWidth
            placeInStack(row, atListIndex: index)
        }

        refreshEmptyState(previous: previous)
        selection = selection.clamped(count: list.notes.count)
        refreshSelection()

        let target = targetSize()
        let listHeight = currentListHeight()
        guard animate else {
            for row in leaving { row.removeFromSuperview() }
            listHeightConstraint.constant = listHeight
            if switchedList { crossfadeList() }
            onWillResize?(target)
            widthConstraint.constant = target.width
            heightConstraint.constant = target.height
            onDidResize?(target)
            return
        }

        if !arriving.isEmpty { listDocument.scroll(.zero) }
        let current = CGSize(width: widthConstraint.constant, height: heightConstraint.constant)
        onWillResize?(CGSize(width: max(current.width, target.width), height: max(current.height, target.height)))
        superview?.layoutSubtreeIfNeeded()

        let duration = Motion.reduced ? Motion.fade : (leaving.isEmpty ? Motion.rowIn : Motion.rowOut)
        for row in leaving where !Motion.reduced { slideOut(row, duration: duration) }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = duration
            context.timingFunction = leaving.isEmpty ? Motion.easeOut : Motion.easeIn
            context.allowsImplicitAnimation = true
            for row in arriving {
                if let id = rows.first(where: { $0.value === row })?.key,
                   let index = list.notes.firstIndex(where: { $0.id == id }) {
                    rowHeightConstraints[id]?.constant = rowHeights[index]
                }
                row.animator().alphaValue = 1
            }
            for row in leaving {
                rowHeightConstraints[row.note.id]?.constant = 0
                row.animator().alphaValue = 0
            }
            listHeightConstraint.constant = listHeight
            widthConstraint.constant = target.width
            heightConstraint.constant = target.height
            superview?.layoutSubtreeIfNeeded()
        }, completionHandler: { [weak self] in
            guard let self else { return }
            for row in leaving {
                row.removeFromSuperview()
                self.rowHeightConstraints[row.note.id] = nil
                self.collapsing.remove(row.note.id)
            }
            self.onDidResize?(self.targetSize())
        })

        for id in restored { rows[id]?.flashRestored() }
    }

    private func makeRow(note: Note, labelWidth: CGFloat) -> NoteRowView {
        let row = NoteRowView(note: note, labelWidth: labelWidth, theme: theme)
        row.onCheck = { [weak self] id in self?.onCheck?(id) }
        row.onDelete = { [weak self] id in self?.onDelete?(id) }
        row.onEdit = { [weak self] id, text in self?.onEdit?(id, text) }
        row.onPress = { [weak self] row, event in self?.trackReorder(from: row, event: event) }
        row.onMove = { [weak self] id, delta in self?.moveNote(id: id, by: delta) }
        row.translatesAutoresizingMaskIntoConstraints = false
        row.wantsLayer = true
        row.layer?.masksToBounds = true
        return row
    }

    /// Put `row` at the slot for list position `index`, counting only rows that are staying, so
    /// rows still collapsing away keep their place until they're gone.
    private func placeInStack(_ row: NoteRowView, atListIndex index: Int) {
        var slot = 0
        var seen = 0
        for view in listStack.arrangedSubviews {
            if seen == index { break }
            slot += 1
            if let r = view as? NoteRowView, !collapsing.contains(r.note.id) { seen += 1 }
        }
        if let current = listStack.arrangedSubviews.firstIndex(of: row) {
            if current == slot { return }
            listStack.removeArrangedSubview(row)
            if current < slot { slot -= 1 }
            listStack.insertArrangedSubview(row, at: min(slot, listStack.arrangedSubviews.count))
        } else {
            listStack.insertArrangedSubview(row, at: min(slot, listStack.arrangedSubviews.count))
            row.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
        }
    }

    private func slideOut(_ row: NoteRowView, duration: TimeInterval) {
        guard let layer = row.layer else { return }
        let slide = CABasicAnimation(keyPath: "transform.translation.x")
        slide.fromValue = 0
        slide.toValue = -12
        slide.duration = duration
        slide.timingFunction = Motion.easeIn
        slide.fillMode = .forwards
        slide.isRemovedOnCompletion = false
        layer.add(slide, forKey: "slideOut")
    }

    private func crossfadeList() {
        guard window?.isVisible == true else { return }
        let fade = CATransition()
        fade.type = .fade
        fade.duration = Motion.fade
        scrollView.layer?.add(fade, forKey: "switch")
        empty.layer?.add(fade, forKey: "switch")
    }

    private func refreshEmptyState(previous: Notebook) {
        let list = notebook.activeList
        let isEmpty = list.notes.isEmpty
        empty.isHidden = !isEmpty || mode != .full
        guard isEmpty else { return }
        // "All clear" only when this list just emptied by a check-off or delete, not on a switch.
        let wasSameList = previous.activeListID == list.id
        let hadNotes = !previous.activeList.notes.isEmpty
        if wasSameList && hadNotes && window?.isVisible == true {
            empty.showAllClear()
        } else {
            empty.showHint()
        }
    }

    // MARK: - Sizing

    private static let listSide: CGFloat = 10

    private static func rowWidth(for list: NoteList) -> CGFloat {
        let longest = list.notes.map { NoteRowView.fittingWidth(for: $0.text) }.max() ?? 0
        let pad = 2 * listSide
        return NoteListLayout.width(longestRowWidth: longest,
                                    minimum: Metrics.cardMinWidth - pad,
                                    maximum: Metrics.cardMaxWidth - pad)
    }

    private func currentListHeight() -> CGFloat {
        if notebook.activeList.notes.isEmpty { return Metrics.emptyHeight }
        return NoteListLayout.height(rowHeights: rowHeights, gap: Metrics.rowGap, maxHeight: maxListHeight)
    }

    /// Card width the draft needs to show in full: its text, the field's side insets, and room
    /// for the cell's padding and the caret.
    private static func draftWidth(for text: String) -> CGFloat {
        guard !text.isEmpty else { return 0 }
        let textWidth = ceil((text as NSString).size(withAttributes: [.font: Theme.captureFont]).width)
        return textWidth + (Metrics.inset - 2) + Metrics.inset + 16
    }

    /// The card's width: wide enough for the longest note and for the draft, within the bounds.
    private func cardWidth() -> CGFloat {
        let longest = notebook.activeList.notes.map { NoteRowView.fittingWidth(for: $0.text) }.max() ?? 0
        return NoteListLayout.width(longestRowWidth: longest + 2 * Self.listSide,
                                    draftWidth: Self.draftWidth(for: field.stringValue),
                                    step: Metrics.draftWidthStep,
                                    minimum: Metrics.cardMinWidth, maximum: Metrics.cardMaxWidth)
    }

    /// Widen or narrow the card as the draft grows or shrinks. Rows keep their wrap width while
    /// you type, so the list doesn't reflow under you; the next render re-wraps them.
    ///
    /// The field must be at its new width before the field editor scrolls to the caret, hence the
    /// layout pass here, and no animation: an animated resize animates the editor's scrolling too,
    /// and past the widest card the caret then runs off the edge.
    private func fitWidthToDraft() {
        let target = targetSize()
        guard target.width != widthConstraint.constant else { return }
        onWillResize?(target)
        widthConstraint.constant = target.width
        superview?.layoutSubtreeIfNeeded()
        onDidResize?(target)
    }

    /// The card's size for the current notebook, draft and mode.
    func targetSize() -> CGSize {
        let width = cardWidth()
        switch mode {
        case .quickAdd:
            return CGSize(width: width, height: 10 + Metrics.captureHeight + Metrics.quickCaptionHeight + 10)
        case .full:
            let height = 10 + Metrics.captureHeight + Metrics.fieldToRule + 1 + Metrics.ruleToTabs
                + Metrics.tabsHeight + Metrics.tabsToList + currentListHeight() + 10
            return CGSize(width: width, height: height)
        }
    }

    // MARK: - Keyboard

    private var orderedRows: [NoteRowView] {
        notebook.activeList.notes.compactMap { rows[$0.id] }
    }

    private func refreshSelection() {
        let selected: Int? = { if case .row(let i) = selection { return i } else { return nil } }()
        for (i, row) in orderedRows.enumerated() { row.isSelected = (i == selected) }
        if let selected, selected < orderedRows.count {
            listDocument.scrollToVisible(orderedRows[selected].frame)
        }
    }

    private func select(_ newSelection: ListSelection) {
        selection = newSelection
        refreshSelection()
        if case .field = newSelection {
            focusCaptureField()
        } else {
            window?.makeFirstResponder(self)
        }
    }

    private var selectedRow: NoteRowView? {
        guard case .row(let i) = selection, i < orderedRows.count else { return nil }
        return orderedRows[i]
    }

    /// Rows, tabs and the field take their own presses. Anything that reaches the card itself
    /// landed on its background.
    override func mouseDown(with event: NSEvent) {
        onBackgroundMouseDown?(event)
    }

    /// Keys while a row is selected (the field handles its own).
    override func keyDown(with event: NSEvent) {
        let count = notebook.activeList.notes.count
        let option = event.modifierFlags.contains(.option)
        switch Int(event.keyCode) {
        case 125:   // ↓
            if option, let row = selectedRow { moveSelected(row, by: 1) } else { select(selection.down(count: count)) }
        case 126:   // ↑
            if option, let row = selectedRow { moveSelected(row, by: -1) } else { select(selection.up(count: count)) }
        case 49:    // Space
            selectedRow?.beginCheckOff()
        case 36, 76:   // Return
            selectedRow?.beginEditing()
        case 51, 117:  // ⌫, ⌦
            if let row = selectedRow { onDelete?(row.note.id) }
        case 53:    // Esc
            onRequestClose?()
        default:
            // Typing while a row is selected goes to the capture field.
            if let chars = event.characters, !chars.isEmpty,
               event.modifierFlags.intersection([.command, .control]).isEmpty,
               chars.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) {
                focusCaptureField()
                (field.currentEditor() as? NSTextView)?.insertText(chars, replacementRange: NSRange(location: NSNotFound, length: 0))
            } else {
                super.keyDown(with: event)
            }
        }
    }

    private func moveSelected(_ row: NoteRowView, by delta: Int) {
        guard case .row(let i) = selection else { return }
        let count = notebook.activeList.notes.count
        let target = i + delta
        guard target >= 0, target < count else { return }
        selection = .row(target)
        moveNote(id: row.note.id, by: delta)
    }

    /// Called by the controller after a removal it applied, so the keyboard stays on a neighbour.
    func selectionAfterRemoval() {
        selection = selection.afterRemoval(remaining: notebook.activeList.notes.count)
        if case .field = selection, window?.firstResponder === self { focusCaptureField() }
        refreshSelection()
    }

    /// True when ⌘Z should go to the capture field's own text undo instead of restoring a note.
    var wantsTextUndo: Bool {
        if tabs.isRenaming || rows.values.contains(where: { $0.isEditing }) { return true }
        let editing = window?.firstResponder === field.currentEditor() && field.currentEditor() != nil
        return editing && !field.stringValue.isEmpty
    }

    // MARK: - Quick add confirmation

    /// Sweep the highlighter across what was just typed, then call `completion` (quick add closes).
    func confirmQuickAdd(text: String, completion: @escaping () -> Void) {
        guard !Motion.reduced, let host = layer else { completion(); return }
        let width = min((text as NSString).size(withAttributes: [.font: Theme.captureFont]).width + 8,
                        field.frame.width)
        let band = CALayer()
        band.backgroundColor = theme.colors.highlighter.cgColor
        band.cornerRadius = 3
        band.anchorPoint = CGPoint(x: 0, y: 0.5)
        band.frame = CGRect(x: field.frame.minX - 2, y: field.frame.midY - 13, width: width, height: 26)
        host.insertSublayer(band, below: field.layer)
        let grow = CABasicAnimation(keyPath: "transform.scale.x")
        grow.fromValue = 0.001
        grow.toValue = 1
        grow.duration = 0.2
        grow.timingFunction = Motion.easeInOut
        band.add(grow, forKey: "grow")
        let ghost = NSTextField(labelWithString: text)
        ghost.font = Theme.captureFont
        ghost.textColor = theme.colors.onHighlighter.nsColor
        ghost.sizeToFit()
        ghost.frame.origin = CGPoint(x: field.frame.minX + 2, y: field.frame.midY - ghost.frame.height / 2)
        addSubview(ghost)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
            band.removeFromSuperlayer()
            ghost.removeFromSuperview()
            completion()
        }
    }

    // MARK: - Drag to reorder / move across lists

    private func trackReorder(from row: NoteRowView, event mouseDown: NSEvent) {
        guard let window else { return }
        let start = mouseDown.locationInWindow
        var dragging = false
        var insertion = 0
        var dropListID: String?

        while let event = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if event.type == .leftMouseUp { break }
            let dx = event.locationInWindow.x - start.x
            let dy = event.locationInWindow.y - start.y
            if !dragging {
                guard hypot(dx, dy) > Metrics.dragActivationDistance else { continue }
                dragging = true
                row.alphaValue = 0.45
                NSCursor.closedHand.push()
            }
            if let overList = tabs.listID(atWindowPoint: event.locationInWindow), overList != notebook.activeListID {
                dropListID = overList
                tabs.setDropTarget(listID: overList)
                dropIndicator.isHidden = true
            } else {
                dropListID = nil
                tabs.setDropTarget(listID: nil)
                _ = listDocument.autoscroll(with: event)
                let y = listDocument.convert(event.locationInWindow, from: nil).y
                insertion = NoteListLayout.insertionIndex(yFromTop: y, rowHeights: rowHeights, gap: Metrics.rowGap)
                showDropIndicator(at: insertion)
            }
        }

        if dragging { NSCursor.pop() }
        row.alphaValue = 1
        dropIndicator.isHidden = true
        tabs.setDropTarget(listID: nil)
        guard dragging else { return }
        if let dropListID {
            onMoveNoteToList?(row.note.id, dropListID)
        } else {
            onReorder?(row.note.id, insertion)
        }
    }

    private func moveNote(id: String, by delta: Int) {
        guard let from = notebook.activeList.notes.firstIndex(where: { $0.id == id }) else { return }
        // Insert-before `from` or `from + 1` is a no-op; one slot further is a real swap.
        onReorder?(id, delta < 0 ? from - 1 : from + 2)
    }

    private func showDropIndicator(at index: Int) {
        let y = NoteListLayout.insertionLineYFromTop(index: index, rowHeights: rowHeights, gap: Metrics.rowGap)
        dropIndicator.frame = NSRect(x: 6, y: y - 1.5, width: listDocument.bounds.width - 12, height: 3)
        dropIndicator.isHidden = false
    }
}

// MARK: - Capture field

extension PanelView: NSTextFieldDelegate {
    func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
        guard control === field else { return false }
        switch sel {
        case #selector(insertNewline(_:)):
            let text = field.stringValue
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return true }
            if mode == .quickAdd {
                confirmQuickAdd(text: text) { [weak self] in
                    self?.field.stringValue = ""
                    self?.onDraftChange?("")
                    self?.onAddNote?(text)
                }
            } else {
                field.stringValue = ""
                onDraftChange?("")
                onAddNote?(text)
            }
            return true
        case #selector(cancelOperation(_:)):
            onRequestClose?()
            return true
        case #selector(moveDown(_:)):
            if mode == .full { select(selection.down(count: notebook.activeList.notes.count)) }
            return true
        default:
            return false
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        onDraftChange?(field.stringValue)
        fitWidthToDraft()
    }
}

// MARK: - Small views

/// Flipped document view for the notes list (origin at the top).
final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// The highlighter line that marks where a dragged note will land. Never takes hits.
private final class DropIndicatorView: NSView {
    var color: NSColor = .systemYellow { didSet { layer?.backgroundColor = color.cgColor } }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 1.5
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// What the list area shows with no notes: a hint that teaches the next step, or, right after a
/// check-off emptied the list, "All clear." with a highlighter swipe under it.
final class EmptyStateView: NSView {
    var theme: Theme? {
        didSet {
            label.textColor = theme?.colors.textDim.nsColor
            underline.backgroundColor = theme?.colors.highlighter.cgColor
        }
    }

    private let label = NSTextField(labelWithString: "")
    private let underline = CALayer()

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        label.font = Theme.noteFont
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -2),
        ])
        underline.cornerRadius = 2
        layer?.addSublayer(underline)
        underline.isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func showHint() {
        label.stringValue = "Nothing here yet. Type above and press Return."
        underline.isHidden = true
    }

    func showAllClear() {
        label.stringValue = "All clear."
        layoutSubtreeIfNeeded()
        let width = label.intrinsicContentSize.width + 6
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        underline.isHidden = false
        underline.anchorPoint = CGPoint(x: 0, y: 0.5)
        underline.frame = CGRect(x: -3, y: label.frame.maxY - 7, width: width, height: 7)
        CATransaction.commit()
        guard !Motion.reduced else { return }
        let grow = CABasicAnimation(keyPath: "transform.scale.x")
        grow.fromValue = 0.001
        grow.toValue = 1
        grow.duration = 0.36
        grow.beginTime = CACurrentMediaTime() + 0.08
        grow.fillMode = .backwards
        grow.timingFunction = Motion.easeOut
        underline.add(grow, forKey: "grow")
    }
}

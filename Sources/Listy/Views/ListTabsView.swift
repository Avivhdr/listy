import Cocoa

// =============================================
// ListTabsView: the panel's list switcher
// =============================================
//
// A horizontal strip of tabs, one per note list, with a round "+" pinned at the trailing end. The
// active tab is lit; tapping a tab switches lists, double-clicking (or the right-click menu)
// renames it, right-click also copies its notes, deletes it or sets an emoji accent, and dragging a tab past the
// activation distance reorders the strip. The strip scrolls horizontally when it has more tabs than
// fit; the "+" sits outside the scroll so it is always reachable.
//
// The active tab is the one place yellow sits behind a label: a highlighter fill with
// on-highlighter ink. It holds no list state: the panel renders a Notebook into it and gets
// intents back through the callbacks.
//
// It is also the drop target for a note dragged out of the list below: PanelView asks
// `listID(atWindowPoint:)` while a note drag is in flight.

final class ListTabsView: NSView {

    var onSelect: ((String) -> Void)?
    var onAdd: (() -> Void)?
    var onRename: ((String, String) -> Void)?
    var onDelete: ((String) -> Void)?
    var onReorder: ((String, Int) -> Void)?
    var onSetAccent: ((String, String?) -> Void)?
    var onCopy: ((String) -> Void)?
    var theme: Theme? { didSet { tabs.forEach { $0.theme = theme }; addButton.theme = theme } }

    /// The emoji choices offered in a tab's right-click menu. Deliberately a small, neutral set —
    /// glanceable marks, never a second color.
    private static let accentChoices = ["📥", "💼", "🏠", "📚", "✅", "💡", "🎯", "🔥", "⭐️", "🌱"]

    private let scrollView = NSScrollView()
    private let tabsStack = NSStackView()
    private let addButton = GlyphButton(symbol: "plus", label: "New list", pointSize: 10)

    private var tabs: [ListTabView] { tabsStack.arrangedSubviews.compactMap { $0 as? ListTabView } }
    private var activeListID: String = ""
    /// The tab whose right-click menu is open, so the menu's actions know their target.
    private weak var menuTab: ListTabView?

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: Metrics.cardMinWidth, height: Metrics.tabsHeight))
        setup()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setup() {
        tabsStack.orientation = .horizontal
        tabsStack.alignment = .centerY
        tabsStack.spacing = Metrics.tabGap
        tabsStack.translatesAutoresizingMaskIntoConstraints = false
        tabsStack.setHuggingPriority(.required, for: .horizontal)

        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasHorizontalScroller = false   // scroll by trackpad/shift-wheel; no chrome bar
        scrollView.hasVerticalScroller = false
        scrollView.horizontalScrollElasticity = .allowed
        scrollView.verticalScrollElasticity = .none
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        let doc = FlippedClipDocument()
        doc.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(tabsStack)
        scrollView.documentView = doc
        addSubview(scrollView)

        addButton.target = self
        addButton.action = #selector(addClicked)
        addButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(addButton)

        NSLayoutConstraint.activate([
            addButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            addButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            addButton.widthAnchor.constraint(equalToConstant: Metrics.addTabSize),
            addButton.heightAnchor.constraint(equalToConstant: Metrics.addTabSize),

            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: addButton.leadingAnchor, constant: -Metrics.tabGap),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            doc.leadingAnchor.constraint(equalTo: tabsStack.leadingAnchor),
            doc.trailingAnchor.constraint(equalTo: tabsStack.trailingAnchor),
            doc.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),
            doc.bottomAnchor.constraint(equalTo: scrollView.contentView.bottomAnchor),
            tabsStack.centerYAnchor.constraint(equalTo: doc.centerYAnchor),
        ])
    }

    // MARK: - Rendering

    /// Rebuild the strip from `lists`, lighting `activeListID`. Full rebuild — the list count is
    /// small, and it keeps rendering the single source of truth rather than diffing.
    func render(lists: [(id: String, name: String, accent: String?, count: Int)], activeListID: String) {
        self.activeListID = activeListID
        tabsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for list in lists {
            let tab = ListTabView(id: list.id, name: list.name, accent: list.accent)
            tab.noteCount = list.count
            tab.theme = theme
            tab.isActive = (list.id == activeListID)
            tab.onMouseDown = { [weak self] t, e in self?.tabPressed(t, event: e) }
            tab.onRightMouseDown = { [weak self] t, e in self?.showMenu(for: t, event: e) }
            tab.onCommitRename = { [weak self] id, name in self?.onRename?(id, name) }
            tabsStack.addArrangedSubview(tab)
        }
    }

    // MARK: - Note drop target (a note dragged out of the list below)

    /// The list id under `windowPoint` if it falls on a tab, else nil. Used by PanelView
    /// while a note is being dragged so a drop onto another list moves it there.
    func listID(atWindowPoint windowPoint: NSPoint) -> String? {
        for tab in tabs {
            let inTab = tab.convert(windowPoint, from: nil)
            if tab.bounds.contains(inTab) { return tab.id }
        }
        return nil
    }

    /// Highlight the tab a dragged note is hovering over (or clear it with nil).
    func setDropTarget(listID: String?) {
        for tab in tabs { tab.isDropTarget = (tab.id == listID) }
    }

    /// Open the rename editor on a list's tab (a freshly added list starts this way).
    func beginRename(listID: String) {
        layoutSubtreeIfNeeded()
        guard let tab = tabs.first(where: { $0.id == listID }) else { return }
        scrollView.contentView.scrollToVisible(tab.frame)
        tab.beginRename()
    }

    /// True while a tab's rename editor is open, so the panel doesn't steal its keys.
    var isRenaming: Bool { tabs.contains { $0.isRenaming } }

    // MARK: - Actions

    @objc private func addClicked() { onAdd?() }

    /// Tell a press on a tab apart from a drag of it: a plain click selects; travel past the
    /// activation distance reorders. Runs its own event loop, matching the note-row reorder.
    private func tabPressed(_ tab: ListTabView, event mouseDown: NSEvent) {
        guard let window else { return }
        let startX = mouseDown.locationInWindow.x
        var dragging = false
        var lastX = startX

        while let event = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if event.type == .leftMouseUp { break }
            lastX = event.locationInWindow.x
            let dx = lastX - startX
            let dy = event.locationInWindow.y - mouseDown.locationInWindow.y
            if !dragging {
                guard hypot(dx, dy) > Metrics.dragActivationDistance else { continue }
                dragging = true
                tab.alphaValue = 0.5
                NSCursor.closedHand.push()
            }
        }

        if dragging {
            NSCursor.pop()
            tab.alphaValue = 1
            onReorder?(tab.id, insertionIndex(atWindowX: lastX, moving: tab))
        } else {
            onSelect?(tab.id)
        }
    }

    /// Insert-before index for a tab dropped at window x, by comparing against the other tabs'
    /// horizontal midpoints. Variable-width tabs, so this reads live frames rather than a stride.
    private func insertionIndex(atWindowX windowX: CGFloat, moving: ListTabView) -> Int {
        var index = 0
        for tab in tabs where tab !== moving {
            let midX = tab.convert(NSPoint(x: tab.bounds.midX, y: 0), to: nil).x
            if windowX > midX { index += 1 } else { break }
        }
        return index
    }

    // MARK: - Context menu

    private func showMenu(for tab: ListTabView, event: NSEvent) {
        menuTab = tab
        let menu = NSMenu()
        menu.autoenablesItems = false
        let copy = menu.addItem(withTitle: "Copy Items", action: #selector(menuCopy), keyEquivalent: "")
        copy.isEnabled = tab.noteCount > 0
        menu.addItem(.separator())
        menu.addItem(withTitle: "Rename", action: #selector(menuRename), keyEquivalent: "")
        menu.addItem(withTitle: "Delete List", action: #selector(menuDelete), keyEquivalent: "")
        menu.addItem(.separator())

        let accentItem = NSMenuItem(title: "Emoji", action: nil, keyEquivalent: "")
        let accentMenu = NSMenu()
        for emoji in Self.accentChoices {
            let item = NSMenuItem(title: emoji, action: #selector(menuSetAccent(_:)), keyEquivalent: "")
            item.representedObject = emoji
            item.target = self
            item.state = (tab.accent == emoji) ? .on : .off
            accentMenu.addItem(item)
        }
        accentMenu.addItem(.separator())
        let none = NSMenuItem(title: "None", action: #selector(menuSetAccent(_:)), keyEquivalent: "")
        none.representedObject = nil
        none.target = self
        none.state = (tab.accent == nil) ? .on : .off
        accentMenu.addItem(none)
        accentItem.submenu = accentMenu
        menu.addItem(accentItem)

        menu.items.forEach { if $0.action != nil { $0.target = self } }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: tab.bounds.maxY), in: tab)
    }

    @objc private func menuCopy() { if let id = menuTab?.id { onCopy?(id) } }
    @objc private func menuRename() { menuTab?.beginRename() }
    @objc private func menuDelete() { if let id = menuTab?.id { onDelete?(id) } }
    @objc private func menuSetAccent(_ sender: NSMenuItem) {
        guard let id = menuTab?.id else { return }
        onSetAccent?(id, sender.representedObject as? String)
    }
}

/// A flipped document so the tab strip lays out from the leading edge; also clips nothing itself
/// (the scroll view clips), it exists only to host the stack inside the scroll's content.
private final class FlippedClipDocument: NSView {
    override var isFlipped: Bool { true }
}

// =============================================
// ListTabView — one tab
// =============================================

final class ListTabView: NSView {

    let id: String
    private(set) var name: String
    private(set) var accent: String?
    /// How many notes the list holds, so the right-click menu can grey out Copy Items when empty.
    var noteCount = 0

    var isActive = false { didSet { refreshAppearance() } }
    var isDropTarget = false { didSet { refreshAppearance() } }

    var onMouseDown: ((ListTabView, NSEvent) -> Void)?
    var onRightMouseDown: ((ListTabView, NSEvent) -> Void)?
    var onCommitRename: ((String, String) -> Void)?

    private let label = NSTextField(labelWithString: "")
    private let editField = NSTextField()
    private(set) var isRenaming = false
    var theme: Theme? { didSet { refreshAppearance() } }
    private var isHovering = false
    private var hoverArea: NSTrackingArea?

    init(id: String, name: String, accent: String?) {
        self.id = id
        self.name = name
        self.accent = accent
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = Metrics.tabsHeight / 2
        setup()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var font: NSFont { Theme.tabFont }

    private func setup() {
        label.font = font
        label.lineBreakMode = .byTruncatingTail
        label.isSelectable = false
        label.isEditable = false
        label.drawsBackground = false
        label.isBordered = false
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        let cell = InsetTextFieldCell(textCell: "")
        cell.isEditable = true
        cell.isSelectable = true
        cell.usesSingleLineMode = true
        cell.textInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        editField.cell = cell
        editField.font = font
        editField.isBordered = false
        editField.drawsBackground = false
        editField.focusRingType = .none
        editField.wantsLayer = true
        editField.layer?.cornerRadius = Metrics.tabsHeight / 2
        editField.delegate = self
        editField.isHidden = true
        editField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(editField)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: Metrics.tabsHeight),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Metrics.tabHPadding),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Metrics.tabHPadding),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            editField.leadingAnchor.constraint(equalTo: leadingAnchor),
            editField.trailingAnchor.constraint(equalTo: trailingAnchor),
            editField.centerYAnchor.constraint(equalTo: centerYAnchor),
            editField.heightAnchor.constraint(equalTo: heightAnchor),
        ])
        refreshText()
        refreshAppearance()
    }

    private var displayString: String {
        guard let accent, !accent.isEmpty else { return name }
        return "\(accent) \(name)"
    }

    private func refreshText() {
        label.stringValue = displayString
        setAccessibilityLabel(name)
        invalidateIntrinsicContentSize()
    }

    override var intrinsicContentSize: NSSize {
        let textWidth = (displayString as NSString).size(withAttributes: [.font: font]).width
        let width = min(ceil(textWidth) + 2 * Metrics.tabHPadding, Metrics.tabMaxWidth)
        return NSSize(width: max(width, Metrics.tabsHeight), height: Metrics.tabsHeight)
    }

    private func refreshAppearance() {
        guard let colors = theme?.colors else { return }
        let fill: NSColor
        if isActive {
            fill = colors.highlighter.nsColor
        } else if isHovering || isDropTarget {
            fill = colors.field.nsColor
        } else {
            fill = .clear
        }
        layer?.backgroundColor = fill.cgColor
        // A dragged note's target tab gets a highlighter rim, so the drop is unmistakable.
        layer?.borderWidth = isDropTarget ? 2 : 0
        layer?.borderColor = colors.highlighter.cgColor
        label.textColor = (isActive ? colors.onHighlighter : colors.textDim).nsColor
        editField.textColor = colors.text.nsColor
        editField.layer?.backgroundColor = colors.field.cgColor
        appearance = theme?.appearance
    }

    // MARK: - Mouse

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // Claim the whole tab so the inner label never becomes the hit target and eats the first click
    // over a background window. While renaming, let the editor
    // field receive clicks so the caret places normally.
    override func hitTest(_ point: NSPoint) -> NSView? {
        if isRenaming { return super.hitTest(point) }
        return super.hitTest(point) != nil ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount >= 2 { beginRename(); return }
        onMouseDown?(self, event)
    }

    override func rightMouseDown(with event: NSEvent) {
        onRightMouseDown?(self, event)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: bounds,
                                  options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        hoverArea = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) { isHovering = true; refreshAppearance() }
    override func mouseExited(with event: NSEvent) { isHovering = false; refreshAppearance() }

    // MARK: - Inline rename

    func beginRename() {
        guard !isRenaming else { return }
        isRenaming = true
        editField.stringValue = name
        label.isHidden = true
        editField.isHidden = false
        window?.makeFirstResponder(editField)
        if let theme { FieldEditorStyle.apply(to: editField, theme: theme) }
        editField.currentEditor()?.selectAll(nil)
    }

    private func commitRename() {
        guard isRenaming else { return }
        let newName = editField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        endRenameUI()
        if !newName.isEmpty, newName != name {
            name = newName
            refreshText()
            onCommitRename?(id, newName)
        }
    }

    private func cancelRename() {
        guard isRenaming else { return }
        endRenameUI()
    }

    private func endRenameUI() {
        isRenaming = false
        editField.isHidden = true
        label.isHidden = false
        if window?.firstResponder === editField.currentEditor() {
            window?.makeFirstResponder(nil)
        }
        enclosingPanelView?.focusCaptureField()
    }
}

extension ListTabView: NSTextFieldDelegate {
    func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
        guard control === editField else { return false }
        if sel == #selector(insertNewline(_:)) { commitRename(); return true }
        if sel == #selector(cancelOperation(_:)) { cancelRename(); return true }
        return false
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard isRenaming else { return }
        commitRename()
    }
}

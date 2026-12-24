import Cocoa

// =============================================
// ListController
// =============================================
//
// Owns the list state (a Notebook value, the undo history, the draft) and the panel. Every intent
// the panel reports is applied as a Model transition, persisted, and rendered back. No list rule
// lives here: ordering, clamping, where a moved or restored note lands are all Notebook's.

final class ListController {

    let window = PanelWindow()

    private let store: StateStore
    private(set) var state: PersistedState
    private var notebook: Notebook
    private var undo = UndoHistory()
    private var outsideClicks: OutsideClickMonitor?
    private var draftSave: DispatchWorkItem?

    /// Extra screen rects that count as "inside" for click-outside (the menu bar button, so
    /// clicking it toggles instead of closing and reopening).
    var extraInsideRects: () -> [NSRect] = { [] }
    var onOpenSettings: (() -> Void)?

    var isOpen: Bool { window.isVisible && !window.isDismissing }
    var mode: PanelView.Mode { window.card.mode }

    init(store: StateStore = StateStore()) {
        self.store = store
        state = store.load()
        if state.lists.isEmpty {
            notebook = Notebook(lists: [NoteList(name: Config.defaultListName)])
        } else {
            notebook = Notebook(lists: state.lists.map(\.noteList), activeListID: state.activeListID)
        }
        wireIntents()
        applyTheme()
        window.card.draft = state.draft
        window.topCentre = state.panelTopCentre
        window.onMove = { [weak self] point in
            self?.state.panelTopCentre = point
            self?.persist()
        }
        window.card.render(notebook, animated: false)
        persist()

        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: window,
                                               queue: .main) { [weak self] _ in
            // Spotlight-style: if focus goes elsewhere (⌘Tab, another app's window), put it away.
            guard let self, self.isOpen else { return }
            self.close()
        }
    }

    // MARK: - Open and close

    func toggle() {
        if isOpen { close() } else { open(.full) }
    }

    /// The quick-add shortcut: opens just the field; pressed again in quick mode, closes.
    /// If the full list is already open, it only puts the cursor back in the field.
    func toggleQuickAdd() {
        if isOpen {
            if mode == .quickAdd { close() } else { window.card.focusCaptureField() }
        } else {
            open(.quickAdd)
        }
    }

    func open(_ mode: PanelView.Mode) {
        applyTheme()
        window.card.setMode(mode)
        window.card.render(notebook, animated: false)
        window.present()
        startOutsideClicks()
    }

    func close() {
        outsideClicks?.stop()
        outsideClicks = nil
        state.draft = window.card.draft
        persist()
        window.dismiss()
    }

    private func startOutsideClicks() {
        let monitor = OutsideClickMonitor(
            insideRects: { [weak self] in
                guard let self else { return [] }
                return [self.window.cardScreenFrame] + self.extraInsideRects()
            },
            onOutsideClick: { [weak self] in self?.close() })
        monitor.start()
        outsideClicks = monitor
    }

    // MARK: - Settings-driven state

    func update(_ change: (inout PersistedState) -> Void) {
        change(&state)
        state = state.normalized()
        persist()
        applyTheme()
    }

    func applyTheme() {
        let systemIsDark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        window.apply(theme: Theme(ListyPalette.scheme(for: state.appearance, systemIsDark: systemIsDark)))
    }

    // MARK: - Intents

    private func wireIntents() {
        let card = window.card
        card.onAddNote = { [weak self] text in
            guard let self else { return }
            self.change(animated: true) { $0.addingNote(text: text) }
            if self.mode == .quickAdd { self.close() }
        }
        card.onCheck = { [weak self] id in self?.remove(id, checked: true) }
        card.onDelete = { [weak self] id in self?.remove(id, checked: false) }
        card.onEdit = { [weak self] id, text in self?.change { $0.editingNote(id: id, text: text) } }
        card.onReorder = { [weak self] id, index in self?.change { $0.movingNote(id: id, before: index) } }
        // A note dropped on another list's tab lands on top there, like a new note would.
        card.onMoveNoteToList = { [weak self] id, listID in
            self?.change(animated: true) { $0.movingNote(id: id, toListID: listID, before: 0) }
        }
        card.onRequestClose = { [weak self] in self?.close() }
        card.onUndo = { [weak self] in self?.undoRemoval() }
        card.onCycleList = { [weak self] delta in self?.cycleList(by: delta) }
        card.onDraftChange = { [weak self] text in self?.draftChanged(text) }
        card.onOpenSettings = { [weak self] in self?.onOpenSettings?() }

        card.onSelectList = { [weak self] id in self?.change { $0.activating(id: id) } }
        card.onAddList = { [weak self] in
            guard let self else { return }
            let before = self.notebook.lists.count
            self.change { $0.addingList(named: Config.newListName) }
            if self.notebook.lists.count > before { self.window.card.beginRenamingList(id: self.notebook.activeListID) }
        }
        card.onRenameList = { [weak self] id, name in self?.change { $0.renamingList(id: id, to: name) } }
        card.onDeleteList = { [weak self] id in self?.change { $0.removingList(id: id) } }
        card.onReorderList = { [weak self] id, index in self?.change { $0.movingList(id: id, before: index) } }
        card.onSetListAccent = { [weak self] id, accent in self?.change { $0.settingAccent(id: id, accent: accent) } }
        card.onCopyList = { [weak self] id in self?.copyList(id: id) }
    }

    /// Put a list's notes on the general pasteboard as plain text, to paste into a chat or a doc.
    func copyList(id: String) {
        guard let list = notebook.lists.first(where: { $0.id == id }), !list.notes.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(list.copyText, forType: .string)
    }

    /// Capture a note from a URL or a notification. Same transition as Enter in the capture
    /// field, then persist and re-render. Does not open the panel, take focus, clear the draft,
    /// or close quick add. Returns false when the text is blank or the named list does not exist.
    @discardableResult
    func captureExternal(_ request: ExternalAdd) -> Bool {
        let next = notebook.addingNote(text: request.text, toListNamed: request.listName)
        guard next != notebook else {
            NSLog("Listy: external add was ignored")
            return false
        }
        change(animated: true) { _ in next }
        NSLog("Listy: external add saved")
        return true
    }

    /// Apply a Notebook transition, persist it, and render it.
    private func change(animated: Bool = false, restored: Set<String> = [],
                        _ transform: (Notebook) -> Notebook) {
        let next = transform(notebook)
        guard next != notebook else { return }
        notebook = next
        persist()
        window.card.render(notebook, animated: animated, restored: restored)
    }

    private func remove(_ id: String, checked: Bool) {
        guard let result = notebook.removingNoteRecorded(id: id) else { return }
        undo = undo.pushing(result.removed)
        let emptied = result.notebook.activeList.notes.isEmpty && notebook.activeList.notes.contains { $0.id == id }
        change(animated: true) { _ in result.notebook }
        window.card.selectionAfterRemoval()
        if checked, state.soundsEnabled { Sounds.play(emptied ? .listEmptied : .checkOff) }
    }

    private func undoRemoval() {
        guard let popped = undo.popping() else { NSSound.beep(); return }
        undo = popped.history
        let entry = popped.entry
        change(animated: true, restored: [entry.note.id]) { notebook in
            let restored = notebook.restoring(entry)
            // Show the list the note came back to.
            guard let home = restored.listID(containingNote: entry.note.id) else { return restored }
            return restored.activating(id: home)
        }
    }

    private func cycleList(by delta: Int) {
        let lists = notebook.lists
        guard lists.count > 1, let index = lists.firstIndex(where: { $0.id == notebook.activeListID }) else { return }
        let next = (index + delta + lists.count) % lists.count
        change { $0.activating(id: lists[next].id) }
    }

    private func draftChanged(_ text: String) {
        state.draft = text
        draftSave?.cancel()
        let save = DispatchWorkItem { [weak self] in self?.persist() }
        draftSave = save
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: save)
    }

    private func persist() {
        state.lists = notebook.lists.map(PersistedNoteList.init)
        state.activeListID = notebook.activeListID
        store.save(state)
    }

    // MARK: - Debug access

    #if DEBUG
    var debugNotebook: Notebook { notebook }
    #endif
}

// =============================================
// Sounds
// =============================================

enum Sounds {
    enum Cue { case checkOff, listEmptied }

    private static let checkOff: NSSound? = {
        let sound = NSSound(named: "Pop")
        sound?.volume = 0.35
        return sound
    }()

    private static let emptied: NSSound? = {
        let sound = NSSound(named: "Glass")
        sound?.volume = 0.3
        return sound
    }()

    static func play(_ cue: Cue) {
        let sound = cue == .checkOff ? checkOff : emptied
        sound?.stop()
        sound?.play()
    }
}

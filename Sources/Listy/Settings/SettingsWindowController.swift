import Cocoa

// =============================================
// SettingsWindowController
// =============================================
//
// One small window: the two global shortcuts (each with a recorder and a warning when another app
// holds the combo), appearance, sounds, and launch at login. It holds no state of its own; it
// shows what it's given and reports changes through callbacks.

struct SettingsSnapshot {
    var openListHotKey: KeyCombo
    var quickAddHotKey: KeyCombo
    var openListTaken: Bool
    var quickAddTaken: Bool
    var appearance: AppearanceMode
    var soundsEnabled: Bool
    var launchAtLogin: Bool
}

final class SettingsWindowController: NSWindowController, NSWindowDelegate {

    var onOpenListHotKey: ((KeyCombo) -> Void)?
    var onQuickAddHotKey: ((KeyCombo) -> Void)?
    var onAppearance: ((AppearanceMode) -> Void)?
    var onSounds: ((Bool) -> Void)?
    var onLaunchAtLogin: ((Bool) -> Void)?

    private let openListRecorder = ShortcutRecorderControl()
    private let quickAddRecorder = ShortcutRecorderControl()
    private let openListWarning = SettingsWindowController.warningLabel()
    private let quickAddWarning = SettingsWindowController.warningLabel()
    private let appearancePopup = NSPopUpButton()
    private let soundsCheckbox = NSButton(checkboxWithTitle: "Play a sound when I check off a note", target: nil, action: nil)
    private let loginCheckbox = NSButton(checkboxWithTitle: "Open Listy when I log in", target: nil, action: nil)

    private static let appearanceOrder: [(AppearanceMode, String)] = [
        (.system, "Match System"), (.light, "Light"), (.dark, "Dark"),
    ]

    init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 250),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Listy Settings"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
        build()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private static func warningLabel() -> NSTextField {
        let label = NSTextField(labelWithString: "Another app is using this shortcut.")
        label.font = .systemFont(ofSize: 11)
        label.textColor = .systemRed
        label.isHidden = true
        return label
    }

    private func build() {
        openListRecorder.onCapture = { [weak self] in self?.onOpenListHotKey?($0) }
        quickAddRecorder.onCapture = { [weak self] in self?.onQuickAddHotKey?($0) }

        for (_, title) in Self.appearanceOrder { appearancePopup.addItem(withTitle: title) }
        appearancePopup.target = self
        appearancePopup.action = #selector(appearanceChanged)
        soundsCheckbox.target = self
        soundsCheckbox.action = #selector(soundsChanged)
        loginCheckbox.target = self
        loginCheckbox.action = #selector(loginChanged)

        let openListRow = NSStackView(views: [openListRecorder, openListWarning])
        openListRow.orientation = .vertical
        openListRow.alignment = .leading
        openListRow.spacing = 4
        let quickAddRow = NSStackView(views: [quickAddRecorder, quickAddWarning])
        quickAddRow.orientation = .vertical
        quickAddRow.alignment = .leading
        quickAddRow.spacing = 4

        let grid = NSGridView(views: [
            [label("Open the list:"), openListRow],
            [label("Quick add:"), quickAddRow],
            [label("Appearance:"), appearancePopup],
            [NSGridCell.emptyContentView, soundsCheckbox],
            [NSGridCell.emptyContentView, loginCheckbox],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.rowSpacing = 14
        grid.columnSpacing = 10
        grid.translatesAutoresizingMaskIntoConstraints = false
        for recorder in [openListRecorder, quickAddRecorder] {
            recorder.widthAnchor.constraint(greaterThanOrEqualToConstant: 120).isActive = true
        }

        let content = NSView()
        content.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: content.topAnchor, constant: 24),
            grid.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 28),
            grid.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -28),
            grid.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -24),
        ])
        window?.contentView = content
        // Size the window to the grid, so rows keep their natural spacing.
        content.layoutSubtreeIfNeeded()
        window?.setContentSize(content.fittingSize)
    }

    private func label(_ text: String) -> NSTextField {
        NSTextField(labelWithString: text)
    }

    func show(_ snapshot: SettingsSnapshot) {
        render(snapshot)
        // Settings is a normal window, so here (and only here) Listy activates.
        NSApp.activate(ignoringOtherApps: true)
        if window?.isVisible != true { window?.center() }
        window?.makeKeyAndOrderFront(nil)
    }

    func render(_ snapshot: SettingsSnapshot) {
        openListRecorder.setCombo(snapshot.openListHotKey)
        quickAddRecorder.setCombo(snapshot.quickAddHotKey)
        openListWarning.isHidden = !snapshot.openListTaken
        quickAddWarning.isHidden = !snapshot.quickAddTaken
        let index = Self.appearanceOrder.firstIndex { $0.0 == snapshot.appearance } ?? 0
        appearancePopup.selectItem(at: index)
        soundsCheckbox.state = snapshot.soundsEnabled ? .on : .off
        loginCheckbox.state = snapshot.launchAtLogin ? .on : .off
    }

    @objc private func appearanceChanged() {
        let index = max(0, appearancePopup.indexOfSelectedItem)
        onAppearance?(Self.appearanceOrder[index].0)
    }

    @objc private func soundsChanged() { onSounds?(soundsCheckbox.state == .on) }
    @objc private func loginChanged() { onLaunchAtLogin?(loginCheckbox.state == .on) }
}

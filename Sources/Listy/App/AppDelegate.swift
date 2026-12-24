import Cocoa
import ServiceManagement

// =============================================
// AppDelegate
// =============================================
//
// The app shell: the menu bar item, the two global shortcuts, Settings, and launch at login. The
// list itself belongs to ListController.

final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem?
    private var controller: ListController!
    private let settings = SettingsWindowController()
    private let updater = Updater()
    private let openListHotKey = GlobalHotKey()
    private let quickAddHotKey = GlobalHotKey()
    private(set) var openListTaken = false
    private(set) var quickAddTaken = false
    private var openListMenuItem: NSMenuItem?
    private var quickAddMenuItem: NSMenuItem?
    private var appearanceObservation: NSKeyValueObservation?
    private var externalAdd: ExternalAddBridge?
    /// URLs that arrive before the controller exists, drained at the end of launch.
    private var pendingExternalURLs: [URL] = []
    #if DEBUG
    private var debugHooks: DebugHooks?
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller = ListController(store: Self.makeStore())
        controller.onOpenSettings = { [weak self] in self?.openSettings() }
        controller.extraInsideRects = { [weak self] in
            guard let button = self?.statusItem?.button, let window = button.window else { return [] }
            return [window.convertToScreen(button.convert(button.bounds, to: nil))]
        }

        setUpStatusItem()
        updater.onChange = { [weak self] in self?.renderStatusItem() }
        updater.start()
        openListHotKey.onPress = { [weak self] in self?.controller.toggle() }
        quickAddHotKey.onPress = { [weak self] in self?.controller.toggleQuickAdd() }
        registerHotKeys()
        wireSettings()
        setUpLaunchAtLoginOnFirstRun()

        appearanceObservation = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            DispatchQueue.main.async { self?.controller.applyTheme() }
        }

        #if DEBUG
        debugHooks = DebugHooks(controller: controller)
        #endif

        externalAdd = ExternalAddBridge(controller: controller)
        let pending = pendingExternalURLs
        pendingExternalURLs = []
        pending.forEach { externalAdd?.handle(url: $0) }
    }

    /// `listy://add?text=…` from `open -g`. Do not activate: the caller asked to stay in the background.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let externalAdd else {
            pendingExternalURLs.append(contentsOf: urls)
            return
        }
        urls.forEach { externalAdd.handle(url: $0) }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if controller.isOpen { controller.close() }
    }

    /// The real store, or in Debug builds a throwaway key passed as `-ListyDebugStoreKey <key>`, so
    /// test runs never touch real notes.
    private static func makeStore() -> StateStore {
        #if DEBUG
        if let key = UserDefaults.standard.string(forKey: "ListyDebugStoreKey") { return StateStore(key: key) }
        #endif
        return StateStore()
    }

    // MARK: - Menu bar

    private func setUpStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
        renderStatusItem()
    }

    /// The checklist, with a dot in its corner while an update waits. The dot is the whole notice:
    /// a scheduled check never opens a window.
    private func renderStatusItem() {
        let label = updater.waitingVersion.map { "Listy, update to \($0) available" } ?? "Listy"
        guard let symbol = NSImage(systemSymbolName: "checklist", accessibilityDescription: label) else { return }
        var image = symbol
        if updater.waitingVersion != nil {
            let size = NSSize(width: symbol.size.width + 4, height: symbol.size.height + 2)
            image = NSImage(size: size, flipped: false) { _ in
                symbol.draw(in: NSRect(origin: .zero, size: symbol.size))
                let dot = NSRect(x: size.width - 6, y: size.height - 6, width: 6, height: 6)
                NSGraphicsContext.current?.compositingOperation = .clear
                NSBezierPath(ovalIn: dot.insetBy(dx: -1.5, dy: -1.5)).fill()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                NSColor.black.setFill()
                NSBezierPath(ovalIn: dot).fill()
                return true
            }
            image.accessibilityDescription = label
        }
        image.isTemplate = true
        statusItem?.button?.image = image
        statusItem?.button?.toolTip = updater.waitingVersion.map { "Update to Listy \($0) available" }
    }

    /// Left-click toggles the list; right-click or ⌃-click shows the menu.
    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        let wantsMenu = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        guard wantsMenu else { controller.toggle(); return }
        if controller.isOpen { controller.close() }
        statusItem?.menu = buildMenu()
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        let open = NSMenuItem(title: "Open List  \(controller.state.openListHotKey.displayString)",
                              action: #selector(openListFromMenu), keyEquivalent: "")
        let quick = NSMenuItem(title: "Quick Add  \(controller.state.quickAddHotKey.displayString)",
                               action: #selector(quickAddFromMenu), keyEquivalent: "")
        menu.addItem(open)
        menu.addItem(quick)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ","))
        let update = updater.waitingVersion.map { "Update to Listy \($0)…" } ?? "Check for Updates…"
        menu.addItem(NSMenuItem(title: update, action: #selector(checkForUpdates), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Listy", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        for item in menu.items where item.action != #selector(NSApplication.terminate(_:)) { item.target = self }
        return menu
    }

    @objc private func openListFromMenu() { controller.open(.full) }
    @objc private func checkForUpdates() { updater.checkForUpdates() }
    @objc private func quickAddFromMenu() { controller.open(.quickAdd) }

    // MARK: - Shortcuts

    private func registerHotKeys() {
        openListTaken = !openListHotKey.register(controller.state.openListHotKey)
        quickAddTaken = !quickAddHotKey.register(controller.state.quickAddHotKey)
        if openListTaken { NSLog("Listy: open-list shortcut %@ is taken", controller.state.openListHotKey.displayString) }
        if quickAddTaken { NSLog("Listy: quick-add shortcut %@ is taken", controller.state.quickAddHotKey.displayString) }
    }

    // MARK: - Settings

    private func wireSettings() {
        settings.onOpenListHotKey = { [weak self] combo in
            self?.controller.update { $0.openListHotKey = combo }
            self?.registerHotKeys()
            self?.refreshSettings()
        }
        settings.onQuickAddHotKey = { [weak self] combo in
            self?.controller.update { $0.quickAddHotKey = combo }
            self?.registerHotKeys()
            self?.refreshSettings()
        }
        settings.onAppearance = { [weak self] mode in self?.controller.update { $0.appearance = mode } }
        settings.onSounds = { [weak self] on in self?.controller.update { $0.soundsEnabled = on } }
        settings.onLaunchAtLogin = { [weak self] on in
            Self.setLaunchAtLogin(on)
            self?.refreshSettings()
        }
    }

    private var settingsSnapshot: SettingsSnapshot {
        let state = controller.state
        return SettingsSnapshot(openListHotKey: state.openListHotKey, quickAddHotKey: state.quickAddHotKey,
                                openListTaken: openListTaken, quickAddTaken: quickAddTaken,
                                appearance: state.appearance, soundsEnabled: state.soundsEnabled,
                                launchAtLogin: SMAppService.mainApp.status == .enabled)
    }

    @objc private func openSettings() {
        if controller.isOpen { controller.close() }
        settings.show(settingsSnapshot)
    }

    private func refreshSettings() { settings.render(settingsSnapshot) }

    #if DEBUG
    var debugWaitingVersion: String? { updater.waitingVersion }
    func debugCheckForUpdates() { updater.checkForUpdates() }

    /// The menu bar icon and the menu's titles, to check without a click.
    func debugStatusItem() -> (image: NSImage?, titles: [String]) {
        (statusItem?.button?.image, buildMenu().items.map(\.title))
    }

    /// Render Settings off-screen for a debug snapshot, without showing or activating anything.
    func debugSettingsView() -> NSView? {
        settings.render(settingsSnapshot)
        return settings.window?.contentView
    }
    #endif

    // MARK: - Launch at login

    /// On by default: the first run registers Listy as a login item. After that the system
    /// setting is the source of truth, so turning it off in System Settings sticks. Debug builds
    /// skip this, so a development build never becomes a login item.
    private func setUpLaunchAtLoginOnFirstRun() {
        guard !controller.state.didSetUpLaunchAtLogin else { return }
        #if !DEBUG
        Self.setLaunchAtLogin(true)
        #endif
        controller.update { $0.didSetUpLaunchAtLogin = true }
    }

    private static func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Listy: launch at login change failed: %@", error.localizedDescription)
        }
    }
}

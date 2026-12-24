import Cocoa
import Sparkle

// =============================================
// Updater
// =============================================
//
// Sparkle for an app with no Dock icon. A scheduled check that finds an update opens no window: it
// sets `waitingVersion`, and the menu bar item shows it. Sparkle's own window opens only when the
// user asks for it. The feed address and the public key are in Info.plist (from project.yml), and
// both are permanent.

final class Updater: NSObject, SPUStandardUserDriverDelegate, SPUUpdaterDelegate {

    /// The version a scheduled check found, until the user has looked at it.
    private(set) var waitingVersion: String? {
        didSet { if waitingVersion != oldValue { onChange?() } }
    }
    var onChange: (() -> Void)?

    private var controller: SPUStandardUpdaterController?

    /// Debug builds check only against a feed they are given (`-ListyDebugFeed <url>`), so a
    /// development build never offers to replace itself with a release.
    func start() {
        #if DEBUG
        guard debugFeed != nil else { return }
        #endif
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
        #if DEBUG
        controller?.updater.checkForUpdatesInBackground()
        #endif
    }

    /// Activates first: with no Dock icon, Sparkle's window can otherwise open behind other apps.
    func checkForUpdates() {
        guard let controller else { return }
        NSApp.activate(ignoringOtherApps: true)
        controller.checkForUpdates(nil)
    }

    #if DEBUG
    private var debugFeed: String? { UserDefaults.standard.string(forKey: "ListyDebugFeed") }
    func feedURLString(for updater: SPUUpdater) -> String? { debugFeed }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
        NSLog("Listy updates: %@", error.localizedDescription)
    }
    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        NSLog("Listy updates: aborted, %@", error.localizedDescription)
    }
    #endif

    // MARK: - SPUStandardUserDriverDelegate

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem,
                                                              andInImmediateFocus immediateFocus: Bool) -> Bool { false }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem,
                                                   state: SPUUserUpdateState) {
        if !handleShowingUpdate { waitingVersion = update.displayVersionString }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) { waitingVersion = nil }

    func standardUserDriverWillFinishUpdateSession() { waitingVersion = nil }
}

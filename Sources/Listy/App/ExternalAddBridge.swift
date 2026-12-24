import Cocoa

// =============================================
// ExternalAddBridge
// =============================================
//
// Captures a note from outside the panel, in Debug and in Release. It does not open the panel
// and it does not activate the app, so focus stays in the app the user was in.
//
// URL, while Listy is running (or to launch it in the background):
//   open -g "listy://add?text=buy%20milk"
//   open -g "listy://add?text=buy%20milk&list=Inbox"
//
// Encode spaces and other reserved characters as `%20`, not `+`. `list` is optional. Without it,
// the note goes to the active list. The name must match the tab, apart from spaces at the ends.
// An unknown name adds nothing.
//
// Distributed notification, only while Listy is running. The name is
// "com.avivhadar.Listy.add". userInfo carries `text` (String) and an optional `list` (String).

final class ExternalAddBridge {
    static let notificationName = Notification.Name("com.avivhadar.Listy.add")

    private let controller: ListController
    private var observer: NSObjectProtocol?

    init(controller: ListController) {
        self.controller = controller
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Self.notificationName, object: nil, queue: .main
        ) { [weak self] note in
            guard let request = ExternalAdd.parse(userInfo: note.userInfo) else {
                NSLog("Listy: ignored add notification")
                return
            }
            self?.controller.captureExternal(request)
        }
    }

    func handle(url: URL) {
        guard let request = ExternalAdd.parse(url: url) else {
            NSLog("Listy: ignored URL")
            return
        }
        controller.captureExternal(request)
    }

    deinit {
        if let observer { DistributedNotificationCenter.default().removeObserver(observer) }
    }
}

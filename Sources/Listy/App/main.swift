import Cocoa

// Plain AppKit entry point. Listy has no windows at launch, only a menu bar item.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()

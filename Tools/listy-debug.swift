// Posts commands to a running Debug build of Listy (see Sources/Listy/App/DebugHooks.swift).
// Build: swiftc -O Tools/listy-debug.swift -o build/listy-debug
// Use:   build/listy-debug toggle "type:buy milk" enter "snapshot:/tmp/listy.png"
import Foundation

let name = Notification.Name("com.avivhadar.Listy.debug")
for command in CommandLine.arguments.dropFirst() {
    if command.hasPrefix("sleep:"), let seconds = Double(command.dropFirst(6)) {
        Thread.sleep(forTimeInterval: seconds)
        continue
    }
    DistributedNotificationCenter.default().postNotificationName(name, object: command, userInfo: nil,
                                                                 deliverImmediately: true)
    Thread.sleep(forTimeInterval: 0.15)
}

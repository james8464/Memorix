import Foundation
import AppKit

@discardableResult
public func showAlert(_ message: String, title: String = "Notice") -> Bool {
    // Ensure runs on main thread
    if !Thread.isMainThread {
        DispatchQueue.main.async {
            _ = showAlert(message, title: title)
        }
        return false
    }
    let alert = NSAlert()
    alert.alertStyle = .informational
    alert.messageText = title
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    NSApp.activate(ignoringOtherApps: true)
    _ = alert.runModal()
    return true
}

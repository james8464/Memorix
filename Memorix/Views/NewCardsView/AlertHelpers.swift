import Foundation
import AppKit

// shows a simple informational alert on the main thread without blocking background callers
@discardableResult
public func showAlert(
    _ message: String,
    title: String = "Notice"
) -> Bool
{
    // ensure runs on main thread
    if !Thread.isMainThread
    {
        DispatchQueue.main.async
        {
            _ = showAlert(message, title: title)
        }
        return false
    }

    let _alert = NSAlert()
    _alert.alertStyle = .informational
    _alert.messageText = title
    _alert.informativeText = message
    _alert.addButton(withTitle: "OK")

    NSApp.activate(ignoringOtherApps: true)
    _ = _alert.runModal()
    return true
}

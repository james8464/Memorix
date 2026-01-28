import Foundation
import AppKit

@discardableResult
public func showAlert(
    _ message: String,
    title: String = "Notice"
) -> Bool
{
    // check if not on main thread
    if !Thread.isMainThread
    {
        // dispatch alert display to main thread
        DispatchQueue.main.async
        {
            _ = showAlert(message, title: title)
        }
        return false
    }

    // create a new alert instance
    let _alert: NSAlert = NSAlert()
    // set alert style to informational
    _alert.alertStyle = .informational
    // set alert title text
    _alert.messageText = title
    // set alert message text
    _alert.informativeText = message
    // add OK button to alert
    _alert.addButton(withTitle: "OK")

    // activate app to bring alert to front
    NSApp.activate(ignoringOtherApps: true)
    _ = _alert.runModal()
    return true
}

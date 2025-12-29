// humanised

import Foundation
import AppKit

@discardableResult
public func showAlert(
    _ message: String,
    title: String = "Notice"
) -> Bool
{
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

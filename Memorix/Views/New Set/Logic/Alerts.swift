import AppKit

extension NewSetViewModel
{
    // shows a basic alert
    func showBasicAlert(_ _message: String)
    {
        DispatchQueue.main.async
        {
            // builds a modal alert
            let _alert = NSAlert()
            _alert.messageText = _message
            _alert.runModal()
        }
    }
}

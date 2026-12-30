import AppKit

/// Tells the user something went wrong.
@MainActor
public protocol ErrorPresenting: AnyObject {
    func present(_ error: Error)
}

/// Says that something went wrong, in a modal alert with a fixed headline. The error
/// itself goes to the log: nothing of its own wording reaches the screen.
@MainActor
public final class AlertErrorPresenter: ErrorPresenting {
    private let title: String
    private let errorLog: ErrorLogging

    public init(title: String, errorLog: ErrorLogging) {
        self.title = title
        self.errorLog = errorLog
    }

    public func present(_ error: Error) {
        errorLog.log(error)
        _ = makeAlert().runModal()
    }

    func makeAlert() -> NSAlert {
        let alert = NSAlert()
        alert.messageText = title
        return alert
    }
}

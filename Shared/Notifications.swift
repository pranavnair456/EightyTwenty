import Foundation

extension Notification.Name {
    /// Posted when the user enters the app via the widget tap. Receivers should dismiss any modal sheets and
    /// route the user to the completion screen.
    static let openEightyTwentyCompletion = Notification.Name("openEightyTwentyCompletion")
}

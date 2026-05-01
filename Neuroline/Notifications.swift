import Foundation

extension Notification.Name {
    static let thoughtsDidChange = Notification.Name("thoughtsDidChange")
    static let thoughtMemoryProcessingFinished = Notification.Name("thoughtMemoryProcessingFinished")
}

enum ThoughtMemoryProcessingNotificationKey {
    static let thoughtId = "thoughtId"
    static let success = "success"
}

enum ThoughtListReloadNotificationKey {
    /// When true, timeline/stream refresh should avoid full-screen loading state.
    static let lightweight = "lightweight"
}

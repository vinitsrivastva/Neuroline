import Foundation

/// Tracks free-tier reflection *refresh* actions per ISO week (not initial load).
enum ReflectionWeeklyRefreshLimiter {
    private static let calendar: Calendar = {
        var c = Calendar(identifier: .iso8601)
        c.firstWeekday = 2
        return c
    }()
    private static let usedKeyPrefix = "neuroline.reflectionRefresh.used."

    private static func weekToken(for date: Date = Date()) -> String {
        let y = calendar.component(.yearForWeekOfYear, from: date)
        let w = calendar.component(.weekOfYear, from: date)
        return "\(y)-W\(w)"
    }

    private static func usedKey() -> String { usedKeyPrefix + weekToken() }

    private static func storedUsed() -> Int {
        UserDefaults.standard.integer(forKey: usedKey())
    }

    private static func saveUsed(_ n: Int) {
        UserDefaults.standard.set(n, forKey: usedKey())
    }

    /// Allowed refresh attempts remaining this week (`limit` refreshes/week).
    static func remaining(limit: Int) -> Int {
        guard limit > 0 else { return 0 }
        return max(0, limit - storedUsed())
    }

    static func recordSuccessfulRefresh(limit: Int) {
        guard limit > 0 else { return }
        let u = storedUsed()
        guard u < limit else { return }
        saveUsed(u + 1)
    }
}

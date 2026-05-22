import Foundation

/// Tracks free-tier reflection *refresh* actions per calendar day (resets at local midnight).
enum ReflectionDailyRefreshLimiter {
    static let freeDailyLimit = 2
    private static let dayKey = "neuroline.reflectionRefresh.day"
    private static let countKey = "neuroline.reflectionRefresh.count"

    private static func todayString(for date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Calendar.current.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private static func normalizedUsesToday() -> Int {
        let today = todayString()
        guard UserDefaults.standard.string(forKey: dayKey) == today else { return 0 }
        return max(0, UserDefaults.standard.integer(forKey: countKey))
    }

    static func usesToday() -> Int {
        normalizedUsesToday()
    }

    static func remaining(isPro: Bool) -> Int? {
        guard !isPro else { return nil }
        return max(0, freeDailyLimit - usesToday())
    }

    static func canRefresh(isPro: Bool) -> Bool {
        isPro || usesToday() < freeDailyLimit
    }

    static func recordSuccessfulRefresh(isPro: Bool) {
        guard !isPro else { return }
        let today = todayString()
        if UserDefaults.standard.string(forKey: dayKey) == today {
            let used = normalizedUsesToday()
            guard used < freeDailyLimit else { return }
            UserDefaults.standard.set(used + 1, forKey: countKey)
        } else {
            UserDefaults.standard.set(today, forKey: dayKey)
            UserDefaults.standard.set(1, forKey: countKey)
        }
    }
}

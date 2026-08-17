import Foundation
import WidgetKit

final class WidgetThoughtService {
    private let defaults: UserDefaults?

    init(suiteName: String = WidgetSharedStorage.suiteName) {
        self.defaults = UserDefaults(suiteName: suiteName)
    }

    func savePinnedThoughts(_ thoughts: [WidgetThought]) {
        guard let defaults else { return }
        defaults.removeObject(forKey: WidgetSharedStorage.persistentReminderKey)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        if let data = try? encoder.encode(thoughts) {
            defaults.set(data, forKey: WidgetSharedStorage.pinnedThoughtsKey)
        }
        reloadTimelines()
    }

    func removeAll() {
        defaults?.removeObject(forKey: WidgetSharedStorage.persistentReminderKey)
        defaults?.removeObject(forKey: WidgetSharedStorage.pinnedThoughtsKey)
        reloadTimelines()
    }

    func reloadTimelines() {
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSharedStorage.widgetKind)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

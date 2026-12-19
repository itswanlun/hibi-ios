import Foundation

struct WidgetSnapshot: Codable, Equatable {
    static let kind = "Hibi.Today"
    private static let suite = "group.app.hibi"
    private static let key = "todayWidget"

    let dayKey: String
    let stamp: DailyStatus?
    let theme: String
    let appearance: String

    static func load() -> Self? {
        guard let data = UserDefaults(suiteName: suite)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    @discardableResult
    func publish() -> Bool {
        guard self != Self.load(), let data = try? JSONEncoder().encode(self),
              let defaults = UserDefaults(suiteName: Self.suite) else { return false }
        defaults.set(data, forKey: Self.key)
        return true
    }
}

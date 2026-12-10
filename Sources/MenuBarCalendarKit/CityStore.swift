import CalendarCore
import Foundation

/// Remembers the world clock's cities between launches.
public protocol CityStore: AnyObject {
    /// The saved cities, or nil if none were ever saved (an empty list is a real answer).
    func load() -> [City]?
    func save(_ cities: [City])
}

/// Keeps the cities as JSON in the user's defaults.
public final class DefaultsCityStore: CityStore {
    static let key = "WorldClockCities"

    private let settings: DataSettingsStore

    public init(settings: DataSettingsStore) {
        self.settings = settings
    }

    public func load() -> [City]? {
        settings.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([City].self, from: $0) }
    }

    public func save(_ cities: [City]) {
        // Encoding plain strings into JSON cannot fail.
        settings.set(try! JSONEncoder().encode(cities), forKey: Self.key)
    }
}

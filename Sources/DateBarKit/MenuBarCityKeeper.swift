import CalendarCore
import Foundation

/// Remembers which city the menu bar shows between launches.
public protocol MenuBarCityStore: AnyObject {
    /// nil is the current location, which the menu bar leaves to the system clock.
    func load() -> City?
    func save(_ city: City?)
}

/// Keeps the menu bar's city as JSON in the user's defaults.
public final class DefaultsMenuBarCityStore: MenuBarCityStore {
    static let key = "MenuBarCity"

    private let settings: DataSettingsStore

    public init(settings: DataSettingsStore) {
        self.settings = settings
    }

    public func load() -> City? {
        settings.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(City.self, from: $0) }
    }

    public func save(_ city: City?) {
        // Encoding two plain strings into JSON cannot fail.
        settings.set(city.map { try! JSONEncoder().encode($0) }, forKey: Self.key)
    }
}

/// The city whose time the menu bar shows, shared by the world clock that picks it and the menu
/// bar that shows it.
@MainActor
public protocol MenuBarCityChoosing: AnyObject {
    /// nil for the current location.
    var city: City? { get }
    /// Calls observer after every choice.
    func addObserver(_ observer: @escaping @MainActor () -> Void)
    func choose(_ city: City?)
}

/// Holds the menu bar's city and saves every change.
@MainActor
public final class MenuBarCityKeeper: MenuBarCityChoosing {
    public private(set) var city: City?
    private var observers: [@MainActor () -> Void] = []

    private let store: MenuBarCityStore

    public init(store: MenuBarCityStore) {
        self.store = store
        city = store.load()
    }

    public func addObserver(_ observer: @escaping @MainActor () -> Void) {
        observers.append(observer)
    }

    public func choose(_ city: City?) {
        self.city = city
        store.save(city)
        observers.forEach { $0() }
    }
}

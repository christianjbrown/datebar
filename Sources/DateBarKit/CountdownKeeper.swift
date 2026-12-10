import CalendarCore
import Foundation

/// Remembers the countdown's day between launches.
public protocol CountdownStore: AnyObject {
    func load() -> Day?
    /// nil forgets it.
    func save(_ day: Day?)
}

/// Keeps the countdown's day as JSON in the user's defaults.
public final class DefaultsCountdownStore: CountdownStore {
    static let key = "CountdownDay"

    private let settings: DataSettingsStore

    public init(settings: DataSettingsStore) {
        self.settings = settings
    }

    public func load() -> Day? {
        settings.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Day.self, from: $0) }
    }

    public func save(_ day: Day?) {
        // Encoding three whole numbers into JSON cannot fail.
        settings.set(day.map { try! JSONEncoder().encode($0) }, forKey: Self.key)
    }
}

/// The one countdown, shared by the calendar that starts and stops it and the menu bar that
/// shows it.
@MainActor
public protocol Countdowning: AnyObject {
    var countdown: Countdown? { get }
    /// Calls observer after every start or stop.
    func addObserver(_ observer: @escaping @MainActor () -> Void)
    func start(to day: Day)
    func stop()
}

/// Holds the countdown and saves every change.
@MainActor
public final class CountdownKeeper: Countdowning {
    public private(set) var countdown: Countdown?
    private var observers: [@MainActor () -> Void] = []

    private let store: CountdownStore

    public init(store: CountdownStore) {
        self.store = store
        countdown = store.load().map(Countdown.init(target:))
    }

    public func addObserver(_ observer: @escaping @MainActor () -> Void) {
        observers.append(observer)
    }

    public func start(to day: Day) {
        countdown = Countdown(target: day)
        store.save(day)
        observers.forEach { $0() }
    }

    public func stop() {
        countdown = nil
        store.save(nil)
        observers.forEach { $0() }
    }
}

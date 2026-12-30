import AppKit
import CalendarCore
import ServiceManagement
@testable import DateBarKit

struct FakeError: Error {}

final class FakeClock: Clock {
    var current: Date
    init(_ date: Date) { current = date }
    func now() -> Date { current }
}

@MainActor
final class FakeLoginItem: LoginItemService {
    var status: SMAppService.Status = .notRegistered
    var error: Error?
    private(set) var registerCount = 0
    private(set) var unregisterCount = 0

    func register() throws {
        registerCount += 1
        if let error { throw error }
        status = .enabled
    }

    func unregister() throws {
        unregisterCount += 1
        if let error { throw error }
        status = .notRegistered
    }
}

final class FakeSettings: SettingsStore {
    var values: [String: Bool] = [:]
    func bool(forKey key: String) -> Bool { values[key] ?? false }
    func set(_ value: Bool, forKey key: String) { values[key] = value }
}

@MainActor
final class FakePresenter: CalendarPresenting {
    var isShown = false
    private(set) var shownFrom: NSView?
    private(set) var closeCount = 0
    func show(from view: NSView) { shownFrom = view; isShown = true }
    func close() { closeCount += 1; isShown = false }
}

@MainActor
final class FakeToday: TodayRefreshing {
    private(set) var refreshCount = 0
    func refreshToday() { refreshCount += 1 }
}

@MainActor
final class FakeDayChanges: DayChangeSource {
    private(set) var onChange: (@MainActor () -> Void)?
    func start(onChange: @escaping @MainActor () -> Void) { self.onChange = onChange }
}

@MainActor
final class FakeMenuPresenter: MenuPresenting {
    private(set) var menu: NSMenu?
    private(set) var item: NSStatusItem?
    func present(_ menu: NSMenu, on item: NSStatusItem) { self.menu = menu; self.item = item }
}

@MainActor
final class FakeErrorPresenter: ErrorPresenting {
    private(set) var errors: [Error] = []
    func present(_ error: Error) { errors.append(error) }
}

final class FakeErrorLog: ErrorLogging {
    private(set) var errors: [Error] = []
    func log(_ error: Error) { errors.append(error) }
}

@MainActor
final class FakeQuestion: LaunchAtLoginAsking {
    var answer = true
    private(set) var askCount = 0
    func askToLaunchAtLogin() -> Bool { askCount += 1; return answer }
}

@MainActor
final class FakeEvents: EventSource {
    var currentEvent: NSEvent?
}

@MainActor
final class FakeActivator: AppActivating {
    private(set) var activations: [Bool] = []
    func activate(ignoringOtherApps flag: Bool) { activations.append(flag) }
}

@MainActor
final class FakeApplication: ApplicationRunning {
    var delegate: NSApplicationDelegate?
    private(set) var policy: NSApplication.ActivationPolicy?
    private(set) var didRun = false
    func setActivationPolicy(_ activationPolicy: NSApplication.ActivationPolicy) -> Bool {
        policy = activationPolicy
        return true
    }
    func run() { didRun = true }
}

@MainActor
final class FakeDismisser: CalendarDismissing {
    private(set) var closeCount = 0
    func close() { closeCount += 1 }
}

@MainActor
final class FakeGridDelegate: CalendarGridViewDelegate {
    var handles = true
    private(set) var commands: [CalendarCommand] = []
    private(set) var keys: [Key] = []
    private(set) var scrolled: [Int] = []
    func gridView(_ gridView: CalendarGridView, didRequest command: CalendarCommand) { commands.append(command) }
    func gridView(_ gridView: CalendarGridView, handle key: Key) -> Bool { keys.append(key); return handles }
    func gridView(_ gridView: CalendarGridView, didScroll steps: Int) { scrolled.append(steps) }
    private(set) var menuDays: [Day] = []
    func gridView(_ gridView: CalendarGridView, menuFor day: Day) -> NSMenu? { menuDays.append(day); return NSMenu() }
}

final class FakeCountdownStore: CountdownStore {
    var saved: Day?
    private(set) var saveCount = 0
    init(_ saved: Day? = nil) { self.saved = saved }
    func load() -> Day? { saved }
    func save(_ day: Day?) { saved = day; saveCount += 1 }
}

/// Catches keys that the grid passes up the responder chain.
final class KeyCatcher: NSResponder {
    private(set) var caught = 0
    override func keyDown(with event: NSEvent) { caught += 1 }
}


@MainActor
final class FakeMainMenu: MainMenuHolding {
    var mainMenu: NSMenu?
}

final class FakeMenuBarCityStore: MenuBarCityStore {
    var saved: City?
    private(set) var saveCount = 0
    init(_ saved: City? = nil) { self.saved = saved }
    func load() -> City? { saved }
    func save(_ city: City?) { saved = city; saveCount += 1 }
}

final class FakeCityStore: CityStore {
    var saved: [City]?
    private(set) var saveCount = 0
    init(_ saved: [City]? = nil) { self.saved = saved }
    func load() -> [City]? { saved }
    func save(_ cities: [City]) { saved = cities; saveCount += 1 }
}

final class FakeDataSettings: DataSettingsStore {
    var values: [String: Any] = [:]
    func data(forKey key: String) -> Data? { values[key] as? Data }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
}

@MainActor
final class FakePasteboard: TextPasteboard {
    private(set) var string: String?
    private(set) var clears = 0
    func clearContents() -> Int {
        clears += 1
        string = nil
        return clears
    }
    func setString(_ string: String, forType dataType: NSPasteboard.PasteboardType) -> Bool {
        self.string = dataType == .string ? string : nil
        return true
    }
}

@MainActor
final class FakeTicker: Ticking {
    private(set) var tick: (@MainActor () -> Void)?
    func start(_ tick: @escaping @MainActor () -> Void) { self.tick = tick }
}

/// The first-launch cities less one, leaving room on the clock to add one more.
let citiesWithRoom = Array(City.defaults.dropLast())

/// Holidays by region, none unless given.
final class FakeHolidays: HolidayLookup {
    var byRegion: [HolidayRegion: [Day: String]]

    init(_ byRegion: [HolidayRegion: [Day: String]] = [:]) {
        self.byRegion = byRegion
    }

    func holidays(in region: HolidayRegion) -> [Day: String] {
        byRegion[region] ?? [:]
    }
}

/// A world clock with fakes around it, at the given moment.
@MainActor
func makeWorldClock(_ now: Date = date(2026, 11, 18), store: FakeCityStore = FakeCityStore(),
                    strings: AppStrings = .english, calendar: Calendar = gregorian(),
                    pasteboard: FakePasteboard? = nil, holidays: FakeHolidays = FakeHolidays(),
                    menuBarCity: MenuBarCityChoosing? = nil)
    -> (WorldClockViewController, FakeClock, FakeTicker) {
    let clock = FakeClock(now)
    let ticker = FakeTicker()
    let controller = WorldClockViewController(dependencies: .init(
        clock: clock, calendar: calendar, strings: strings,
        catalogue: .standard(knownIdentifiers: TimeZone.knownTimeZoneIdentifiers,
                                     countryLocale: calendar.locale!), store: store, ticker: ticker,
        pasteboard: pasteboard ?? FakePasteboard(), holidays: holidays,
        menuBarCity: menuBarCity ?? MenuBarCityKeeper(store: FakeMenuBarCityStore())))
    return (controller, clock, ticker)
}

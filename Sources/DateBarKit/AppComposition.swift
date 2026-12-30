import AppKit
import CalendarCore
import ServiceManagement

/// The composition root: the one place that picks the real system services.
@MainActor
public enum AppComposition {
    public static func makeController() -> AppController {
        let strings = AppStrings.preferred(Locale.preferredLanguages)
        let holidays = HolidayBook(language: AppStrings.preferredLanguage(Locale.preferredLanguages))
        let loginItem = SMAppService.mainApp
        let errorPresenter = AlertErrorPresenter(title: strings.launchAtLoginFailed,
                                                 errorLog: SystemErrorLog())
        let clock = SystemClock()
        let calendar = Calendar.autoupdatingCurrent
        let countdown = CountdownKeeper(store: DefaultsCountdownStore(settings: UserDefaults.standard))
        let menuBarCity = MenuBarCityKeeper(store: DefaultsMenuBarCityStore(settings: UserDefaults.standard))
        let content = PopoverContentViewController(
            worldClock: WorldClockViewController(dependencies: .init(
                clock: clock, calendar: calendar, strings: strings,
                catalogue: .standard(knownIdentifiers: TimeZone.knownTimeZoneIdentifiers,
                                     countryLocale: .autoupdatingCurrent),
                store: DefaultsCityStore(settings: UserDefaults.standard),
                ticker: MinuteTicker(clock: clock), pasteboard: NSPasteboard.general,
                holidays: holidays, menuBarCity: menuBarCity)),
            calendar: CalendarViewController(clock: clock, calendar: calendar, strings: strings, countdown: countdown,
                                             holidays: holidays, menuBarCity: menuBarCity))
        return AppController(dependencies: .init(
            strings: strings,
            statusBar: NSStatusBar.system,
            presenter: CalendarPopover(content: content),
            today: content,
            dayChanges: DayChangeObserver(center: .default, workspaceCenter: NSWorkspace.shared.notificationCenter),
            loginItem: loginItem,
            launchAtLoginPrompt: LaunchAtLoginPrompt(
                loginItem: loginItem, settings: UserDefaults.standard,
                question: AlertLaunchAtLoginQuestion(strings: strings, activator: NSApplication.shared),
                errorPresenter: errorPresenter),
            menuPresenter: StatusItemMenuPresenter(),
            errorPresenter: errorPresenter,
            events: NSApplication.shared,
            activator: NSApplication.shared,
            clock: clock, calendar: calendar, countdown: countdown, menuBarCity: menuBarCity,
            menuBarClock: MenuBarClock(
                worldClock: WorldClock(calendar: calendar, currentLocationName: strings.currentLocation,
                                       holidays: holidays),
                zoneCode: ZoneCode()),
            ticker: MinuteTicker(clock: clock),
            mainMenu: NSApplication.shared
        ))
    }
}

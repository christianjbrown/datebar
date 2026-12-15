import AppKit
import CalendarCore

/// Owns the status item and decides what a click on it does.
@MainActor
public final class AppController: NSObject {
    public struct Dependencies {
        let strings: AppStrings
        let statusBar: StatusBarProviding
        let presenter: CalendarPresenting
        let today: TodayRefreshing
        let dayChanges: DayChangeSource
        let loginItem: LoginItemService
        let launchAtLoginPrompt: LaunchAtLoginPrompt
        let menuPresenter: MenuPresenting
        let errorPresenter: ErrorPresenting
        let events: EventSource
        let activator: AppActivating
        let clock: Clock
        let calendar: Calendar
        let countdown: Countdowning
        let menuBarCity: MenuBarCityChoosing
        let menuBarClock: MenuBarClock
        /// Keeps the chosen city's time beside the icon current.
        let ticker: Ticking
        /// Takes the hidden Edit menu that makes the editing keys work.
        let mainMenu: MainMenuHolding

        public init(strings: AppStrings, statusBar: StatusBarProviding, presenter: CalendarPresenting, today: TodayRefreshing,
                    dayChanges: DayChangeSource, loginItem: LoginItemService,
                    launchAtLoginPrompt: LaunchAtLoginPrompt, menuPresenter: MenuPresenting,
                    errorPresenter: ErrorPresenting, events: EventSource, activator: AppActivating,
                    clock: Clock, calendar: Calendar, countdown: Countdowning, menuBarCity: MenuBarCityChoosing,
                    menuBarClock: MenuBarClock, ticker: Ticking, mainMenu: MainMenuHolding) {
            self.strings = strings
            self.statusBar = statusBar
            self.presenter = presenter
            self.today = today
            self.dayChanges = dayChanges
            self.loginItem = loginItem
            self.launchAtLoginPrompt = launchAtLoginPrompt
            self.menuPresenter = menuPresenter
            self.errorPresenter = errorPresenter
            self.events = events
            self.activator = activator
            self.clock = clock
            self.calendar = calendar
            self.countdown = countdown
            self.menuBarCity = menuBarCity
            self.menuBarClock = menuBarClock
            self.ticker = ticker
            self.mainMenu = mainMenu
        }
    }

    static let autosaveName = "DateBarStatusItem"

    private let dependencies: Dependencies
    private(set) var statusItem: NSStatusItem?

    public init(dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    public func start() {
        dependencies.mainMenu.mainMenu = EditMenuFactory.make()
        let item = dependencies.statusBar.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = Self.autosaveName
        let button = item.button!
        button.image = StatusIconRenderer.makeImage(description: dependencies.strings.calendar)
        button.toolTip = dependencies.strings.calendar
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
        dependencies.countdown.addObserver { [weak self] in self?.showTitle() }
        dependencies.menuBarCity.addObserver { [weak self] in self?.showTitle() }
        dependencies.ticker.start { [weak self] in self?.showTitle() }
        showTitle()
        dependencies.dayChanges.start { [weak self] in
            self?.dependencies.today.refreshToday()
            self?.showTitle()
        }
        dependencies.launchAtLoginPrompt.apply()
    }

    @objc func statusItemClicked(_ sender: NSStatusBarButton) {
        let presenter = dependencies.presenter
        if ClickClassifier.isSecondary(dependencies.events.currentEvent) {
            showMenu()
        } else if presenter.isShown {
            presenter.close()
        } else {
            dependencies.activator.activate(ignoringOtherApps: true)
            presenter.show(from: sender)
        }
    }

    @objc func toggleLaunchAtLogin() {
        let loginItem = dependencies.loginItem
        do {
            if loginItem.status == .enabled {
                try loginItem.unregister()
            } else {
                try loginItem.register()
            }
        } catch {
            dependencies.errorPresenter.present(error)
        }
    }

    /// The nights left beside the icon, or else the chosen city's time, or just the icon. A
    /// countdown whose day has passed stops, and the city comes back.
    func showTitle() {
        let button = statusItem!.button!
        let now = dependencies.clock.now()
        let label = dependencies.countdown.countdown.flatMap {
            CountdownLabel(countdown: $0, today: Day(now, calendar: dependencies.calendar), strings: dependencies.strings,
                           calendar: dependencies.calendar)
        }
        if label == nil && dependencies.countdown.countdown != nil {
            // Stopping calls back here, with the countdown gone.
            dependencies.countdown.stop()
            return
        }
        let cityTime = dependencies.menuBarCity.city.flatMap { dependencies.menuBarClock.text(for: $0, at: now) }
        let title = MenuBarTitle(countdown: label, cityTime: cityTime, toolTip: dependencies.strings.calendar)
        button.title = title.title
        button.imagePosition = title.hasTitle ? .imageLeading : .imageOnly
        button.toolTip = title.toolTip
    }

    private func showMenu() {
        dependencies.presenter.close()
        let menu = StatusMenuFactory.make(strings: dependencies.strings,
                                          launchAtLoginEnabled: dependencies.loginItem.status == .enabled,
                                          target: self, toggleLaunchAtLogin: #selector(toggleLaunchAtLogin))
        dependencies.menuPresenter.present(menu, on: statusItem!)
    }
}

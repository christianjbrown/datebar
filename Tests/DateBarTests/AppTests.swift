import AppKit
import CalendarCore
@testable import DateBarKit

@MainActor
func appTests() {
    let t = TestRun.shared
    let calendar = gregorian()

    // MARK: CalendarViewController

    func makeController(_ now: Date = date(2026, 11, 18), strings: AppStrings = .english,
                        countdown: Countdowning? = nil, holidays: FakeHolidays = FakeHolidays(),
                        menuBarCity: MenuBarCityChoosing? = nil)
        -> (CalendarViewController, FakeClock) {
        let clock = FakeClock(now)
        let keeper = countdown ?? CountdownKeeper(store: FakeCountdownStore())
        return (CalendarViewController(clock: clock, calendar: calendar, strings: strings, countdown: keeper,
                                       holidays: holidays,
                                       menuBarCity: menuBarCity ?? MenuBarCityKeeper(store: FakeMenuBarCityStore())), clock)
    }
    func titles(_ controller: CalendarViewController) -> [String] {
        controller.titleButtons.filter { !$0.isHidden }.map(\.title)
    }

    t.run("CalendarViewController", "shows Today only away from today's month, and goes back with it") {
        let (controller, _) = makeController()
        _ = controller.view
        try expect(controller.todayButton.isHidden)
        try expectEqual(controller.todayButton.title, "Today")
        controller.showNext()
        try expect(!controller.todayButton.isHidden)
        controller.todayButton.performClick(nil)
        try expect(controller.todayButton.isHidden)
        try expectEqual(controller.state.month, Month(year: 2026, month: 11))
        controller.titleClicked(controller.titleButtons[0])
        try expect(!controller.todayButton.isHidden, "the month picker is not today's month")
    }
    t.run("CalendarViewController", "marks the holidays where the user is") {
        let christmas = Day(year: 2026, month: 12, day: 25)
        let holidays = FakeHolidays([HolidayRegion(code: "GB-ENG"): [christmas: "Christmas Day"]])
        let (controller, _) = makeController(holidays: holidays)
        _ = controller.view
        try expectEqual(controller.grid.holidays, [christmas: "Christmas Day"])
        var utc = calendar
        utc.timeZone = TimeZone(identifier: "UTC")!
        let elsewhere = CalendarViewController(clock: FakeClock(date(2026, 11, 18)), calendar: utc, strings: .english,
                                               countdown: CountdownKeeper(store: FakeCountdownStore()), holidays: holidays,
                                               menuBarCity: MenuBarCityKeeper(store: FakeMenuBarCityStore()))
        _ = elsewhere.view
        try expectEqual(elsewhere.grid.holidays, [:], "no country, no holidays")
    }
    t.run("CalendarViewController", "is never built from a nib") {
        try expect(CalendarViewController(coder: NSCoder()) == nil)
    }
    t.run("CalendarViewController", "opens on today's month with localised tooltips") {
        let (controller, _) = makeController(strings: .german)
        _ = controller.view
        try expectEqual(titles(controller), ["November", "2026"])
        try expectEqual(controller.previousButton.toolTip, "Zurück")
        try expectEqual(controller.nextButton.toolTip, "Weiter")
        try expect(controller.grid.delegate === controller)
        guard case .days(let grid, let today, _, _)? = controller.grid.page else { throw TestFailure(description: "not days") }
        try expectEqual(grid.month, Month(year: 2026, month: 11))
        try expectEqual(today, Day(year: 2026, month: 11, day: 18))
    }
    t.run("CalendarViewController", "zooms out from the title and back down from the grid") {
        let (controller, _) = makeController()
        _ = controller.view
        controller.titleButtons[0].performClick(nil)
        try expectEqual(controller.state.mode, .months)
        try expectEqual(titles(controller), ["2026"])
        controller.titleButtons[0].performClick(nil)
        try expectEqual(controller.state.mode, .years)
        try expectEqual(titles(controller), ["2021 - 2032"])
        controller.titleButtons[0].performClick(nil)
        try expectEqual(controller.state.mode, .years, "the range is not a link")
        controller.gridView(controller.grid, didRequest: .pickYear(2028))
        controller.gridView(controller.grid, didRequest: .pickMonth(Month(year: 2028, month: 5)))
        try expectEqual(titles(controller), ["May", "2028"])
        controller.titleButtons[1].performClick(nil)
        try expectEqual(controller.state.mode, .years)
    }
    t.run("CalendarViewController", "pages with the arrow buttons") {
        let (controller, _) = makeController()
        _ = controller.view
        controller.nextButton.performClick(nil)
        try expectEqual(controller.state.month, Month(year: 2026, month: 12))
        controller.previousButton.performClick(nil)
        controller.previousButton.performClick(nil)
        try expectEqual(controller.state.month, Month(year: 2026, month: 10))
        controller.titleButtons[1].performClick(nil)
        controller.nextButton.performClick(nil)
        try expectEqual(controller.state.years, 2027..<2039)
    }
    t.run("CalendarViewController", "handles keys, scrolling and dismissal") {
        let (controller, _) = makeController()
        let dismisser = FakeDismisser()
        controller.dismisser = dismisser
        _ = controller.view
        try expect(controller.gridView(controller.grid, handle: .right))
        try expectEqual(controller.state.selected, Day(year: 2026, month: 11, day: 19))
        try expect(controller.gridView(controller.grid, handle: .other("\u{1b}")))
        try expectEqual(dismisser.closeCount, 1)
        try expect(!controller.gridView(controller.grid, handle: .other("x")))
        controller.gridView(controller.grid, didScroll: 2)
        try expectEqual(controller.state.month, Month(year: 2027, month: 1))
    }
    t.run("CalendarViewController", "always reopens on this month with today selected") {
        let (controller, clock) = makeController()
        _ = controller.view
        controller.titleButtons[1].performClick(nil)
        controller.nextButton.performClick(nil)
        clock.current = date(2026, 12, 2)
        controller.showToday()
        try expectEqual(controller.state, CalendarState(today: Day(year: 2026, month: 12, day: 2)))
        try expectEqual(titles(controller), ["December", "2026"])
    }
    t.run("CalendarViewController", "follows the date when it changes") {
        let (controller, clock) = makeController(date(2026, 11, 30))
        _ = controller.view
        clock.current = date(2026, 12, 1)
        controller.refreshToday()
        try expectEqual(controller.state.today, Day(year: 2026, month: 12, day: 1))
        try expectEqual(titles(controller), ["December", "2026"])
    }
    t.run("CalendarViewController", "puts keyboard focus on the grid") {
        let (controller, _) = makeController()
        let window = hostWindow(for: controller.view, size: NSSize(width: 230, height: 220))
        controller.focusGrid()
        try expect(window.firstResponder === controller.grid)
    }

    t.run("CalendarViewController", "counts work days without the holidays of the menu bar's city") {
        let christmas = Day(year: 2026, month: 12, day: 25)
        let monday = Day(year: 2026, month: 12, day: 28)
        let holidays = FakeHolidays([HolidayRegion(code: "GB-ENG"): [christmas: "Christmas Day", monday: "Boxing Day"],
                                     HolidayRegion(code: "AU-NSW"): [christmas: "Christmas Day"]])
        let keeper = MenuBarCityKeeper(store: FakeMenuBarCityStore())
        let (controller, _) = makeController(holidays: holidays, menuBarCity: keeper)
        _ = controller.view
        controller.gridView(controller.grid, didRequest: .select(Day(year: 2026, month: 12, day: 21)))
        controller.gridView(controller.grid, didRequest: .select(Day(year: 2026, month: 12, day: 31)))
        try expectEqual(controller.summaryLabel.stringValue, counts("11 days · 10 nights · 9 weekdays · 7 work days"),
                        "where the Mac is, with the current location picked")
        keeper.choose(City.defaults[0])
        try expectEqual(controller.summaryLabel.stringValue, counts("11 days · 10 nights · 9 weekdays · 8 work days"))
        keeper.choose(City(name: "Nowhere", timeZoneIdentifier: "Nowhere/Gone"))
        try expectEqual(controller.summaryLabel.stringValue, counts("11 days · 10 nights · 9 weekdays"),
                        "work days only when they differ")
    }
    t.run("CalendarViewController", "wraps a long count between counts, never cutting it short, in every language") {
        let lineHeight = NSLayoutManager().defaultLineHeight(for: Palette.summaryCountFont)
        func lines(_ text: String) -> Int {
            let height = (text as NSString).boundingRect(
                with: NSSize(width: GridGeometry.standard.size.width, height: .greatestFiniteMagnitude),
                options: .usesLineFragmentOrigin, attributes: [.font: Palette.summaryCountFont]).height
            return Int((height / lineHeight).rounded())
        }
        var tooTall: [String] = []
        for (language, strings) in AppStrings.byLanguage {
            let locale = Locale(identifier: language)
            let year = strings.summary(DayCount(days: 366, weekdays: 262, workDays: 252), locale: locale)
            let longest = strings.summary(DayCount(days: 9999, weekdays: 7142, workDays: 6888), locale: locale)
            tooTall += [year, longest].filter { lines($0) > CalendarViewController.summaryLines }
        }
        try expectEqual(tooTall, [])
        let (controller, _) = makeController()
        var changes = 0
        controller.onContentChange = { changes += 1 }
        _ = controller.view
        controller.gridView(controller.grid, didRequest: .select(Day(year: 2026, month: 11, day: 18)))
        try expectEqual(changes, 2, "the popover is told the count may take another line, from the first")
        controller.gridView(controller.grid, didRequest: .step(1))
        try expectEqual(changes, 2, "not when it stays the same")
    }
    t.run("CalendarViewController", "counts the days between two clicked dates under the grid") {
        let (controller, _) = makeController()
        _ = controller.view
        try expectEqual(controller.summaryLabel.stringValue, "Click two dates to count days")
        try expectEqual(controller.summaryLabel.textColor, Palette.summaryHint)
        controller.gridView(controller.grid, didRequest: .select(Day(year: 2026, month: 11, day: 18)))
        try expectEqual(controller.summaryLabel.stringValue, "Now click the end date")
        controller.gridView(controller.grid, didRequest: .select(Day(year: 2026, month: 12, day: 4)))
        try expectEqual(controller.summaryLabel.stringValue, counts("17 days · 16 nights · 13 weekdays"))
        try expectEqual(controller.summaryLabel.textColor, Palette.summary)
        try expectEqual(controller.summaryLabel.font, Palette.summaryCountFont)
        guard case .days(_, _, _, let range)? = controller.grid.page else { throw TestFailure(description: "not days") }
        try expectEqual(range, DayRange(Day(year: 2026, month: 11, day: 18), Day(year: 2026, month: 12, day: 4)))
        _ = controller.gridView(controller.grid, handle: .left)
        try expectEqual(controller.summaryLabel.stringValue, "Click two dates to count days", "arrow keys let go")
    }

    // MARK: CalendarPopover

    t.run("CalendarPopover", "shows today's month under a view and closes") {
        let (controller, clock) = makeController()
        let (worldClock, _, _) = makeWorldClock()
        let content = PopoverContentViewController(worldClock: worldClock, calendar: controller)
        let popover = CalendarPopover(content: content)
        try expect(content.dismisser === popover)
        try expect(controller.dismisser === popover, "the calendar closes the popover on Escape")
        try expectEqual(popover.popover.behavior, .transient)
        try expect(!popover.popover.animates)

        let anchor = NSView(frame: NSRect(x: 0, y: 0, width: 40, height: 20))
        let window = hostWindow(for: anchor, size: anchor.frame.size)
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        controller.titleButtons.first?.performClick(nil)
        clock.current = date(2027, 1, 5)
        worldClock.cogClicked()
        popover.show(from: anchor)
        try expect(popover.isShown)
        try expectEqual(controller.state, CalendarState(today: Day(year: 2027, month: 1, day: 5)))
        try expect(!worldClock.state.isEditing, "editing is put away each time it opens")
        try expect(content.view.window?.firstResponder === controller.grid)
        popover.close()
        spinRunLoop()
        try expect(!popover.isShown)
    }

    t.run("CalendarPopover", "grows to fit the add field and suggestions, and shrinks back") {
        let (controller, _) = makeController()
        let (worldClock, _, _) = makeWorldClock(store: FakeCityStore(citiesWithRoom))
        let popover = CalendarPopover(content: PopoverContentViewController(worldClock: worldClock, calendar: controller))
        let anchor = NSView(frame: NSRect(x: 0, y: 0, width: 40, height: 20))
        let window = hostWindow(for: anchor, size: anchor.frame.size)
        window.orderFrontRegardless()
        defer { window.orderOut(nil); popover.close() }
        popover.show(from: anchor)
        spinRunLoop()
        let closed = popover.popover.contentSize.height
        worldClock.cogClicked()
        worldClock.field.stringValue = "San"
        worldClock.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification))
        spinRunLoop()
        let open = popover.popover.contentSize.height
        try expect(open > closed + 100, "grew from \(closed) to \(open)")
        try expect(worldClock.view.window?.frame.height ?? 0 >= open, "the window follows")
        worldClock.cogClicked()
        spinRunLoop()
        try expectEqual(popover.popover.contentSize.height, closed)
    }

    // MARK: Menu, errors, day changes, login default

    t.run("StatusMenuFactory", "builds a localised menu with the login item ticked") {
        let target = NSObject()
        let on = StatusMenuFactory.make(strings: .danish, launchAtLoginEnabled: true, target: target,
                                        toggleLaunchAtLogin: #selector(NSObject.description))
        try expectEqual(on.items.map(\.title), ["Åbn ved login", "", "Slut DateBar"])
        try expectEqual(on.items[0].state, .on)
        try expect(on.items[0].target === target)
        try expectEqual(on.items[2].action, #selector(NSApplication.terminate(_:)))
        let off = StatusMenuFactory.make(strings: .english, launchAtLoginEnabled: false, target: target,
                                         toggleLaunchAtLogin: #selector(NSObject.description))
        try expectEqual(off.items[0].state, .off)
    }
    t.run("StatusItemMenuPresenter", "attaches the menu only while it is open") {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        defer { NSStatusBar.system.removeStatusItem(item) }
        nonisolated(unsafe) let menu = NSMenu()
        menu.addItem(withTitle: "Test", action: nil, keyEquivalent: "")
        let closer = Timer(timeInterval: 0.2, repeats: false) { _ in MainActor.assumeIsolated { menu.cancelTracking() } }
        RunLoop.main.add(closer, forMode: .common)
        StatusItemMenuPresenter().present(menu, on: item)
        closer.invalidate()
        try expect(item.menu == nil)
    }
    t.run("AlertErrorPresenter", "shows only the headline and logs the error") {
        let log = FakeErrorLog()
        let presenter = AlertErrorPresenter(title: "Headline", errorLog: log)
        let alert = presenter.makeAlert()
        try expectEqual(alert.messageText, "Headline")
        try expectEqual(alert.informativeText, "")
        let raw = NSError(domain: "SMAppServiceErrorDomain", code: 125, userInfo: [
            NSLocalizedDescriptionKey: "Raw description",
            NSLocalizedRecoverySuggestionErrorKey: "Raw recovery",
        ])
        nonisolated(unsafe) var shown: [String] = []
        let closer = Timer(timeInterval: 0.2, repeats: false) { _ in
            MainActor.assumeIsolated {
                var views = [NSApp.modalWindow?.contentView].compactMap { $0 }
                while let view = views.popLast() {
                    views.append(contentsOf: view.subviews)
                    if let field = view as? NSTextField { shown.append(field.stringValue) }
                }
                NSApp.abortModal()
            }
        }
        RunLoop.main.add(closer, forMode: .common)
        presenter.present(raw)
        closer.invalidate()
        try expect(shown.contains("Headline"))
        try expect(!shown.contains { $0.contains("Raw") || $0.contains("SMAppService") })
        try expectEqual(log.errors.map { ($0 as NSError).code }, [125])
    }
    t.run("SystemErrorLog", "takes an error") {
        SystemErrorLog().log(FakeError())
    }
    t.run("DayChangeObserver", "reports midnight, clock, time zone and wake notifications") {
        let center = NotificationCenter()
        let workspace = NotificationCenter()
        let observer = DayChangeObserver(center: center, workspaceCenter: workspace)
        var count = 0
        observer.start { count += 1 }
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            center.post(name: name, object: nil)
        }
        workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        spinRunLoop()
        try expectEqual(count, 4)
    }
    t.run("LaunchAtLoginPrompt", "asks once and turns Launch at Login on for a yes") {
        let loginItem = FakeLoginItem()
        let settings = FakeSettings()
        let question = FakeQuestion()
        let errors = FakeErrorPresenter()
        let prompt = LaunchAtLoginPrompt(loginItem: loginItem, settings: settings, question: question, errorPresenter: errors)
        prompt.apply()
        try expectEqual(question.askCount, 1)
        try expectEqual(loginItem.registerCount, 1)
        try expectEqual(settings.values[LaunchAtLoginPrompt.askedKey], true)
        try loginItem.unregister()
        prompt.apply()
        try expectEqual(question.askCount, 1, "it never asks twice")
        try expectEqual(loginItem.registerCount, 1, "switching it off sticks")
    }
    t.run("LaunchAtLoginPrompt", "leaves Launch at Login off for a no, and does not ask again") {
        let loginItem = FakeLoginItem()
        let settings = FakeSettings()
        let question = FakeQuestion()
        question.answer = false
        let prompt = LaunchAtLoginPrompt(loginItem: loginItem, settings: settings, question: question,
                                         errorPresenter: FakeErrorPresenter())
        prompt.apply()
        prompt.apply()
        try expectEqual(question.askCount, 1)
        try expectEqual(loginItem.registerCount, 0)
        try expectEqual(settings.values[LaunchAtLoginPrompt.askedKey], true)
    }
    t.run("LaunchAtLoginPrompt", "does not ask people who already have the app") {
        let settings = FakeSettings()
        settings.values["LaunchAtLoginDefaultApplied"] = true
        let question = FakeQuestion()
        LaunchAtLoginPrompt(loginItem: FakeLoginItem(), settings: settings, question: question,
                            errorPresenter: FakeErrorPresenter()).apply()
        try expectEqual(question.askCount, 0)
    }
    t.run("LaunchAtLoginPrompt", "shows the error if registering fails, and does not ask again") {
        let loginItem = FakeLoginItem()
        loginItem.error = FakeError()
        let settings = FakeSettings()
        let question = FakeQuestion()
        let errors = FakeErrorPresenter()
        let prompt = LaunchAtLoginPrompt(loginItem: loginItem, settings: settings, question: question, errorPresenter: errors)
        prompt.apply()
        prompt.apply()
        try expectEqual(errors.errors.count, 1)
        try expectEqual(question.askCount, 1)
    }
    t.run("AlertLaunchAtLoginQuestion", "asks in the user's language with Yes as the default") {
        let activator = FakeActivator()
        let question = AlertLaunchAtLoginQuestion(strings: .german, activator: activator)
        let alert = question.makeAlert()
        try expectEqual(alert.messageText, AppStrings.german.launchAtLoginQuestion)
        try expectEqual(alert.informativeText, AppStrings.german.launchAtLoginQuestionDetail)
        try expectEqual(alert.buttons.map(\.title), ["Ja", "Nein"])
        try expectEqual(alert.buttons[0].keyEquivalent, "\r")
        try expectEqual(alert.buttons[1].keyEquivalent, AlertLaunchAtLoginQuestion.escapeKeyEquivalent)
        try expect(AlertLaunchAtLoginQuestion.isYes(.alertFirstButtonReturn))
        try expect(!AlertLaunchAtLoginQuestion.isYes(.alertSecondButtonReturn))
        let closer = Timer(timeInterval: 0.2, repeats: false) { _ in MainActor.assumeIsolated { NSApp.abortModal() } }
        RunLoop.main.add(closer, forMode: .common)
        try expect(!question.askToLaunchAtLogin(), "closing it without an answer is a no")
        closer.invalidate()
        try expectEqual(activator.activations, [true])
    }
    t.run("SystemClock", "reads the current time") {
        let before = Date()
        let now = SystemClock().now()
        try expect(now >= before && now <= Date())
    }

    // MARK: Countdown

    let christmas = Day(year: 2026, month: 12, day: 25)
    let tenth = Day(year: 2026, month: 12, day: 10)

    t.run("Countdown", "counts the nights until the day") {
        let countdown = Countdown(target: christmas)
        try expectEqual(countdown.nights(from: tenth, calendar: calendar), 15)
        try expectEqual(countdown.nights(from: christmas, calendar: calendar), 0)
        try expectEqual(countdown.nights(from: Day(year: 2026, month: 12, day: 26), calendar: calendar), -1)
        try expectEqual(Countdown(target: Day(year: 2027, month: 3, day: 29)).nights(from: Day(year: 2027, month: 3, day: 27), calendar: calendar),
                        2, "a clock change in between makes no difference")
    }
    t.run("CountdownLabel", "says the nights, today on the day, and nothing once it has passed") {
        let countdown = Countdown(target: christmas)
        let label = CountdownLabel(countdown: countdown, today: tenth, strings: .english, calendar: calendar)!
        try expectEqual(label.title, "15 nights")
        try expectEqual(label.detail, "15 nights until 25 December")
        let eve = CountdownLabel(countdown: countdown, today: Day(year: 2026, month: 12, day: 24), strings: .english,
                                 calendar: calendar)!
        try expectEqual(eve.title, "1 night")
        let day = CountdownLabel(countdown: countdown, today: christmas, strings: .english, calendar: calendar)!
        try expectEqual(day.title, "Today")
        try expectEqual(day.detail, "Today · 25 December")
        try expectEqual(CountdownLabel(countdown: countdown, today: Day(year: 2026, month: 12, day: 26),
                                       strings: .english, calendar: calendar), nil)
        var german = calendar
        german.locale = Locale(identifier: "de_DE")
        try expectEqual(CountdownLabel(countdown: countdown, today: tenth, strings: .german, calendar: german)!.detail,
                        "15 Nächte bis 25. Dezember")
    }
    t.run("DefaultsCountdownStore", "saves, forgets and loads the day, and shrugs off junk") {
        let settings = FakeDataSettings()
        let store = DefaultsCountdownStore(settings: settings)
        try expectEqual(store.load(), nil)
        store.save(christmas)
        try expectEqual(store.load(), christmas)
        store.save(nil)
        try expectEqual(store.load(), nil)
        settings.values[DefaultsCountdownStore.key] = Data("junk".utf8)
        try expectEqual(store.load(), nil)
    }
    t.run("CountdownKeeper", "starts from the saved day, and saves and reports each change") {
        let store = FakeCountdownStore(christmas)
        let keeper = CountdownKeeper(store: store)
        try expectEqual(keeper.countdown, Countdown(target: christmas))
        var changes = 0
        keeper.addObserver { changes += 1 }
        keeper.stop()
        try expectEqual(keeper.countdown, nil)
        try expectEqual(store.saved, nil)
        keeper.start(to: tenth)
        try expectEqual(keeper.countdown, Countdown(target: tenth))
        try expectEqual(store.saved, tenth)
        try expectEqual(changes, 2)
    }
    t.run("CalendarViewController", "offers a countdown to a day still to come, and a way to stop it") {
        let keeper = CountdownKeeper(store: FakeCountdownStore())
        let (controller, _) = makeController(date(2026, 12, 10), countdown: keeper)
        _ = controller.view
        try expect(controller.gridView(controller.grid, menuFor: tenth) == nil, "not today")
        try expect(controller.gridView(controller.grid, menuFor: Day(year: 2026, month: 12, day: 1)) == nil, "not the past")
        let menu = controller.gridView(controller.grid, menuFor: christmas)!
        try expectEqual(menu.items.map(\.title), ["Count Down to 25 December"])
        menu.performActionForItem(at: 0)
        try expectEqual(keeper.countdown, Countdown(target: christmas))
        try expectEqual(controller.gridView(controller.grid, menuFor: christmas)!.items.map(\.title),
                        ["Stop Counting Down"], "already counting down to it")
        let other = controller.gridView(controller.grid, menuFor: Day(year: 2026, month: 12, day: 31))!
        try expectEqual(other.items.map(\.title), ["Count Down to 31 December", "Stop Counting Down"])
        other.performActionForItem(at: 1)
        try expectEqual(keeper.countdown, nil)
    }

    t.run("CalendarViewController", "shows the countdown under the calendar, or a muted hint") {
        let keeper = CountdownKeeper(store: FakeCountdownStore())
        let (controller, clock) = makeController(date(2026, 12, 10), countdown: keeper)
        _ = controller.view
        let line = controller.countdownLabel
        try expectEqual(line.stringValue, "Right-click a date to count down")
        try expectEqual(line.textColor, Palette.summaryHint)
        try expectEqual(line.toolTip, nil)
        keeper.start(to: christmas)
        try expectEqual(line.stringValue, "15 nights until 25 December")
        try expectEqual(line.textColor, Palette.summary)
        try expectEqual(line.font, Palette.summaryCountFont)
        try expectEqual(line.toolTip, "Right-click a date to change or stop the countdown")
        clock.current = date(2026, 12, 25)
        controller.refreshToday()
        try expectEqual(line.stringValue, "Today · 25 December")
        keeper.stop()
        try expectEqual(line.stringValue, "Right-click a date to count down")
    }
    t.run("AppStrings", "the countdown hint fits under the calendar in every language") {
        for (code, strings) in AppStrings.byLanguage {
            let width = (strings.countdownHint as NSString).size(withAttributes: [.font: Palette.summaryFont]).width
            try expect(width <= GridGeometry.standard.size.width, "\(code) is \(width) wide")
        }
    }

    // MARK: AppController

    @MainActor
    final class Harness {
        let presenter = FakePresenter()
        let today = FakeToday()
        let dayChanges = FakeDayChanges()
        let loginItem = FakeLoginItem()
        let settings = FakeSettings()
        let menuPresenter = FakeMenuPresenter()
        let errorPresenter = FakeErrorPresenter()
        let question = FakeQuestion()
        let events = FakeEvents()
        let activator = FakeActivator()
        let clock = FakeClock(date(2026, 12, 10))
        let countdownStore: FakeCountdownStore
        let countdown: CountdownKeeper
        let menuBarCity: MenuBarCityKeeper
        let ticker = FakeTicker()
        let mainMenu = FakeMainMenu()
        let controller: AppController

        init(countdownTo day: Day? = nil, menuBarCity city: City? = nil) {
            countdownStore = FakeCountdownStore(day)
            countdown = CountdownKeeper(store: countdownStore)
            menuBarCity = MenuBarCityKeeper(store: FakeMenuBarCityStore(city))
            controller = AppController(dependencies: .init(
                strings: .french, statusBar: NSStatusBar.system, presenter: presenter, today: today,
                dayChanges: dayChanges, loginItem: loginItem,
                launchAtLoginPrompt: LaunchAtLoginPrompt(loginItem: loginItem, settings: settings, question: question,
                                                         errorPresenter: errorPresenter),
                menuPresenter: menuPresenter, errorPresenter: errorPresenter, events: events, activator: activator,
                clock: clock, calendar: gregorian(), countdown: countdown, menuBarCity: menuBarCity,
                menuBarClock: MenuBarClock(
                    worldClock: WorldClock(calendar: gregorian(), currentLocationName: "", holidays: FakeHolidays()),
                    zoneCode: ZoneCode()),
                ticker: ticker, mainMenu: mainMenu))
        }

        func tearDown() {
            if let item = controller.statusItem { NSStatusBar.system.removeStatusItem(item) }
        }
    }

    t.run("AppController", "puts a localised icon in the menu bar and asks about Launch at Login") {
        let h = Harness()
        defer { h.tearDown() }
        h.controller.start()
        let item = h.controller.statusItem!
        try expectEqual(item.autosaveName, AppController.autosaveName)
        let edit = h.mainMenu.mainMenu!.items.first!.submenu!
        try expectEqual(edit.items.map(\.keyEquivalent), ["z", "z", "x", "c", "v", "a"])
        try expectEqual(edit.items.last!.action, #selector(NSText.selectAll(_:)))
        try expectEqual(edit.items[1].keyEquivalentModifierMask, [.command, .shift])
        try expect(item.button!.image!.isTemplate)
        try expectEqual(item.button!.toolTip, "Calendrier")
        try expect(item.button!.target === h.controller)
        try expectEqual(h.question.askCount, 1)
        try expectEqual(h.loginItem.registerCount, 1)
        h.dayChanges.onChange!()
        try expectEqual(h.today.refreshCount, 1)
    }
    t.run("AppController", "toggles the calendar on a plain click") {
        let h = Harness()
        defer { h.tearDown() }
        h.controller.start()
        let button = h.controller.statusItem!.button!
        h.events.currentEvent = mouseEvent(.leftMouseUp)
        h.controller.statusItemClicked(button)
        try expect(h.presenter.shownFrom === button)
        try expectEqual(h.activator.activations, [true])
        h.controller.statusItemClicked(button)
        try expectEqual(h.presenter.closeCount, 1)
        try expect(!h.presenter.isShown)
    }
    t.run("AppController", "opens the menu on a right click") {
        let h = Harness()
        defer { h.tearDown() }
        h.controller.start()
        h.presenter.isShown = true
        h.events.currentEvent = mouseEvent(.rightMouseUp)
        h.controller.statusItemClicked(h.controller.statusItem!.button!)
        try expectEqual(h.presenter.closeCount, 1)
        try expect(h.menuPresenter.item === h.controller.statusItem)
        try expectEqual(h.menuPresenter.menu!.items.first!.title, "Ouvrir à la connexion")
        try expectEqual(h.menuPresenter.menu!.items.first!.state, .on)
    }
    t.run("AppController", "switches Launch at Login and reports failures") {
        let h = Harness()
        h.controller.toggleLaunchAtLogin()
        try expectEqual(h.loginItem.registerCount, 1)
        h.controller.toggleLaunchAtLogin()
        try expectEqual(h.loginItem.unregisterCount, 1)
        h.loginItem.error = FakeError()
        h.controller.toggleLaunchAtLogin()
        try expectEqual(h.errorPresenter.errors.count, 1)
    }

    t.run("AppController", "shows the nights left beside the icon, and follows the countdown") {
        let h = Harness(countdownTo: christmas)
        defer { h.tearDown() }
        h.controller.start()
        let button = h.controller.statusItem!.button!
        try expectEqual(button.title, "15 nuits")
        try expectEqual(button.imagePosition, .imageLeading)
        try expectEqual(button.toolTip, "15 nuits avant le 25 December", "dates follow the region, here British")
        h.countdown.stop()
        try expectEqual(button.title, "")
        try expectEqual(button.imagePosition, .imageOnly)
        try expectEqual(button.toolTip, "Calendrier")
        h.countdown.start(to: Day(year: 2026, month: 12, day: 11))
        try expectEqual(button.title, "1 nuit")
    }
    t.run("AppController", "counts down each day and stops once the day has passed") {
        let h = Harness(countdownTo: Day(year: 2026, month: 12, day: 11))
        defer { h.tearDown() }
        h.controller.start()
        let button = h.controller.statusItem!.button!
        h.clock.current = date(2026, 12, 11)
        h.dayChanges.onChange!()
        try expectEqual(button.title, "Aujourd’hui")
        h.clock.current = date(2026, 12, 12)
        h.dayChanges.onChange!()
        try expectEqual(button.title, "")
        try expectEqual(h.countdown.countdown, nil)
        try expectEqual(h.countdownStore.saved, nil)
    }

    t.run("AppController", "shows the chosen city's time beside the icon, and keeps it current") {
        let sydney = City.defaults[0]
        let h = Harness(menuBarCity: sydney)
        defer { h.tearDown() }
        h.controller.start()
        let button = h.controller.statusItem!.button!
        try expectEqual(button.title, "Sydney (AEDT) 23:00")
        try expectEqual(button.imagePosition, .imageLeading)
        try expectEqual(button.toolTip, "Calendrier")
        h.clock.current = date(2026, 12, 10, hour: 1)
        h.ticker.tick!()
        try expectEqual(button.title, "Sydney (AEDT) 12:00")
        h.menuBarCity.choose(nil)
        try expectEqual(button.title, "", "the system clock already shows the time here")
        try expectEqual(button.imagePosition, .imageOnly)
        h.menuBarCity.choose(City(name: "Nowhere", timeZoneIdentifier: "Nowhere/Gone"))
        try expectEqual(button.title, "", "a time zone the system no longer knows shows nothing")
    }
    t.run("AppController", "a countdown takes the city's place until it stops") {
        let h = Harness(countdownTo: Day(year: 2026, month: 12, day: 11), menuBarCity: City.defaults[0])
        defer { h.tearDown() }
        h.controller.start()
        let button = h.controller.statusItem!.button!
        try expectEqual(button.title, "1 nuit")
        h.countdown.stop()
        try expectEqual(button.title, "Sydney (AEDT) 23:00")
        h.countdown.start(to: Day(year: 2026, month: 12, day: 11))
        h.clock.current = date(2026, 12, 12)
        h.dayChanges.onChange!()
        try expectEqual(button.title, "Sydney (AEDT) 23:00", "back to the city once the day has passed")
        try expectEqual(h.countdown.countdown, nil)
    }

    // MARK: AppDelegate, AppLauncher, AppComposition

    t.run("AppDelegate", "builds and starts the controller after launch") {
        let h = Harness()
        defer { h.tearDown() }
        let delegate = AppDelegate { h.controller }
        try expect(delegate.controller == nil)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        try expect(delegate.controller === h.controller)
        try expect(h.controller.statusItem != nil)
    }
    t.run("AppLauncher", "runs as an accessory app with the delegate") {
        let app = FakeApplication()
        let delegate = AppDelegate { Harness().controller }
        AppLauncher.run(app, delegate: delegate)
        try expect(app.delegate === delegate)
        try expectEqual(app.policy, .accessory)
        try expect(app.didRun)
    }
    t.run("AppComposition", "wires the real services together") {
        let controller = AppComposition.makeController()
        try expect(controller.statusItem == nil, "nothing appears until start")
    }
}

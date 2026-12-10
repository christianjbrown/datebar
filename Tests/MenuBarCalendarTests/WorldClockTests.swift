import AppKit
@testable import CalendarCore
@testable import MenuBarCalendarKit

@MainActor
func worldClockCoreTests() {
    let t = TestRun.shared
    let catalogue = CityCatalogue.standard(knownIdentifiers: TimeZone.knownTimeZoneIdentifiers)
    func city(_ name: String) -> City { catalogue.cities.first { $0.name == name }! }

    // MARK: City and CityCatalogue

    t.run("City", "starts with seven cities, all with real time zones") {
        try expectEqual(City.defaults.map(\.name),
                        ["Sydney", "Singapore", "Berlin", "London", "New York", "São Paulo", "San Francisco"])
        try expect(City.defaults.allSatisfy { $0.timeZone != nil })
        try expectEqual(City(name: "Nowhere", timeZoneIdentifier: "Not/AZone").timeZone, nil)
    }
    t.run("CityCatalogue", "lists only cities whose time zone exists, each name once") {
        try expect(catalogue.cities.allSatisfy { $0.timeZone != nil }, "every city has a real zone")
        let folded = catalogue.cities.map { CityCatalogue.fold($0.name) }
        try expectEqual(Set(folded).count, folded.count)
    }
    t.run("CityCatalogue", "names a city after the last part of a time zone") {
        try expectEqual(CityCatalogue.city(fromIdentifier: "America/Argentina/Buenos_Aires"),
                        City(name: "Buenos Aires", timeZoneIdentifier: "America/Argentina/Buenos_Aires"))
        try expectEqual(CityCatalogue.city(fromIdentifier: "UTC"), nil)
        try expectEqual(CityCatalogue.city(fromIdentifier: "Etc/GMT+5"), nil)
    }
    t.run("CityCatalogue", "adds the system's zones, but not ones already listed under a better name") {
        let small = CityCatalogue.standard(knownIdentifiers: ["Asia/Kolkata", "America/Sao_Paulo", "UTC"])
        try expect(small.cities.contains(City(name: "Kolkata", timeZoneIdentifier: "Asia/Kolkata")))
        try expect(!small.cities.contains { $0.name == "Sao Paulo" }, "São Paulo is already listed")
        try expectEqual(small.cities.count, CityCatalogue.listed.count + 1)
    }
    t.run("CityCatalogue", "suggests by name or by any word, ignoring accents and case") {
        try expectEqual(catalogue.suggestions(for: "sao p", excluding: [], limit: 5).first?.name, "São Paulo")
        try expect(catalogue.suggestions(for: "YORK", excluding: [], limit: 5).contains { $0.name == "New York" })
        try expectEqual(catalogue.suggestions(for: "  ", excluding: [], limit: 5), [])
        try expectEqual(catalogue.suggestions(for: "zzzz", excluding: [], limit: 5), [])
    }
    t.run("CityCatalogue", "puts whole-name matches first, then sorts by name, up to the limit") {
        let mini = CityCatalogue(cities: [
            City(name: "Lake Paris", timeZoneIdentifier: "America/Chicago"),
            City(name: "Paris", timeZoneIdentifier: "Europe/Paris"),
            City(name: "Pago Pago", timeZoneIdentifier: "Pacific/Pago_Pago"),
            City(name: "Berlin", timeZoneIdentifier: "Europe/Berlin"),
        ])
        try expectEqual(mini.suggestions(for: "pa", excluding: [], limit: 5).map(\.name), ["Pago Pago", "Paris", "Lake Paris"])
        try expectEqual(mini.suggestions(for: "pa", excluding: [], limit: 2).map(\.name), ["Pago Pago", "Paris"])
        try expectEqual(mini.suggestions(for: "pa", excluding: [mini.cities[1]], limit: 5).map(\.name), ["Pago Pago", "Lake Paris"])
    }

    // MARK: WorldClockState

    t.run("WorldClockState", "edits with the cog, searching as you type") {
        var state = WorldClockState(cities: City.defaults)
        try expect(!state.apply(.toggleEditing, catalogue: catalogue))
        try expect(state.isEditing)
        state.apply(.search("Tok"), catalogue: catalogue)
        try expectEqual(state.query, "Tok")
        try expectEqual(state.suggestions.first?.name, "Tokyo")
        try expectEqual(state.highlighted, 0)
        state.apply(.toggleEditing, catalogue: catalogue)
        try expect(!state.isEditing)
        try expectEqual(state.query, "")
        try expectEqual(state.suggestions, [])
    }
    t.run("WorldClockState", "moves the highlight within the suggestions") {
        var state = WorldClockState(cities: [])
        state.apply(.moveHighlight(1), catalogue: catalogue)
        try expectEqual(state.highlighted, 0, "nothing to move through")
        state.apply(.search("San"), catalogue: catalogue)
        try expectEqual(state.suggestions.count, WorldClockState.suggestionLimit)
        state.apply(.moveHighlight(1), catalogue: catalogue)
        state.apply(.moveHighlight(1), catalogue: catalogue)
        try expectEqual(state.highlighted, 2)
        state.apply(.moveHighlight(10), catalogue: catalogue)
        try expectEqual(state.highlighted, WorldClockState.suggestionLimit - 1)
        state.apply(.moveHighlight(-10), catalogue: catalogue)
        try expectEqual(state.highlighted, 0)
    }
    t.run("WorldClockState", "adds the highlighted suggestion on Return, and clears the field") {
        var state = WorldClockState(cities: City.defaults)
        try expect(!state.apply(.addHighlighted, catalogue: catalogue), "nothing typed, nothing added")
        state.apply(.search("Toky"), catalogue: catalogue)
        try expect(state.apply(.addHighlighted, catalogue: catalogue))
        try expectEqual(state.cities.last, city("Tokyo"))
        try expectEqual(state.query, "")
        try expectEqual(state.suggestions, [])
        try expect(!state.apply(.add(city("Tokyo")), catalogue: catalogue), "a city is only added once")
        state.apply(.search("Toky"), catalogue: catalogue)
        try expect(!state.suggestions.contains(city("Tokyo")), "cities already on the clock are not suggested")
    }
    t.run("WorldClockState", "removes a city, and offers it again") {
        var state = WorldClockState(cities: City.defaults)
        state.apply(.search("Lond"), catalogue: catalogue)
        try expect(!state.suggestions.contains(city("London")))
        try expect(state.apply(.remove(city("London")), catalogue: catalogue))
        try expect(!state.cities.contains(city("London")))
        try expect(state.suggestions.contains(city("London")))
    }

    // MARK: CityLabeler

    t.run("CityLabeler", "names the country after the city, in the user's language") {
        let english = CityLabeler(locale: Locale(identifier: "en_GB"))
        try expectEqual(english.label(for: city("Perth")), "Perth, Australia")
        try expectEqual(english.label(for: city("São Paulo")), "São Paulo, Brazil")
        try expectEqual(english.label(for: city("Kyiv")), "Kyiv, Ukraine", "an older zone name still has a country")
        try expectEqual(CityLabeler(locale: Locale(identifier: "de_DE")).label(for: city("Perth")), "Perth, Australien")
        try expect(CityLabeler(locale: nil).label(for: city("Perth")).hasPrefix("Perth, "), "no locale means the user's own")
    }
    t.run("CityLabeler", "names a city-state once, and a city with no known country by itself") {
        let english = CityLabeler(locale: Locale(identifier: "en_GB"))
        try expectEqual(english.label(for: city("Singapore")), "Singapore")
        try expectEqual(english.label(for: City(name: "Atlantis", timeZoneIdentifier: "Sea/Atlantis")), "Atlantis")
    }
    t.run("CityLabeler", "knows the country of every city the add field can find") {
        let unknown = catalogue.cities.filter { CityCatalogue.countryCode(for: $0.timeZoneIdentifier) == nil }
        try expectEqual(unknown.map(\.name), [])
    }

    // MARK: WorldClock rows

    let noonInLondon = date(2026, 11, 18, hour: 12)
    t.run("WorldClock", "lists the default cities earliest first, with times in the user's format") {
        let rows = WorldClock(calendar: gregorian()).rows(for: City.defaults, at: noonInLondon)
        try expectEqual(rows.map(\.city.name),
                        ["San Francisco", "New York", "São Paulo", "London", "Berlin", "Singapore", "Sydney"])
        try expectEqual(rows.map(\.time), ["04:00", "07:00", "09:00", "12:00", "13:00", "20:00", "23:00"])
        try expect(rows.allSatisfy { $0.weekday == nil }, "it is Wednesday everywhere")
    }
    t.run("WorldClock", "shows the weekday where it is already tomorrow or still yesterday") {
        let rows = WorldClock(calendar: gregorian()).rows(for: City.defaults, at: date(2026, 11, 18, hour: 21))
        try expectEqual(rows.last!.city.name, "Sydney")
        try expectEqual(rows.last!.time, "08:00")
        try expectEqual(rows.last!.weekday, "Thu")
        try expectEqual(rows.first!.weekday, nil)
        let early = WorldClock(calendar: gregorian()).rows(for: City.defaults, at: date(2026, 11, 18, hour: 2))
        try expectEqual(early.first!.weekday, "Tue", "San Francisco is still on Tuesday")
    }
    t.run("WorldClock", "orders cities in the same zone by name, and skips unknown zones") {
        let cities = [city("Manchester"), city("London"), City(name: "Atlantis", timeZoneIdentifier: "Sea/Atlantis")]
        let rows = WorldClock(calendar: gregorian()).rows(for: cities, at: noonInLondon)
        try expectEqual(rows.map(\.city.name), ["London", "Manchester"])
    }
    t.run("WorldClock", "calls six in the morning until six in the evening daytime") {
        let rows = WorldClock(calendar: gregorian()).rows(for: City.defaults, at: noonInLondon)
        try expectEqual(rows.map(\.isDaytime), [false, true, true, true, true, false, false])
        let clock = WorldClock(calendar: gregorian())
        let london = TimeZone(identifier: "Europe/London")!
        let minute: TimeInterval = 60
        try expect(!clock.isDaytime(at: date(2026, 11, 18, hour: 6).addingTimeInterval(-minute), in: london))
        try expect(clock.isDaytime(at: date(2026, 11, 18, hour: 6), in: london))
        try expect(clock.isDaytime(at: date(2026, 11, 18, hour: 18).addingTimeInterval(-minute), in: london))
        try expect(!clock.isDaytime(at: date(2026, 11, 18, hour: 18), in: london))
    }
    t.run("WorldClock", "uses 12 hour time where the region does") {
        var american = gregorian()
        american.locale = Locale(identifier: "en_US")
        let rows = WorldClock(calendar: american).rows(for: [city("London")], at: noonInLondon)
        try expect(rows[0].time.hasPrefix("12:00") && rows[0].time.hasSuffix("PM"), rows[0].time)
    }
}

@MainActor
func worldClockKitTests() {
    let t = TestRun.shared

    // MARK: MinuteTicker

    t.run("MinuteTicker", "ticks on the beat until stopped") {
        let ticker = MinuteTicker(clock: SystemClock(), period: 0.05)
        var ticks = 0
        ticker.start { ticks += 1 }
        spinRunLoop(0.3)
        try expect(ticks >= 2, "ticked \(ticks) times")
        ticker.stop()
        try expect(ticker.timer == nil)
        let stoppedAt = ticks
        spinRunLoop(0.15)
        try expectEqual(ticks, stoppedAt)
        try expectEqual(MinuteTicker(clock: SystemClock()).timer, nil)
    }
    t.run("MinuteTicker", "lines its first tick up with the start of the next minute") {
        let ticker = MinuteTicker(clock: FakeClock(Date(timeIntervalSinceReferenceDate: 130)))
        ticker.start {}
        defer { ticker.stop() }
        try expectEqual(ticker.timer?.fireDate, Date(timeIntervalSinceReferenceDate: 180))
        try expectEqual(ticker.timer?.timeInterval, MinuteTicker.minute)
    }

    // MARK: DefaultsCityStore

    t.run("DefaultsCityStore", "saves and loads the cities, and shrugs off nothing or junk") {
        let settings = FakeDataSettings()
        let store = DefaultsCityStore(settings: settings)
        try expectEqual(store.load(), nil)
        store.save([])
        try expectEqual(store.load(), [], "an emptied clock stays empty")
        store.save(City.defaults)
        try expectEqual(store.load(), City.defaults)
        settings.values[DefaultsCityStore.key] = Data("junk".utf8)
        try expectEqual(store.load(), nil)
    }
    t.run("DefaultsCityStore", "works with the real user defaults") {
        let suite = "WorldClockTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = DefaultsCityStore(settings: defaults)
        store.save(Array(City.defaults.prefix(2)))
        try expectEqual(store.load(), Array(City.defaults.prefix(2)))
    }

    // MARK: WorldClockViewController

    func names(_ controller: WorldClockViewController) -> [String] {
        controller.rowsStack.arrangedSubviews.map { ($0 as! WorldClockRowView).nameLabel.stringValue }
    }
    func rowViews(_ controller: WorldClockViewController) -> [WorldClockRowView] {
        controller.rowsStack.arrangedSubviews.map { $0 as! WorldClockRowView }
    }
    func suggestions(_ controller: WorldClockViewController) -> [SuggestionView] {
        controller.suggestionsStack.arrangedSubviews.map { $0 as! SuggestionView }
    }
    func command(_ controller: WorldClockViewController, _ selector: Selector) -> Bool {
        controller.control(controller.field, textView: NSTextView(), doCommandBy: selector)
    }
    func type(_ text: String, into controller: WorldClockViewController) {
        controller.field.stringValue = text
        controller.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification))
    }

    t.run("WorldClockViewController", "is never built from a nib") {
        try expect(WorldClockViewController(coder: NSCoder()) == nil)
    }
    t.run("WorldClockViewController", "shows each city's time, earliest first, and keeps it current") {
        let (controller, clock, ticker) = makeWorldClock(date(2026, 11, 18, hour: 12), strings: .german)
        _ = controller.view
        try expectEqual(controller.titleLabel.stringValue, "Weltuhr")
        try expectEqual(controller.cogButton.toolTip, "Städte bearbeiten")
        try expectEqual(controller.field.placeholderString, "Stadt hinzufügen")
        try expectEqual(names(controller), ["San Francisco", "New York", "São Paulo", "London", "Berlin", "Singapore", "Sydney"])
        try expectEqual(rowViews(controller).first!.timeLabel.stringValue, "04:00")
        try expectEqual(rowViews(controller).map { $0.periodIcon.toolTip! },
                        ["Nacht", "Tag", "Tag", "Tag", "Tag", "Nacht", "Nacht"])
        try expectEqual(rowViews(controller)[0].periodIcon.contentTintColor, WorldClockStyle.moonColor)
        try expectEqual(rowViews(controller)[1].periodIcon.contentTintColor, WorldClockStyle.sunColor)
        try expectEqual(rowViews(controller)[0].arrangedSubviews.suffix(2), [rowViews(controller)[0].periodIcon,
                                                                          rowViews(controller)[0].timeLabel],
                        "the sun or moon sits just before the time")
        try expect(rowViews(controller).allSatisfy { $0.removeButton == nil && $0.weekdayLabel == nil })
        try expect(controller.field.isHidden)
        clock.current = date(2026, 11, 18, hour: 21)
        ticker.tick!()
        try expectEqual(rowViews(controller).last!.timeLabel.stringValue, "08:00")
        try expectEqual(rowViews(controller).last!.weekdayLabel?.stringValue, "Thu")
        clock.current = date(2026, 11, 18, hour: 22)
        controller.refresh()
        try expectEqual(rowViews(controller).last!.timeLabel.stringValue, "09:00")
    }
    t.run("WorldClockViewController", "loads the saved cities") {
        let (controller, _, _) = makeWorldClock(store: FakeCityStore([City.defaults[3]]))
        _ = controller.view
        try expectEqual(names(controller), ["London"])
    }
    t.run("WorldClockViewController", "the cog shows the add field and remove buttons, and Escape puts them away") {
        let (controller, _, _) = makeWorldClock()
        let window = hostWindow(for: controller.view, size: NSSize(width: 230, height: 400))
        var finished = 0
        controller.onFinishEditing = { finished += 1 }
        controller.cogButton.performClick(nil)
        try expect(controller.state.isEditing)
        try expect(!controller.field.isHidden)
        try expect(window.firstResponder === controller.field.currentEditor())
        let remove = rowViews(controller).first!.removeButton!
        try expectEqual(remove.toolTip, "Remove San Francisco")
        try expectEqual(remove.tag, 0)
        try expect(command(controller, #selector(NSResponder.cancelOperation(_:))))
        try expect(!controller.state.isEditing)
        try expect(controller.field.isHidden)
        try expectEqual(finished, 1)
        try expect(rowViews(controller).allSatisfy { $0.removeButton == nil })
    }
    t.run("WorldClockViewController", "removes a city with its minus button and saves") {
        let store = FakeCityStore()
        let (controller, _, _) = makeWorldClock(store: store)
        _ = controller.view
        controller.cogClicked()
        rowViews(controller)[3].removeButton!.performClick(nil)
        try expect(!names(controller).contains("London"))
        try expectEqual(store.saved?.count, 6)
        try expectEqual(store.saveCount, 1)
    }
    t.run("WorldClockViewController", "suggests as you type, moves with the arrows, and adds on Return") {
        let store = FakeCityStore()
        let (controller, _, _) = makeWorldClock(store: store)
        _ = controller.view
        controller.cogClicked()
        type("San", into: controller)
        try expectEqual(suggestions(controller).count, WorldClockState.suggestionLimit)
        try expect(suggestions(controller)[0].isHighlighted)
        try expect(command(controller, #selector(NSResponder.moveDown(_:))))
        try expect(command(controller, #selector(NSResponder.moveDown(_:))))
        try expect(command(controller, #selector(NSResponder.moveUp(_:))))
        try expect(suggestions(controller)[1].isHighlighted)
        let picked = controller.state.suggestions[1].name
        try expect(command(controller, #selector(NSResponder.insertNewline(_:))))
        try expect(names(controller).contains(picked))
        try expectEqual(controller.field.stringValue, "")
        try expectEqual(suggestions(controller).count, 0)
        try expectEqual(store.saved?.count, 8)
        try expect(!command(controller, #selector(NSResponder.insertTab(_:))), "other keys carry on as normal")
    }
    t.run("WorldClockViewController", "adds a suggestion when it is clicked") {
        let (controller, _, _) = makeWorldClock(date(2026, 11, 18, hour: 12))
        _ = controller.view
        controller.cogClicked()
        type("Tokyo", into: controller)
        let suggestion = suggestions(controller)[0]
        try expectEqual(suggestion.timeLabel.stringValue, "21:00")
        try expectEqual(suggestion.nameLabel.stringValue, "Tokyo, Japan", "suggestions name the country")
        try expectEqual(suggestion.periodIcon.toolTip, "Night-time")
        try expectEqual(suggestion.periodIcon.contentTintColor, Palette.textColor(.today), "white on the highlight")
        suggestion.mouseDown(with: mouseEvent(.leftMouseDown))
        try expect(names(controller).contains("Tokyo"))
    }
    t.run("WorldClockViewController", "puts editing away when the popover opens again") {
        let (controller, _, _) = makeWorldClock()
        _ = controller.view
        controller.cogClicked()
        type("Par", into: controller)
        controller.reset()
        try expect(!controller.state.isEditing)
        try expect(controller.field.isHidden)
        try expectEqual(controller.field.stringValue, "")
        controller.reset()
        try expect(!controller.state.isEditing, "already put away")
    }

    // MARK: Row and suggestion views

    t.run("WorldClockRowView", "is never built from a nib") {
        try expect(WorldClockRowView(coder: NSCoder()) == nil)
    }
    t.run("SuggestionView", "is never built from a nib, and fills only when highlighted") {
        try expect(SuggestionView(coder: NSCoder()) == nil)
        let london = City.defaults[3]
        for highlighted in [true, false] {
            let view = SuggestionView(label: london.name, time: "12:00", isDaytime: true, periodLabel: "Daytime",
                                      isHighlighted: highlighted) {}
            view.frame = NSRect(x: 0, y: 0, width: 180, height: WorldClockStyle.suggestionHeight)
            view.appearance = NSAppearance(named: .aqua)
            let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: rep)
            let corner = rep.colorAt(x: rep.pixelsWide - 4, y: rep.pixelsHigh / 2)!
            try expectEqual(corner.alphaComponent > 0.5, highlighted, "highlighted \(highlighted)")
        }
    }

    // MARK: PopoverContentViewController

    t.run("PopoverContentViewController", "stacks the world clock over the calendar") {
        try expect(PopoverContentViewController(coder: NSCoder()) == nil)
        let clock = FakeClock(date(2026, 11, 18))
        let calendarController = CalendarViewController(clock: clock, calendar: gregorian(), strings: .english)
        let (worldClock, worldTime, _) = makeWorldClock()
        let content = PopoverContentViewController(worldClock: worldClock, calendar: calendarController)
        let window = hostWindow(for: content.view, size: NSSize(width: 230, height: 500))
        let stack = content.view as! NSStackView
        try expect(stack.arrangedSubviews == [worldClock.view, content.separator, calendarController.view])
        try expect(content.children == [worldClock, calendarController])

        worldClock.cogClicked()
        try expect(window.firstResponder === worldClock.field.currentEditor())
        worldClock.cogClicked()
        try expect(window.firstResponder === calendarController.grid, "focus goes back to the calendar")

        clock.current = date(2026, 12, 1)
        worldTime.current = date(2026, 12, 1, hour: 21)
        content.refreshToday()
        try expectEqual(calendarController.state.today, Day(year: 2026, month: 12, day: 1))
        try expectEqual(worldClock.rows.last!.weekday, "Wed")
    }
}

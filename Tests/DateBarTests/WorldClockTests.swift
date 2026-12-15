import AppKit
@testable import CalendarCore
@testable import DateBarKit

@MainActor
func worldClockCoreTests() {
    let t = TestRun.shared
    let catalogue = CityCatalogue.standard(knownIdentifiers: TimeZone.knownTimeZoneIdentifiers, countryLocale: Locale(identifier: "en_GB"))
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
        let small = CityCatalogue.standard(knownIdentifiers: ["Asia/Kolkata", "America/Sao_Paulo", "UTC"], countryLocale: Locale(identifier: "en_GB"))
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
    t.run("CityCatalogue", "also finds a city by its country, in the app's language or English, or its zone's letters") {
        let german = CityCatalogue.standard(knownIdentifiers: TimeZone.knownTimeZoneIdentifiers,
                                            countryLocale: Locale(identifier: "de_DE"))
        let perth = City(name: "Perth", timeZoneIdentifier: "Australia/Perth")
        try expect(german.suggestions(for: "austral", excluding: [], limit: 50).contains(perth))
        try expect(german.suggestions(for: "Österreich", excluding: [], limit: 50).contains { $0.name == "Vienna" })
        try expect(german.suggestions(for: "kingdom", excluding: [], limit: 50).contains(City.defaults[3]),
                   "any word of the country")
        try expect(german.suggestions(for: "awst", excluding: [], limit: 50).contains(perth))
        try expect(german.suggestions(for: "bst", excluding: [], limit: 50).contains(City.defaults[3]),
                   "summer letters too")
        try expectEqual(german.terms[perth], ["australia", "australien", "awst"])
        try expectEqual(german.suggestions(for: "gmt+", excluding: [], limit: 50), [], "offsets are not letters")
        try expectEqual(ZoneCode.letterCodes(forZone: "Asia/Dubai"), [])
        try expectEqual(CityCatalogue.searchTerms(for: City(name: "Nowhere", timeZoneIdentifier: "Nowhere/Gone"),
                                                  countryLocales: [Locale(identifier: "en_GB")]), [],
                        "a zone with no country and no letters")
        let au = german.suggestions(for: "au", excluding: [], limit: 500)
        try expect(au.firstIndex { $0.name == "Auckland" }! < au.firstIndex(of: perth)!, "names before countries")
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
        var state = WorldClockState(cities: citiesWithRoom)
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
        var state = WorldClockState(cities: citiesWithRoom)
        try expect(!state.apply(.addHighlighted, catalogue: catalogue), "nothing typed, nothing added")
        state.apply(.search("Toky"), catalogue: catalogue)
        try expect(state.apply(.addHighlighted, catalogue: catalogue))
        try expectEqual(state.cities.last, city("Tokyo"))
        try expectEqual(state.query, "")
        try expectEqual(state.suggestions, [])
        try expect(!state.apply(.add(city("Tokyo")), catalogue: catalogue), "a city is only added once")
        state.apply(.remove(city("London")), catalogue: catalogue)
        state.apply(.search("Toky"), catalogue: catalogue)
        try expect(!state.suggestions.contains(city("Tokyo")), "cities already on the clock are not suggested")
    }
    t.run("WorldClockState", "holds seven cities, and suggests no more until one goes") {
        var state = WorldClockState(cities: citiesWithRoom)
        try expect(!state.isFull)
        try expect(state.apply(.add(city("Tokyo")), catalogue: catalogue))
        try expect(state.isFull)
        try expect(!state.apply(.add(city("Paris")), catalogue: catalogue), "no room for an eighth")
        state.apply(.search("Par"), catalogue: catalogue)
        try expectEqual(state.suggestions, [])
        state.apply(.remove(city("Tokyo")), catalogue: catalogue)
        try expect(!state.suggestions.isEmpty, "room again")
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
        try expectEqual(english.label(for: city("Perth")), "🇦🇺 Perth, Australia")
        try expectEqual(english.label(for: city("São Paulo")), "🇧🇷 São Paulo, Brazil")
        try expectEqual(english.label(for: city("Kyiv")), "🇺🇦 Kyiv, Ukraine", "an older zone name still has a country")
        try expectEqual(CityLabeler(locale: Locale(identifier: "de_DE")).label(for: city("Perth")), "🇦🇺 Perth, Australien")
        try expect(CityLabeler(locale: nil).label(for: city("Perth")).hasPrefix("🇦🇺 Perth, "), "no locale means the user's own")
    }
    t.run("CityLabeler", "names a city-state once, and a city with no known country by itself") {
        let english = CityLabeler(locale: Locale(identifier: "en_GB"))
        try expectEqual(english.label(for: city("Singapore")), "🇸🇬 Singapore")
        try expectEqual(english.label(for: City(name: "Atlantis", timeZoneIdentifier: "Sea/Atlantis")), "Atlantis")
        try expectEqual(english.name(for: City(name: "Atlantis", timeZoneIdentifier: "Sea/Atlantis")), "Atlantis")
    }
    t.run("CityLabeler", "puts the flag in front of the name on the clock, without the country") {
        let english = CityLabeler(locale: Locale(identifier: "en_GB"))
        try expectEqual(english.name(for: city("Perth")), "🇦🇺 Perth")
        try expectEqual(english.name(for: city("New York")), "🇺🇸 New York")
    }
    t.run("CountryFlag", "writes a region code as its flag") {
        try expectEqual(CountryFlag(regionCode: "GB").emoji, "🇬🇧")
        try expectEqual(CountryFlag(regionCode: "jp").emoji, "🇯🇵")
    }
    t.run("CityLabeler", "knows the country of every city the add field can find") {
        let unknown = catalogue.cities.filter { CityCatalogue.countryCode(for: $0.timeZoneIdentifier) == nil }
        try expectEqual(unknown.map(\.name), [])
    }

    // MARK: WorldClock rows

    let noonInLondon = date(2026, 11, 18, hour: 12)
    let here = "Current location"
    func clock(_ calendar: Calendar = gregorian()) -> WorldClock {
        WorldClock(calendar: calendar, currentLocationName: here, holidays: FakeHolidays())
    }
    func rows(_ cities: [City] = City.defaults, at moment: Date, today: Date? = nil,
              in calendar: Calendar = gregorian()) -> [WorldClockRow] {
        clock(calendar).rows(for: cities, at: moment, today: today ?? moment)
    }
    t.run("WorldClock", "lists the cities and the current location earliest first, in the user's format") {
        let rows = rows(at: noonInLondon)
        try expectEqual(rows.map(\.city.name),
                        ["San Francisco", "New York", "São Paulo", here, "London", "Berlin", "Singapore", "Sydney"])
        try expectEqual(rows.map(\.time), ["04:00", "07:00", "09:00", "12:00", "12:00", "13:00", "20:00", "23:00"])
        try expect(rows.allSatisfy { $0.weekday == nil }, "it is Wednesday everywhere")
        try expectEqual(rows.filter(\.isCurrentLocation).map(\.city.timeZoneIdentifier), ["Europe/London"])
    }
    t.run("WorldClock", "slots the current location in by its own time zone") {
        var tokyo = gregorian()
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let rows = rows(at: noonInLondon, in: tokyo)
        try expectEqual(rows.map(\.city.name),
                        ["San Francisco", "New York", "São Paulo", "London", "Berlin", "Singapore", here, "Sydney"])
        try expectEqual(rows[6].time, "21:00")
    }
    t.run("WorldClock", "shows the weekday where it is already tomorrow or still yesterday") {
        let late = rows(at: date(2026, 11, 18, hour: 21))
        try expectEqual(late.last!.city.name, "Sydney")
        try expectEqual(late.last!.time, "08:00")
        try expectEqual(late.last!.weekday, "Thu")
        try expectEqual(late.first!.weekday, nil)
        let early = rows(at: date(2026, 11, 18, hour: 2))
        try expectEqual(early.first!.weekday, "Tue", "San Francisco is still on Tuesday")
    }
    t.run("WorldClock", "shows the weekday against today, not the moment the slider moved to") {
        let shifted = rows(at: date(2026, 11, 19, hour: 2), today: date(2026, 11, 18, hour: 20))
        let current = shifted.first { $0.isCurrentLocation }!
        try expectEqual(current.time, "02:00")
        try expectEqual(current.weekday, "Thu", "the slider has moved here into tomorrow")
        try expectEqual(shifted.first!.weekday, nil, "San Francisco is still on Wednesday")
    }
    t.run("WorldClock", "orders cities in the same zone by name, and skips unknown zones") {
        let cities = [city("Manchester"), city("London"), City(name: "Atlantis", timeZoneIdentifier: "Sea/Atlantis")]
        try expectEqual(rows(cities, at: noonInLondon).map(\.city.name), [here, "London", "Manchester"])
    }
    t.run("WorldClock", "calls six in the morning until six in the evening daytime") {
        try expectEqual(rows(at: noonInLondon).map(\.isDaytime), [false, true, true, true, true, true, false, false])
        let london = TimeZone(identifier: "Europe/London")!
        let minute: TimeInterval = 60
        try expect(!clock().isDaytime(at: date(2026, 11, 18, hour: 6).addingTimeInterval(-minute), in: london))
        try expect(clock().isDaytime(at: date(2026, 11, 18, hour: 6), in: london))
        try expect(clock().isDaytime(at: date(2026, 11, 18, hour: 18).addingTimeInterval(-minute), in: london))
        try expect(!clock().isDaytime(at: date(2026, 11, 18, hour: 18), in: london))
    }
    t.run("WorldClock", "uses 12 hour time where the region does") {
        var american = gregorian()
        american.locale = Locale(identifier: "en_US")
        let row = rows([city("London")], at: noonInLondon, in: american)[1]
        try expect(row.time.hasPrefix("12:00") && row.time.hasSuffix("PM"), row.time)
    }

    // MARK: Moving through time

    t.run("WorldClockState", "moves the clocks in quarter hours, up to twelve hours either way") {
        var state = WorldClockState(cities: City.defaults)
        try expectEqual(state.shift, 0)
        try expect(!state.apply(.shiftTime(minutes: 97), catalogue: catalogue), "nothing to save")
        try expectEqual(state.shift, 90)
        state.apply(.shiftTime(minutes: -53), catalogue: catalogue)
        try expectEqual(state.shift, -60)
        state.apply(.shiftTime(minutes: 5000), catalogue: catalogue)
        try expectEqual(state.shift, 720)
        state.apply(.shiftTime(minutes: -5000), catalogue: catalogue)
        try expectEqual(state.shift, -720)
        try expect(!state.apply(.resetTime, catalogue: catalogue))
        try expectEqual(state.shift, 0)
    }
    t.run("TimeShiftLabel", "says now, or how far ahead or behind") {
        try expectEqual(TimeShiftLabel(shift: 0, now: "Now").text, "Now")
        try expectEqual(TimeShiftLabel(shift: 150, now: "Now").text, "+2:30")
        try expectEqual(TimeShiftLabel(shift: -105, now: "Now").text, "\u{2212}1:45")
        try expectEqual(TimeShiftLabel(shift: 720, now: "Now").text, "+12:00")
    }

    // MARK: ZoneCode and SharedTimes


    // MARK: Holidays

    t.run("HolidayRegion", "goes by country, or by state or nation in Australia and the UK") {
        try expectEqual(HolidayRegion(city: city("Tokyo"))?.code, "JP")
        try expectEqual(HolidayRegion(city: city("Perth"))?.code, "AU-WA")
        try expectEqual(HolidayRegion(city: city("Sydney"))?.code, "AU-NSW")
        try expectEqual(HolidayRegion(city: city("Canberra"))?.code, "AU-ACT", "Canberra keeps Sydney's time, not its holidays")
        try expectEqual(HolidayRegion(city: city("London"))?.code, "GB-ENG")
        try expectEqual(HolidayRegion(city: city("Edinburgh"))?.code, "GB-SCT")
        try expectEqual(HolidayRegion(city: city("Cardiff"))?.code, "GB-WLS")
        try expect(HolidayRegion(city: City(name: "UTC", timeZoneIdentifier: "UTC")) == nil)
    }
    t.run("HolidayBook", "reads a region's holidays, in the app's language where it can") {
        let book = HolidayBook(language: "de", regions: ["XX": "20261225:0,20261226:1", "XX|de": "20261225:2"],
                               names: ["Christmas Day", "Boxing Day", "Weihnachten"])
        let christmas = Day(year: 2026, month: 12, day: 25)
        try expectEqual(book.holidays(in: HolidayRegion(code: "XX")), [christmas: "Weihnachten"])
        try expectEqual(book.holidays(in: HolidayRegion(code: "XX")), [christmas: "Weihnachten"], "read once, kept")
        let english = HolidayBook(language: "nl", regions: ["XX": "20261225:0,20261226:1"],
                                  names: ["Christmas Day", "Boxing Day"])
        try expectEqual(english.holidays(in: HolidayRegion(code: "XX")),
                        [christmas: "Christmas Day", Day(year: 2026, month: 12, day: 26): "Boxing Day"],
                        "English where the language is missing")
        try expectEqual(english.holidays(in: HolidayRegion(code: "YY")), [:])
    }
    t.run("HolidayBook", "knows real holidays from the generated table") {
        let english = HolidayBook(language: "en")
        try expectEqual(english.holidays(in: HolidayRegion(code: "GB-ENG"))[Day(year: 2026, month: 8, day: 31)],
                        "Late Summer Bank Holiday")
        try expectEqual(english.holidays(in: HolidayRegion(code: "GB-SCT"))[Day(year: 2026, month: 8, day: 31)], nil,
                        "Scotland's summer bank holiday is earlier")
        try expectEqual(english.holidays(in: HolidayRegion(code: "AU-WA"))[Day(year: 2026, month: 6, day: 1)],
                        "Western Australia Day")
        try expectEqual(HolidayBook(language: "de").holidays(in: HolidayRegion(code: "DE"))[Day(year: 2030, month: 10, day: 3)],
                        "Tag der Deutschen Einheit")
    }
    t.run("WorldClock", "gives each city its zone's letters and its holiday, on its own date") {
        let christmas = Day(year: 2026, month: 12, day: 25)
        let boxingDay = Day(year: 2026, month: 12, day: 26)
        let holidays = FakeHolidays([HolidayRegion(code: "GB-ENG"): [christmas: "Christmas Day"],
                                     HolidayRegion(code: "AU-NSW"): [christmas: "Christmas Day", boxingDay: "Boxing Day"]])
        let clock = WorldClock(calendar: gregorian(), currentLocationName: here, holidays: holidays)
        let moment = date(2026, 12, 25, hour: 15)
        let rows = clock.rows(for: [city("Sydney"), city("Dubai"), City(name: "Nowhere", timeZoneIdentifier: "UTC")],
                              at: moment, today: moment)
        let byName = Dictionary(uniqueKeysWithValues: rows.map { ($0.city.name, $0) })
        try expectEqual(byName[here]?.holiday, "Christmas Day")
        try expectEqual(byName[here]?.zoneCode, "GMT")
        try expectEqual(byName["Sydney"]?.holiday, "Boxing Day", "it is already the 26th in Sydney")
        try expectEqual(byName["Sydney"]?.zoneCode, "AEDT")
        try expectEqual(byName["Dubai"]?.holiday, nil)
        try expectEqual(byName["Dubai"]?.zoneCode, "GMT+4")
        try expectEqual(byName["Nowhere"]?.holiday, nil, "no country, no holidays")
    }
    t.run("ZoneCode", "follows the time of year and falls back to the offset from GMT") {
        let code = ZoneCode()
        func zone(_ id: String) -> TimeZone { TimeZone(identifier: id)! }
        try expectEqual(code.code(for: zone("Europe/London"), at: date(2026, 1, 15)), "GMT")
        try expectEqual(code.code(for: zone("Europe/London"), at: date(2026, 7, 15)), "BST")
        try expectEqual(code.code(for: zone("America/New_York"), at: date(2026, 1, 15)), "EST")
        try expectEqual(code.code(for: zone("Australia/Sydney"), at: date(2026, 1, 15)), "AEDT")
        try expectEqual(code.code(for: zone("Asia/Tokyo"), at: date(2026, 7, 15)), "JST")
        try expectEqual(code.code(for: zone("Asia/Dubai"), at: date(2026, 7, 15)), "GMT+4")
        try expectEqual(code.code(for: zone("Asia/Kathmandu"), at: date(2026, 7, 15)), "GMT+5:45")
        try expectEqual(code.code(for: zone("Etc/GMT+3"), at: date(2026, 7, 15)), "GMT-3", "a zone not in the table")
        try expectEqual(code.code(for: zone("UTC"), at: date(2026, 7, 15)), "GMT")
        try expectEqual(ZoneCode.offsetCode(-9000), "GMT-2:30")
        try expectEqual(code.code(for: zone("Etc/GMT-4"), at: date(2026, 7, 15)), "GMT+4")
    }
    t.run("SharedTimes", "writes every clock in 24 hour time with its zone code, the user's place once") {
        let calendar = gregorian()
        let clock = WorldClock(calendar: calendar, currentLocationName: "Current location", holidays: FakeHolidays())
        let moment = date(2026, 11, 18, hour: 12)
        let rows = clock.rows(for: City.defaults, at: moment, today: moment)
        try expectEqual(SharedTimes(calendar: calendar, fallbackName: "Here").text(for: rows, at: moment),
                        "San Francisco 04:00 PST · New York 07:00 EST · São Paulo 09:00 GMT-3 · London 12:00 GMT"
                            + " · Berlin 13:00 CET · Singapore 20:00 GMT+8 · Sydney 23:00 AEDT")
    }
    t.run("SharedTimes", "puts the date first when there is one") {
        let calendar = gregorian()
        let clock = WorldClock(calendar: calendar, currentLocationName: "Current location", holidays: FakeHolidays())
        let moment = date(2026, 3, 20)
        let rows = clock.rows(for: [city("New York")], at: moment, today: moment)
        try expectEqual(SharedTimes(calendar: calendar, fallbackName: "Here").text(for: rows, at: moment, date: "Fri 20 March"),
                        "Fri 20 March: New York 08:00 EDT · London 12:00 GMT")
    }
    t.run("SharedTimes", "gives the weekday where it is another day, at the moment the slider shows") {
        let calendar = gregorian()
        let clock = WorldClock(calendar: calendar, currentLocationName: "Current location", holidays: FakeHolidays())
        let now = date(2026, 11, 18, hour: 12)
        let moment = now.addingTimeInterval(11 * 3600)
        let cities = [city("Tokyo"), city("New York")]
        let rows = clock.rows(for: cities, at: moment, today: now)
        try expectEqual(SharedTimes(calendar: calendar, fallbackName: "Here").text(for: rows, at: moment),
                        "New York 18:00 EST · London 23:00 GMT · Tokyo 08:00 JST (Thu)")
    }
    t.run("SharedTimes", "names a place that is not a city by the fallback, and skips a zone that is gone") {
        var calendar = gregorian()
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let moment = date(2026, 11, 18, hour: 12)
        let rows = [WorldClockRow(city: City(name: "UTC", timeZoneIdentifier: "UTC"), time: "", isDaytime: true,
                                  weekday: nil, isCurrentLocation: true),
                    WorldClockRow(city: City(name: "Nowhere", timeZoneIdentifier: "Not/AZone"), time: "",
                                  isDaytime: true, weekday: nil)]
        try expectEqual(SharedTimes(calendar: calendar, fallbackName: "Here").text(for: rows, at: moment),
                        "Here 12:00 GMT")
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
        spinRunLoop(until: { ticks >= 2 })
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
        controller.rows.map(\.city.name)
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
        try expectEqual(controller.field.placeholderString, "Bis zu 7 Städte", "seven cities fill the clock")
        try expect(!controller.field.isEnabled)
        try expectEqual(names(controller),
                        ["San Francisco", "New York", "São Paulo", "Aktueller Ort", "London", "Berlin", "Singapore", "Sydney"])
        try expectEqual(rowViews(controller).first!.nameLabel.stringValue, "🇺🇸 San Francisco", "a flag before each city")
        try expectEqual(rowViews(controller).first!.zoneCodeLabel?.stringValue, "(PST)", "and its zone's letters after")
        try expectEqual(rowViews(controller)[3].nameLabel.stringValue, "🇬🇧 Aktueller Ort")
        try expect(rowViews(controller)[3].zoneCodeLabel == nil, "the current location has no room for letters")
        try expectEqual(rowViews(controller)[4].zoneCodeLabel?.stringValue, "(GMT)")
        try expectEqual(rowViews(controller)[2].zoneCodeLabel?.stringValue, "(GMT-3)", "São Paulo has no letters")
        try expectEqual(rowViews(controller)[3].nameLabel.font, WorldClockStyle.currentLocationFont, "the current location is bold")
        try expectEqual(rowViews(controller)[3].timeLabel.font, WorldClockStyle.currentLocationTimeFont)
        try expectEqual(rowViews(controller)[4].nameLabel.font, WorldClockStyle.cityFont)
        try expectEqual(rowViews(controller).first!.timeLabel.stringValue, "04:00")
        try expectEqual(rowViews(controller).map { $0.periodIcon.toolTip! },
                        ["Nacht", "Tag", "Tag", "Tag", "Tag", "Tag", "Nacht", "Nacht"])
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
    t.run("WorldClockViewController", "shows the holidays of the day picked") {
        let christmas = Day(year: 2026, month: 12, day: 25)
        let holidays = FakeHolidays([HolidayRegion(code: "GB-ENG"): [christmas: "Christmas Day"]])
        let (controller, _, _) = makeWorldClock(date(2026, 11, 18, hour: 12), holidays: holidays)
        _ = controller.view
        @MainActor func london() -> WorldClockRowView { rowViews(controller).first { $0.nameLabel.stringValue.hasSuffix(" London") }! }
        try expect(london().holidayLabel == nil)
        controller.show(day: christmas)
        try expectEqual(london().holidayLabel?.stringValue, "Christmas Day")
    }
    t.run("WorldClockViewController", "shows the times on the day picked, with its date at the top") {
        let pasteboard = FakePasteboard()
        let (controller, _, _) = makeWorldClock(date(2026, 11, 18, hour: 12), pasteboard: pasteboard)
        _ = controller.view
        try expectEqual(controller.dateLabel.stringValue, "Wed 18 November")
        try expectEqual(controller.dateLabel.textColor, Palette.header, "quiet on today")
        func row(_ name: String) -> WorldClockRow { controller.rows.first { $0.city.name == name }! }
        try expectEqual(row("New York").time, "07:00")
        // New York has moved its clocks by 20 March, London not until the 29th.
        controller.show(day: Day(year: 2026, month: 3, day: 20))
        try expectEqual(controller.dateLabel.stringValue, "Fri 20 March")
        try expectEqual(controller.dateLabel.textColor, Palette.today, "another day stands out")
        try expectEqual(row("New York").time, "08:00")
        try expectEqual(row("New York").zoneCode, "EDT")
        try expectEqual(row(controller.rows.first { $0.isCurrentLocation }!.city.name).time, "12:00", "same time of day here")
        try expectEqual(row("Sydney").weekday, nil, "weekdays go by the day picked, not today")
        controller.copyClicked()
        try expect(pasteboard.string!.hasPrefix("Fri 20 March: San Francisco 05:00 PDT · "), pasteboard.string!)
        controller.timeShift.slider.integerValue = 720
        controller.sliderMoved()
        try expectEqual(controller.dateLabel.stringValue, "Sat 21 March", "the slider can cross midnight")
        controller.show(day: Day(year: 2026, month: 11, day: 18))
        controller.nowClicked()
        try expectEqual(row("New York").time, "07:00", "back on today, back to now")
        controller.copyClicked()
        try expect(pasteboard.string!.hasPrefix("San Francisco"), "no date on today")
    }
    t.run("WorldClockViewController", "picks the menu bar's city with a radio button, the current location at first") {
        let menuBarStore = FakeMenuBarCityStore()
        let keeper = MenuBarCityKeeper(store: menuBarStore)
        let (controller, _, _) = makeWorldClock(strings: .german, menuBarCity: keeper)
        _ = controller.view
        @MainActor func chosen() -> [String] {
            rowViews(controller).filter { $0.chooseButton.state == .on }.map { controller.rows[$0.chooseButton.tag].city.name }
        }
        try expectEqual(chosen(), ["Aktueller Ort"])
        let sydney = City.defaults[0]
        let sydneyRow = rowViews(controller)[names(controller).firstIndex(of: "Sydney")!]
        try expectEqual(sydneyRow.chooseButton.toolTip, "In der Menüleiste zeigen")
        try expectEqual(sydneyRow.chooseButton.accessibilityLabel(), "In der Menüleiste zeigen: Sydney")
        sydneyRow.chooseButton.performClick(nil)
        try expectEqual(keeper.city, sydney)
        try expectEqual(menuBarStore.saved, sydney)
        try expectEqual(chosen(), ["Sydney"])
        rowViews(controller)[3].chooseButton.performClick(nil)
        try expectEqual(keeper.city, nil)
        try expectEqual(chosen(), ["Aktueller Ort"])
    }
    t.run("WorldClockViewController", "gives the menu bar back to the current location when its city goes") {
        let keeper = MenuBarCityKeeper(store: FakeMenuBarCityStore(City.defaults[3]))
        let (controller, _, _) = makeWorldClock(menuBarCity: keeper)
        _ = controller.view
        controller.cogClicked()
        rowViews(controller)[0].removeButton!.performClick(nil)
        try expectEqual(keeper.city, City.defaults[3], "another city going leaves it")
        let london = names(controller).firstIndex(of: "London")!
        rowViews(controller)[london].removeButton!.performClick(nil)
        try expectEqual(keeper.city, nil)
    }
    t.run("WorldClockViewController", "forgets a menu bar city that is no longer on the clock") {
        let paris = City(name: "Paris", timeZoneIdentifier: "Europe/Paris")
        let keeper = MenuBarCityKeeper(store: FakeMenuBarCityStore(paris))
        let (controller, _, _) = makeWorldClock(menuBarCity: keeper)
        _ = controller.view
        try expectEqual(keeper.city, nil)
        let kept = MenuBarCityKeeper(store: FakeMenuBarCityStore(City.defaults[3]))
        let (other, _, _) = makeWorldClock(menuBarCity: kept)
        _ = other.view
        try expectEqual(kept.city, City.defaults[3])
    }

    // MARK: MenuBarCityKeeper, DefaultsMenuBarCityStore

    t.run("MenuBarCityKeeper", "loads the saved city, and saves and tells of every choice") {
        let store = FakeMenuBarCityStore(City.defaults[3])
        let keeper = MenuBarCityKeeper(store: store)
        try expectEqual(keeper.city, City.defaults[3])
        var told = 0
        keeper.addObserver { told += 1 }
        keeper.choose(nil)
        try expectEqual(keeper.city, nil)
        try expectEqual(store.saveCount, 1)
        try expectEqual(told, 1)
    }
    t.run("DefaultsMenuBarCityStore", "saves, forgets and loads the city, and shrugs off junk") {
        let settings = FakeDataSettings()
        let store = DefaultsMenuBarCityStore(settings: settings)
        try expectEqual(store.load(), nil)
        store.save(City.defaults[3])
        try expectEqual(store.load(), City.defaults[3])
        store.save(nil)
        try expectEqual(store.load(), nil)
        settings.values[DefaultsMenuBarCityStore.key] = Data("junk".utf8)
        try expectEqual(store.load(), nil)
    }

    t.run("WorldClockViewController", "loads the saved cities") {
        let (controller, _, _) = makeWorldClock(store: FakeCityStore([City.defaults[3]]))
        _ = controller.view
        try expectEqual(names(controller), ["Current location", "London"])
    }
    t.run("WorldClockViewController", "the cog shows the add field and remove buttons, and Escape puts them away") {
        let (controller, _, _) = makeWorldClock(store: FakeCityStore(citiesWithRoom))
        let window = hostWindow(for: controller.view, size: NSSize(width: 230, height: 400))
        var finished = 0
        controller.onFinishEditing = { finished += 1 }
        controller.cogButton.performClick(nil)
        try expect(controller.state.isEditing)
        try expect(!controller.field.isHidden)
        try expect(window.firstResponder === controller.field.currentEditor())
        let remove = rowViews(controller).first!.removeButton!
        try expectEqual(controller.field.placeholderString, "Add a city")
        try expect(controller.field.isEnabled)
        try expectEqual(remove.toolTip, "Remove New York")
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
        try expect(rowViews(controller)[3].removeButton == nil, "the current location cannot be removed")
        try expect(rowViews(controller)[3].arrangedSubviews[1] === rowViews(controller)[3].removeGap,
                   "but keeps in line with the cities")
        try expectEqual(rowViews(controller)[4].removeGap, nil)
        rowViews(controller)[4].removeButton!.performClick(nil)
        try expect(!names(controller).contains("London"))
        try expectEqual(store.saved?.count, 6)
        try expectEqual(store.saved?.contains(City.defaults[3]), false)
        try expectEqual(store.saveCount, 1)
    }
    t.run("WorldClockViewController", "suggests as you type, moves with the arrows, and adds on Return") {
        let store = FakeCityStore(citiesWithRoom)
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
        try expect(controller.suggestionsStack.isHidden, "an empty list takes no room")
        try expectEqual(store.saved?.count, WorldClockState.cityLimit)
        try expect(!command(controller, #selector(NSResponder.insertTab(_:))), "other keys carry on as normal")
    }
    t.run("WorldClockViewController", "adds a suggestion when it is clicked") {
        let (controller, _, _) = makeWorldClock(date(2026, 11, 18, hour: 12), store: FakeCityStore(citiesWithRoom))
        _ = controller.view
        controller.cogClicked()
        type("Tokyo", into: controller)
        let suggestion = suggestions(controller)[0]
        try expectEqual(suggestion.timeLabel.stringValue, "21:00")
        try expectEqual(suggestion.nameLabel.stringValue, "🇯🇵 Tokyo, Japan", "suggestions name the flag and country")
        try expectEqual(suggestion.periodIcon.toolTip, "Night-time")
        try expectEqual(suggestion.periodIcon.contentTintColor, Palette.textColor(.today), "white on the highlight")
        suggestion.mouseDown(with: mouseEvent(.leftMouseDown))
        try expect(names(controller).contains("Tokyo"))
    }
    t.run("WorldClockViewController", "the slider moves every clock, and the button brings them back to now") {
        let (controller, _, _) = makeWorldClock(date(2026, 11, 18, hour: 12))
        _ = controller.view
        let shift = controller.timeShift
        try expectEqual(shift.nowButton.title, "Now")
        try expect(!shift.nowButton.isEnabled)
        try expectEqual(shift.slider.toolTip, "Move the clocks forwards or back")
        try expectEqual(shift.slider.minValue, -720)
        try expectEqual(shift.slider.maxValue, 720)
        try expectEqual(shift.slider.numberOfTickMarks, 9)
        shift.slider.integerValue = 160
        shift.slider.sendAction(shift.slider.action, to: shift.slider.target)
        try expectEqual(controller.state.shift, 165)
        try expectEqual(shift.slider.integerValue, 165, "the slider snaps to the quarter hour")
        try expectEqual(shift.nowButton.title, "+2:45")
        try expect(shift.nowButton.isEnabled)
        try expectEqual(shift.nowButton.toolTip, "Now")
        try expectEqual(rowViews(controller)[3].timeLabel.stringValue, "14:45", "the current location moves too")
        try expectEqual(rowViews(controller).last!.timeLabel.stringValue, "01:45")
        try expectEqual(rowViews(controller).last!.weekdayLabel?.stringValue, "Thu")
        shift.nowButton.performClick(nil)
        try expectEqual(controller.state.shift, 0)
        try expectEqual(rowViews(controller)[3].timeLabel.stringValue, "12:00")
        try expectEqual(shift.nowButton.toolTip, nil)
    }
    t.run("WorldClockViewController", "suggestions show the time the slider moved to") {
        let (controller, _, _) = makeWorldClock(date(2026, 11, 18, hour: 12), store: FakeCityStore(citiesWithRoom))
        _ = controller.view
        controller.timeShift.slider.integerValue = -180
        controller.sliderMoved()
        controller.cogClicked()
        type("Tokyo", into: controller)
        try expectEqual(suggestions(controller)[0].timeLabel.stringValue, "18:00")
        try expectEqual(suggestions(controller)[0].periodIcon.toolTip, "Night-time")
    }
    t.run("WorldClockViewController", "keeps the slider still in the popover from one end to the other") {
        let clock = FakeClock(date(2026, 11, 18))
        let calendarController = CalendarViewController(clock: clock, calendar: gregorian(), strings: .english,
                                                            countdown: CountdownKeeper(store: FakeCountdownStore()),
                                                        holidays: FakeHolidays(),
                                                        menuBarCity: MenuBarCityKeeper(store: FakeMenuBarCityStore()))
        let (worldClock, _, _) = makeWorldClock(date(2026, 11, 18, hour: 12))
        let content = PopoverContentViewController(worldClock: worldClock, calendar: calendarController)
        let anchor = hostWindow(for: NSView(), size: NSSize(width: 50, height: 50))
        anchor.orderFront(nil)
        let popover = NSPopover()
        popover.contentViewController = content
        popover.show(relativeTo: anchor.contentView!.bounds, of: anchor.contentView!, preferredEdge: .minY)
        defer { popover.close(); anchor.close() }
        var positions: [CGFloat] = []
        for shift in [-720, 0, 705, 720] {
            worldClock.timeShift.slider.integerValue = shift
            worldClock.sliderMoved()
            spinRunLoop(0.2)
            positions.append(worldClock.timeShift.convert(worldClock.timeShift.bounds, to: nil).minY)
        }
        try expectEqual(Set(positions).count, 1, "slider row at \(positions)")
        worldClock.timeShift.slider.integerValue = 0
        worldClock.sliderMoved()
        spinRunLoop(0.2)
        let current = rowViews(worldClock).first { $0.nameLabel.stringValue.hasSuffix("Current location") }!
        try expect(current.nameLabel.frame.width >= current.nameLabel.intrinsicContentSize.width, "Current location fits")
    }
    t.run("TimeShiftView", "is never built from a nib") {
        try expect(TimeShiftView(coder: NSCoder()) == nil)
    }
    t.run("WorldClockViewController", "copies the times the clocks show, and ticks until they change") {
        let pasteboard = FakePasteboard()
        let (controller, _, ticker) = makeWorldClock(date(2026, 11, 18, hour: 12), pasteboard: pasteboard)
        _ = controller.view
        let copy = controller.timeShift.copyButton
        try expectEqual(copy.toolTip, "Copy the times to share")
        controller.timeShift.slider.integerValue = 60
        controller.sliderMoved()
        copy.performClick(nil)
        try expectEqual(pasteboard.clears, 1)
        try expect(pasteboard.string!.hasPrefix("San Francisco 05:00 PST · "), pasteboard.string!)
        try expect(pasteboard.string!.contains("London 13:00 GMT"))
        try expectEqual(copy.toolTip, "Copied")
        try expectEqual(copy.image?.accessibilityDescription, "Copied")
        ticker.tick?()
        try expectEqual(copy.toolTip, "Copy the times to share")
        try expectEqual(copy.image?.accessibilityDescription, "Copy the times to share")
    }
    t.run("WorldClockViewController", "puts editing away when the popover opens again") {
        let (controller, _, _) = makeWorldClock()
        _ = controller.view
        controller.cogClicked()
        type("Par", into: controller)
        controller.timeShift.slider.integerValue = 60
        controller.sliderMoved()
        controller.reset()
        try expectEqual(controller.state.shift, 0, "back to the real time")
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
    t.run("WorldClockRowView", "asks for enough width to show every city's name and zone in full, in every language") {
        func widest(_ texts: [String], font: NSFont) -> String {
            texts.max { ($0 as NSString).size(withAttributes: [.font: font]).width
                < ($1 as NSString).size(withAttributes: [.font: font]).width }!
        }
        let languages = AppStrings.byLanguage.keys.sorted()
        let weekday = widest(languages.flatMap { Locale(identifier: $0).calendar.shortStandaloneWeekdaySymbols },
                             font: WorldClockStyle.weekdayFont)
        let times = languages.flatMap { language -> [String] in
            ["hmm", "Hmm"].map { template in
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: language)
                formatter.setLocalizedDateFormatFromTemplate(template)
                return formatter.string(from: date(2026, 11, 18, hour: 22))
            }
        }
        let time = widest(times, font: WorldClockStyle.timeFont)
        let labeler = CityLabeler(locale: Locale(identifier: "en_GB"))
        func fits(_ row: WorldClockRow, name: String) -> Bool {
            let view = WorldClockRowView(row: row, name: name, periodLabel: "", removeLabel: "Remove", target: nil,
                                         removeAction: nil, tag: 0)
            view.frame = NSRect(x: 0, y: 0, width: view.fittingSize.width, height: WorldClockStyle.suggestionHeight)
            view.layoutSubtreeIfNeeded()
            return [view.nameLabel, view.zoneCodeLabel].compactMap { $0 }
                .allSatisfy { $0.frame.width >= $0.intrinsicContentSize.width }
        }
        let zoneCode = ZoneCode()
        var cut: [String] = []
        for city in CityCatalogue.standard(knownIdentifiers: TimeZone.knownTimeZoneIdentifiers, countryLocale: Locale(identifier: "en_GB")).cities {
            for moment in [date(2026, 1, 15), date(2026, 7, 15)] {
                let row = WorldClockRow(city: city, time: time, isDaytime: true, weekday: weekday,
                                        zoneCode: zoneCode.code(for: city.timeZone!, at: moment), holiday: "Holiday")
                if !fits(row, name: labeler.name(for: city)) {
                    cut.append("\(city.name) (\(row.zoneCode!))")
                }
            }
        }
        for language in languages {
            let strings = AppStrings.byLanguage[language]!
            let current = WorldClockRow(city: City.defaults[3], time: time, isDaytime: true, weekday: weekday,
                                        isCurrentLocation: true, holiday: "Holiday")
            if !fits(current, name: labeler.name(for: City(name: strings.currentLocation, timeZoneIdentifier: "Europe/London"))) {
                cut.append(strings.currentLocation)
            }
        }
        try expectEqual(cut, [], "cut short with \(weekday) and \(time)")
    }
    t.run("WorldClockRowView", "names a holiday under the city in a quieter red, cut short rather than widening") {
        let row = WorldClockRow(city: City.defaults[3], time: "12:00", isDaytime: true, weekday: nil,
                                zoneCode: "GMT", holiday: "Christmas Day")
        let view = WorldClockRowView(row: row, name: "London", periodLabel: "Daytime", removeLabel: nil, target: nil,
                                     removeAction: nil, tag: 0)
        try expectEqual(view.holidayLabel?.stringValue, "Christmas Day")
        try expectEqual(view.holidayLabel?.toolTip, "Christmas Day")
        try expectEqual(view.holidayLabel?.textColor, Palette.holidayName)
        let group = view.arrangedSubviews[1] as! NSStackView
        let line = group.arrangedSubviews[0] as! NSStackView
        try expect(line.arrangedSubviews == [view.nameLabel, view.zoneCodeLabel!])
        try expect(group.arrangedSubviews[1] === view.holidayLabel)
        let long = WorldClockRow(city: City.defaults[3], time: "12:00", isDaytime: true, weekday: nil, zoneCode: "GMT",
                                 holiday: String(repeating: "Holiday ", count: 20))
        let longView = WorldClockRowView(row: long, name: "London", periodLabel: "Daytime", removeLabel: nil,
                                         target: nil, removeAction: nil, tag: 0)
        try expectEqual(longView.fittingSize.width, view.fittingSize.width, "a long holiday does not widen the row")
        let plain = WorldClockRowView(row: WorldClockRow(city: City.defaults[3], time: "12:00", isDaytime: true, weekday: nil),
                                      name: "London", periodLabel: "Daytime", removeLabel: nil, target: nil,
                                      removeAction: nil, tag: 0)
        try expect(plain.holidayLabel == nil && plain.zoneCodeLabel == nil)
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

    t.run("PopoverContentViewController", "keeps its narrow width until a city needs more, then widens with room to spare") {
        let clock = FakeClock(date(2026, 11, 18))
        let calendarController = CalendarViewController(clock: clock, calendar: gregorian(), strings: .english,
                                                        countdown: CountdownKeeper(store: FakeCountdownStore()),
                                                        holidays: FakeHolidays(),
                                                        menuBarCity: MenuBarCityKeeper(store: FakeMenuBarCityStore()))
        let (worldClock, _, _) = makeWorldClock(date(2026, 11, 18, hour: 12), store: FakeCityStore(citiesWithRoom))
        let content = PopoverContentViewController(worldClock: worldClock, calendar: calendarController)
        let window = hostWindow(for: content.view, size: NSSize(width: 400, height: 600))
        defer { window.close() }
        let minimum = CalendarViewController.minimumWidth
        try expectEqual(content.preferredContentSize.width, minimum)
        try expectEqual(calendarController.grid.geometry, .standard)

        worldClock.cogClicked()
        type("Washington", into: worldClock)
        _ = command(worldClock, #selector(NSResponder.insertNewline(_:)))
        worldClock.cogClicked()
        let wide = content.preferredContentSize.width
        try expect(wide > minimum, "widened to \(wide)")
        try expectEqual(wide, worldClock.neededWidth + PopoverContentViewController.widthPadding)
        try expectEqual(calendarController.grid.geometry.size.width, wide - 2 * CalendarViewController.horizontalInset)

        worldClock.timeShift.slider.integerValue = 720
        worldClock.sliderMoved()
        let wider = content.preferredContentSize.width
        try expect(wider > wide, "a weekday needs more: \(wider)")
        worldClock.timeShift.slider.integerValue = 0
        worldClock.sliderMoved()
        try expectEqual(content.preferredContentSize.width, wider, "no shrinking under the slider")
        window.setContentSize(content.preferredContentSize)
        content.view.layoutSubtreeIfNeeded()
        let washington = rowViews(worldClock).first { $0.nameLabel.stringValue.hasSuffix("Washington, D.C.") }!
        try expect(washington.nameLabel.frame.width >= washington.nameLabel.intrinsicContentSize.width, "Washington fits")

        worldClock.reset()
        try expectEqual(content.preferredContentSize.width, wide, "opening again fits the rows afresh")
        worldClock.cogClicked()
        rowViews(worldClock).first { $0.nameLabel.stringValue.hasSuffix("Washington, D.C.") }!.removeButton!.performClick(nil)
        worldClock.cogClicked()
        try expectEqual(content.preferredContentSize.width, minimum, "back to narrow without it")
        try expectEqual(calendarController.grid.geometry, .standard)
    }
    t.run("PopoverContentViewController", "stacks the world clock over the calendar") {
        try expect(PopoverContentViewController(coder: NSCoder()) == nil)
        let clock = FakeClock(date(2026, 11, 18))
        let calendarController = CalendarViewController(clock: clock, calendar: gregorian(), strings: .english,
                                                            countdown: CountdownKeeper(store: FakeCountdownStore()),
                                                        holidays: FakeHolidays(),
                                                        menuBarCity: MenuBarCityKeeper(store: FakeMenuBarCityStore()))
        let (worldClock, worldTime, _) = makeWorldClock(store: FakeCityStore(citiesWithRoom))
        let content = PopoverContentViewController(worldClock: worldClock, calendar: calendarController)
        let window = hostWindow(for: content.view, size: NSSize(width: 230, height: 500))
        let stack = content.view as! NSStackView
        try expect(stack.arrangedSubviews == [worldClock.view, content.separator, calendarController.view])
        try expect(content.children == [worldClock, calendarController])

        worldClock.cogClicked()
        try expect(window.firstResponder === worldClock.field.currentEditor())
        worldClock.cogClicked()
        try expect(window.firstResponder === calendarController.grid, "focus goes back to the calendar")
        try expectEqual(worldClock.shownDay, Day(year: 2026, month: 11, day: 18), "the calendar's first day reaches the clock")

        clock.current = date(2026, 12, 1)
        worldTime.current = date(2026, 12, 1, hour: 21)
        content.refreshToday()
        try expectEqual(calendarController.state.today, Day(year: 2026, month: 12, day: 1))
        try expectEqual(worldClock.rows.last!.weekday, "Wed")
        calendarController.gridView(calendarController.grid, didRequest: .select(Day(year: 2027, month: 7, day: 1)))
        try expectEqual(worldClock.shownDay, Day(year: 2027, month: 7, day: 1), "and every day picked after it")
    }
}

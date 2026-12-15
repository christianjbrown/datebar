import CalendarCore
import Foundation

@MainActor
func rangeTests() {
    let t = TestRun.shared
    let calendar = gregorian()
    func day(_ year: Int, _ month: Int, _ day: Int) -> Day { Day(year: year, month: month, day: day) }
    let today = day(2026, 11, 18)

    // MARK: Day ordering and DayRange

    t.run("Day", "orders by year, then month, then day") {
        try expect(day(2025, 12, 31) < day(2026, 1, 1))
        try expect(day(2026, 1, 31) < day(2026, 2, 1))
        try expect(day(2026, 2, 1) < day(2026, 2, 2))
        try expect(!(day(2026, 2, 2) < day(2026, 2, 2)))
    }
    t.run("DayRange", "runs from the earlier day to the later, whichever came first") {
        let range = DayRange(day(2026, 12, 4), day(2026, 11, 18))
        try expectEqual(range.start, day(2026, 11, 18))
        try expectEqual(range.end, day(2026, 12, 4))
        try expectEqual(range, DayRange(day(2026, 11, 18), day(2026, 12, 4)))
    }
    t.run("DayRange", "contains both ends and everything between") {
        let range = DayRange(day(2026, 11, 18), day(2026, 12, 4))
        try expect(range.contains(day(2026, 11, 18)))
        try expect(range.contains(day(2026, 11, 30)))
        try expect(range.contains(day(2026, 12, 4)))
        try expect(!range.contains(day(2026, 11, 17)))
        try expect(!range.contains(day(2026, 12, 5)))
        try expect(range.isEndpoint(day(2026, 11, 18)) && range.isEndpoint(day(2026, 12, 4)))
        try expect(!range.isEndpoint(day(2026, 11, 19)))
    }

    // MARK: DayCount

    func count(_ a: Day, _ b: Day, in calendar: Calendar = gregorian()) -> DayCount {
        DayCount(range: DayRange(a, b), calendar: calendar)
    }
    t.run("DayCount", "counts one day for a single date, a weekday only on a weekday") {
        try expectEqual(count(day(2026, 11, 18), day(2026, 11, 18)), DayCount(days: 1, weekdays: 1))
        try expectEqual(count(day(2026, 11, 21), day(2026, 11, 21)), DayCount(days: 1, weekdays: 0))
    }
    t.run("DayCount", "counts one night fewer than days") {
        try expectEqual(count(day(2026, 11, 18), day(2026, 11, 18)).nights, 0)
        try expectEqual(count(day(2026, 11, 18), day(2026, 11, 27)).nights, 9)
        try expectEqual(count(day(2026, 11, 18), day(2026, 11, 19)).nights, 1)
    }
    t.run("DayCount", "includes both ends") {
        try expectEqual(count(day(2026, 11, 16), day(2026, 11, 22)), DayCount(days: 7, weekdays: 5))
        try expectEqual(count(day(2026, 11, 18), day(2026, 12, 4)), DayCount(days: 17, weekdays: 13))
    }
    t.run("DayCount", "counts a whole year without walking every day wrong") {
        try expectEqual(count(day(2026, 1, 1), day(2026, 12, 31)), DayCount(days: 365, weekdays: 261))
        try expectEqual(count(day(2028, 1, 1), day(2028, 12, 31)), DayCount(days: 366, weekdays: 260))
    }
    t.run("DayCount", "is not thrown by the clocks changing") {
        try expectEqual(count(day(2026, 3, 27), day(2026, 3, 30)), DayCount(days: 4, weekdays: 2))
        try expectEqual(count(day(2026, 10, 23), day(2026, 10, 26)), DayCount(days: 4, weekdays: 2))
    }
    t.run("DayCount", "takes the weekend from the region") {
        var israel = gregorian()
        israel.locale = Locale(identifier: "he_IL")
        try expectEqual(count(day(2026, 11, 21), day(2026, 11, 22)).weekdays, 0, "Saturday and Sunday in the UK")
        try expectEqual(count(day(2026, 11, 21), day(2026, 11, 22), in: israel).weekdays, 1, "Sunday is a working day")
    }

    // MARK: CalendarState ranges

    t.run("CalendarState", "starts a range on the first click and ends it on the second") {
        var state = CalendarState(today: today)
        try expectEqual(state.rangeStart, nil)
        try expectEqual(state.range, nil)
        state.apply(.select(day(2026, 12, 4)), calendar: calendar)
        try expectEqual(state.rangeStart, day(2026, 12, 4))
        try expectEqual(state.range, nil)
        state.apply(.select(day(2026, 11, 18)), calendar: calendar)
        try expectEqual(state.rangeStart, nil)
        try expectEqual(state.range, DayRange(day(2026, 11, 18), day(2026, 12, 4)))
        try expectEqual(state.selected, day(2026, 11, 18))
    }
    t.run("CalendarState", "starts again on a third click") {
        var state = CalendarState(today: today)
        state.apply(.select(day(2026, 11, 2)), calendar: calendar)
        state.apply(.select(day(2026, 11, 6)), calendar: calendar)
        state.apply(.select(day(2026, 11, 20)), calendar: calendar)
        try expectEqual(state.range, nil)
        try expectEqual(state.rangeStart, day(2026, 11, 20))
    }
    t.run("CalendarState", "lets go of the range when the arrow keys move the selection") {
        var state = CalendarState(today: today)
        state.apply(.select(day(2026, 11, 2)), calendar: calendar)
        state.apply(.moveSelection(days: 1), calendar: calendar)
        try expectEqual(state.rangeStart, nil)
        state.apply(.select(day(2026, 11, 2)), calendar: calendar)
        state.apply(.select(day(2026, 11, 6)), calendar: calendar)
        state.apply(.moveSelection(days: 1), calendar: calendar)
        try expectEqual(state.range, nil)
        try expectEqual(state.selected, day(2026, 11, 7))
    }
    t.run("CalendarPage", "carries the range into the days page") {
        var state = CalendarState(today: today)
        state.apply(.select(day(2026, 11, 2)), calendar: calendar)
        state.apply(.select(day(2026, 11, 6)), calendar: calendar)
        guard case .days(_, _, _, let range) = CalendarPage(state: state, calendar: calendar) else {
            throw TestFailure(description: "not days")
        }
        try expectEqual(range, DayRange(day(2026, 11, 2), day(2026, 11, 6)))
    }

    // MARK: CellStyle ranges

    t.run("CellStyle", "shades the range, outlines both ends, and keeps today filled") {
        let month = Month(year: 2026, month: 11)
        let range = DayRange(day(2026, 11, 16), day(2026, 11, 20))
        let end = day(2026, 11, 20)
        func style(_ d: Day, hovered: Day? = nil) -> CellStyle {
            CellStyle(day: d, month: month, today: today, selected: end, range: range, hovered: hovered)
        }
        try expectEqual(style(day(2026, 11, 17)).background, .range)
        try expect(!style(day(2026, 11, 17)).outlined)
        try expectEqual(style(day(2026, 11, 17), hovered: day(2026, 11, 17)).background, .range, "the range shows through hover")
        try expect(style(day(2026, 11, 16)).outlined, "start is outlined")
        try expect(style(day(2026, 11, 20)).outlined, "end is outlined")
        try expectEqual(style(today).background, .today)
        try expectEqual(style(day(2026, 11, 21)).background, .none)
    }

    // MARK: RangeSummary and plurals

    t.run("PluralNoun", "uses the singular only for one, and groups digits for the locale") {
        let noun = PluralNoun(one: "day", other: "days")
        try expectEqual(noun.counted(1, locale: Locale(identifier: "en_GB")), "1 day")
        try expectEqual(noun.counted(2, locale: Locale(identifier: "en_GB")), "2 days")
        try expectEqual(noun.counted(1234, locale: Locale(identifier: "en_GB")), "1,234 days")
        try expectEqual(noun.counted(1234, locale: Locale(identifier: "de_DE")), "1.234 days")
        try expect(noun.counted(3, locale: nil).hasSuffix("3 days"), "no locale means the user's own")
    }
    t.run("RangeSummary", "hints, then prompts for the end date, then counts") {
        var state = CalendarState(today: today)
        try expectEqual(RangeSummary(state: state, strings: .english, calendar: calendar),
                        RangeSummary(text: "Click two dates to count days", isCount: false))
        state.apply(.select(day(2026, 11, 18)), calendar: calendar)
        try expectEqual(RangeSummary(state: state, strings: .english, calendar: calendar),
                        RangeSummary(text: "Now click the end date", isCount: false))
        state.apply(.select(day(2026, 11, 18)), calendar: calendar)
        try expectEqual(RangeSummary(state: state, strings: .english, calendar: calendar),
                        RangeSummary(text: counts("1 day · 0 nights · 1 weekday"), isCount: true))
    }
    t.run("DayCount", "takes holidays on weekdays in the range off the work days") {
        let holidays: Set<Day> = [day(2026, 12, 25), day(2026, 12, 26), day(2026, 12, 28), day(2027, 1, 1),
                                  day(2027, 1, 4)]
        let count = DayCount(range: DayRange(day(2026, 12, 21), day(2027, 1, 1)), calendar: calendar, holidays: holidays)
        try expectEqual(count, DayCount(days: 12, weekdays: 10, workDays: 7), "a Saturday or a day outside is no change")
        try expect(count.hasHolidays)
        try expect(!DayCount(days: 7, weekdays: 5).hasHolidays)
        var state = CalendarState(today: today)
        state.apply(.select(day(2026, 12, 21)), calendar: calendar)
        state.apply(.select(day(2027, 1, 1)), calendar: calendar)
        try expectEqual(RangeSummary(state: state, strings: .english, calendar: calendar, holidays: holidays).text,
                        counts("12 days · 11 nights · 10 weekdays · 7 work days"))
        try expectEqual(RangeSummary(state: state, strings: .english, calendar: calendar).text,
                        counts("12 days · 11 nights · 10 weekdays"))
    }
    t.run("RangeSummary", "speaks the user's language") {
        var german = gregorian()
        german.locale = Locale(identifier: "de_DE")
        var state = CalendarState(today: today)
        state.apply(.select(day(2026, 11, 16)), calendar: german)
        state.apply(.select(day(2026, 11, 22)), calendar: german)
        try expectEqual(RangeSummary(state: state, strings: .german, calendar: german).text, counts("7 Tage · 6 Nächte · 5 Wochentage"))
        var noLocale = gregorian()
        noLocale.locale = nil
        try expect(RangeSummary(state: state, strings: .danish, calendar: noLocale).text.hasSuffix(counts("5 hverdage")))
    }
}

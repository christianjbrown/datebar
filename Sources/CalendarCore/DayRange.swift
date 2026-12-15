import Foundation

/// The days between two clicked dates, both ends included, whichever was clicked first.
public struct DayRange: Equatable {
    public let start: Day
    public let end: Day

    public init(_ first: Day, _ second: Day) {
        start = min(first, second)
        end = max(first, second)
    }

    public func contains(_ day: Day) -> Bool {
        start <= day && day <= end
    }

    public func isEndpoint(_ day: Day) -> Bool {
        day == start || day == end
    }
}

/// How many days a range covers, the nights between them, how many of the days are weekdays,
/// and how many of those are work days, not public holidays. Which days are the weekend comes
/// from the calendar's region.
public struct DayCount: Equatable {
    public static let daysPerWeek = 7

    public let days: Int
    public let weekdays: Int
    public let workDays: Int

    /// One fewer than the days: a stay from the first date to the last.
    public var nights: Int {
        days - 1
    }

    /// True when a public holiday falls on one of the weekdays.
    public var hasHolidays: Bool {
        workDays != weekdays
    }

    /// With no holidays, every weekday is a work day.
    public init(days: Int, weekdays: Int) {
        self.init(days: days, weekdays: weekdays, workDays: weekdays)
    }

    public init(days: Int, weekdays: Int, workDays: Int) {
        self.days = days
        self.weekdays = weekdays
        self.workDays = workDays
    }

    /// holidays are the days off, of which those in the range on a weekday are not work days.
    public init(range: DayRange, calendar: Calendar, holidays: Set<Day> = []) {
        let gap = calendar.dateComponents([.day], from: range.start.date(in: calendar),
                                          to: range.end.date(in: calendar)).day!
        let days = gap + 1
        // Every run of seven days holds the same weekend, so only the first week and the
        // days left over after the whole weeks need looking at, however long the range is.
        let wholeWeeks = days / Self.daysPerWeek
        let leftover = days % Self.daysPerWeek
        let perWeek = Self.weekdays(from: range.start, count: Self.daysPerWeek, calendar: calendar)
        let leftoverStart = range.start.adding(days: wholeWeeks * Self.daysPerWeek, calendar: calendar)
        let rest = Self.weekdays(from: leftoverStart, count: leftover, calendar: calendar)
        let weekdays = wholeWeeks * perWeek + rest
        let holidaysOff = holidays.filter { range.contains($0) && !Self.isWeekend($0, calendar: calendar) }.count
        self.init(days: days, weekdays: weekdays, workDays: weekdays - holidaysOff)
    }

    private static func isWeekend(_ day: Day, calendar: Calendar) -> Bool {
        calendar.isDateInWeekend(day.date(in: calendar))
    }

    private static func weekdays(from start: Day, count: Int, calendar: Calendar) -> Int {
        (0..<count).filter { offset in
            !isWeekend(start.adding(days: offset, calendar: calendar), calendar: calendar)
        }.count
    }
}

/// The line under the calendar: a hint, then a prompt for the second date, then the count.
public struct RangeSummary: Equatable {
    public let text: String
    /// True once two dates are picked and the text is a count rather than a hint.
    public let isCount: Bool

    public init(text: String, isCount: Bool) {
        self.text = text
        self.isCount = isCount
    }

    /// holidays are the days off where the menu bar's city is.
    public init(state: CalendarState, strings: AppStrings, calendar: Calendar, holidays: Set<Day> = []) {
        if let range = state.range {
            let count = DayCount(range: range, calendar: calendar, holidays: holidays)
            self.init(text: strings.summary(count, locale: calendar.locale), isCount: true)
        } else if state.rangeStart != nil {
            self.init(text: strings.rangePending, isCount: false)
        } else {
            self.init(text: strings.rangeHint, isCount: false)
        }
    }
}

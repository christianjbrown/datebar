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

/// How many days a range covers, the nights between them, and how many of the days are weekdays.
/// Which days are the weekend comes from the calendar's region.
public struct DayCount: Equatable {
    public static let daysPerWeek = 7

    public let days: Int
    public let weekdays: Int

    /// One fewer than the days: a stay from the first date to the last.
    public var nights: Int {
        days - 1
    }

    public init(days: Int, weekdays: Int) {
        self.days = days
        self.weekdays = weekdays
    }

    public init(range: DayRange, calendar: Calendar) {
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
        self.init(days: days, weekdays: wholeWeeks * perWeek + rest)
    }

    private static func weekdays(from start: Day, count: Int, calendar: Calendar) -> Int {
        (0..<count).filter { offset in
            !calendar.isDateInWeekend(start.adding(days: offset, calendar: calendar).date(in: calendar))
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

    public init(state: CalendarState, strings: AppStrings, calendar: Calendar) {
        if let range = state.range {
            let count = DayCount(range: range, calendar: calendar)
            self.init(text: strings.summary(count, locale: calendar.locale), isCount: true)
        } else if state.rangeStart != nil {
            self.init(text: strings.rangePending, isCount: false)
        } else {
            self.init(text: strings.rangeHint, isCount: false)
        }
    }
}

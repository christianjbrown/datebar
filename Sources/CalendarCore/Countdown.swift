import Foundation

/// A day the user is counting down to, counted in nights: from 10 December, 25 December is
/// fifteen nights away.
public struct Countdown: Equatable {
    public let target: Day

    public init(target: Day) {
        self.target = target
    }

    /// Nights from today until the day: none on the day itself, fewer than none once it has passed.
    public func nights(from today: Day, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: today.date(in: calendar), to: target.date(in: calendar)).day!
    }
}

/// The words for a countdown: "15 nights", or "Today" on the day itself, for the menu bar, and
/// the longer "15 nights until 25 December", or "Today · 25 December", for its tooltip and under
/// the calendar. There are none once the day has passed.
public struct CountdownLabel: Equatable {
    /// Day and full month name, in the order the user's region writes them.
    public static let dateTemplate = "dMMMM"

    public let title: String
    public let detail: String

    public init?(countdown: Countdown, today: Day, strings: AppStrings, calendar: Calendar) {
        let nights = countdown.nights(from: today, calendar: calendar)
        guard nights >= 0 else { return nil }
        let date = Self.date(countdown.target, calendar: calendar)
        title = nights == 0 ? strings.today : strings.nights.counted(nights, locale: calendar.locale)
        detail = nights == 0 ? title + AppStrings.summarySeparator + date : String(format: strings.until, title, date)
    }

    /// "25 December", or "December 25" where the region puts the month first.
    public static func date(_ day: Day, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = calendar.locale
        formatter.setLocalizedDateFormatFromTemplate(dateTemplate)
        return formatter.string(from: day.date(in: calendar))
    }
}

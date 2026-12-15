import Foundation

/// The moment the world clock shows: now, or the time it is now on a day picked in the
/// calendar, moved by the slider. Picking 1 July at 14:30 shows 14:30 on 1 July, with that
/// day's clock changes.
public struct ClockMoment: Equatable {
    static let secondsPerMinute: TimeInterval = 60

    /// Before the slider: the weekdays beside the cities go by this.
    public let base: Date
    /// After the slider.
    public let shown: Date
    /// The shown moment is still today, here.
    public let isToday: Bool

    /// day is the one picked in the calendar, or nil for today. shiftMinutes is the slider's.
    public init(now: Date, day: Day?, shiftMinutes: Int, calendar: Calendar) {
        let today = Day(now, calendar: calendar)
        base = day.flatMap { $0 == today ? nil : $0.at(timeOf: now, calendar: calendar) } ?? now
        shown = base.addingTimeInterval(TimeInterval(shiftMinutes) * Self.secondsPerMinute)
        isToday = Day(shown, calendar: calendar) == today
    }
}

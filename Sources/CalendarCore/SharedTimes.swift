import Foundation

/// A time zone's short code at a moment: "GMT" or "BST" for London depending on the time of
/// year, "JST" for Tokyo. A zone with no letters of its own is named by its offset, "GMT+4".
public struct ZoneCode {
    static let gmt = "GMT"
    static let ahead = "+"
    static let behind = "-"
    static let minutesFormat = ":%02d"
    static let secondsPerMinute = 60
    static let secondsPerHour = 3600

    private static let codes = Dictionary(grouping: table, by: \.zone)
        .mapValues { Dictionary(uniqueKeysWithValues: $0.map { ($0.offset, $0.code) }) }

    public init() {}

    public func code(for zone: TimeZone, at moment: Date) -> String {
        let offset = zone.secondsFromGMT(for: moment)
        return Self.codes[zone.identifier]?[offset] ?? Self.offsetCode(offset)
    }

    /// The zone's own letters, as "AWST" for Perth or "GMT" for London in winter, or nil for a
    /// zone that has none and goes by its offset, as "GMT+4".
    public func letterCode(for zone: TimeZone, at moment: Date) -> String? {
        guard let code = Self.codes[zone.identifier]?[zone.secondsFromGMT(for: moment)],
              !code.contains(where: \.isNumber) else { return nil }
        return code
    }

    /// "GMT", "GMT+4", "GMT-3" or "GMT+5:45".
    static func offsetCode(_ offset: Int) -> String {
        guard offset != 0 else { return gmt }
        let size = abs(offset)
        let minutes = size % secondsPerHour / secondsPerMinute
        return gmt + (offset > 0 ? ahead : behind) + String(size / secondsPerHour)
            + (minutes == 0 ? "" : String(format: minutesFormat, minutes))
    }
}

/// The world clock as one line of text to paste into a message, in 24 hour time with each
/// zone's code: "London 15:00 GMT · New York 10:00 EST · Tokyo 00:00 JST (Fri)". A place on a
/// different day from the user's own gets its weekday. The user's own place goes by its city,
/// once: a city on the list that reads the same is left out.
public struct SharedTimes {
    public static let separator = " · "
    static let timeFormat = "HH:mm"
    static let posixLocale = Locale(identifier: "en_US_POSIX")
    static let weekdayFormat = "(%@)"

    private let calendar: Calendar
    private let fallbackName: String
    private let zoneCode = ZoneCode()
    private let formatter = DateFormatter()

    /// The calendar's time zone is the user's own. fallbackName names it when its time zone is
    /// not a city, such as "UTC".
    public init(calendar: Calendar, fallbackName: String) {
        self.calendar = calendar
        self.fallbackName = fallbackName
        formatter.locale = Self.posixLocale
        formatter.dateFormat = Self.timeFormat
    }

    /// Comes between the date, when there is one, and the times.
    public static let dateSeparator = ": "

    /// The world clock's rows, in their order, at the moment they show. A date, on a day that is
    /// not today, goes first: "Wed 1 July: London 15:00 BST · ...".
    public func text(for rows: [WorldClockRow], at moment: Date, date: String? = nil) -> String {
        (date.map { $0 + Self.dateSeparator } ?? "") + times(for: rows, at: moment)
    }

    private func times(for rows: [WorldClockRow], at moment: Date) -> String {
        let here = Day(moment, calendar: calendar)
        var seen = Set<String>()
        return rows.compactMap { row in
            row.city.timeZone.map { zone in
                let name = row.isCurrentLocation ? placeName : row.city.name
                formatter.timeZone = zone
                var line = [name, formatter.string(from: moment), zoneCode.code(for: zone, at: moment)]
                if let weekday = weekday(at: moment, in: zone, unless: here) {
                    line.append(String(format: Self.weekdayFormat, weekday))
                }
                return line.joined(separator: " ")
            }
        }.filter { seen.insert($0).inserted }.joined(separator: Self.separator)
    }

    private var placeName: String {
        CityCatalogue.city(fromIdentifier: calendar.timeZone.identifier)?.name ?? fallbackName
    }

    private func weekday(at moment: Date, in zone: TimeZone, unless here: Day) -> String? {
        var local = calendar
        local.timeZone = zone
        guard Day(moment, calendar: local) != here else { return nil }
        return calendar.shortStandaloneWeekdaySymbols[local.component(.weekday, from: moment) - 1]
    }
}

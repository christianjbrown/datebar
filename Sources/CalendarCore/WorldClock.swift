import Foundation

/// Something the user asked the world clock to do.
public enum WorldClockCommand: Equatable {
    /// The cog: shows or hides the add field and the remove buttons.
    case toggleEditing
    case remove(City)
    /// The add field's text changed.
    case search(String)
    /// Up (negative) or down through the suggestions.
    case moveHighlight(Int)
    /// Return in the add field: adds the highlighted suggestion.
    case addHighlighted
    case add(City)
    /// The slider: show every clock this many minutes from now, rounded to the slider's step.
    case shiftTime(minutes: Int)
    /// Back to the real time.
    case resetTime
}

/// The world clock's cities, and the add field while editing.
public struct WorldClockState: Equatable {
    public static let suggestionLimit = 5
    /// The most cities the clock holds, besides the current location.
    public static let cityLimit = 7
    public static let minutesPerHour = 60
    /// The slider reaches this far either side of now: far enough to see any city's whole day.
    public static let shiftHours = 12
    public static let shiftLimit = shiftHours * minutesPerHour
    /// The slider moves in quarter hours, which every time zone's offset is a multiple of.
    public static let shiftStep = 15

    public private(set) var cities: [City]
    public private(set) var isEditing = false
    public private(set) var query = ""
    public private(set) var suggestions: [City] = []
    public private(set) var highlighted = 0
    /// How far from now the clocks are showing, in minutes.
    public private(set) var shift = 0

    public init(cities: [City]) {
        self.cities = cities
    }

    /// No room for another city until one is removed.
    public var isFull: Bool {
        cities.count >= Self.cityLimit
    }

    /// Returns true when the list of cities changed, so it can be saved.
    @discardableResult
    public mutating func apply(_ command: WorldClockCommand, catalogue: CityCatalogue) -> Bool {
        switch command {
        case .toggleEditing:
            isEditing.toggle()
            search("", catalogue: catalogue)
            return false
        case .remove(let city):
            cities.removeAll { $0 == city }
            search(query, catalogue: catalogue)
            return true
        case .search(let text):
            search(text, catalogue: catalogue)
            return false
        case .moveHighlight(let step):
            highlighted = max(0, min(suggestions.count - 1, highlighted + step))
            return false
        case .addHighlighted:
            guard suggestions.indices.contains(highlighted) else { return false }
            return apply(.add(suggestions[highlighted]), catalogue: catalogue)
        case .add(let city):
            guard !isFull, !cities.contains(city) else { return false }
            cities.append(city)
            search("", catalogue: catalogue)
            return true
        case .shiftTime(let minutes):
            let stepped = Int((Double(minutes) / Double(Self.shiftStep)).rounded()) * Self.shiftStep
            shift = max(-Self.shiftLimit, min(Self.shiftLimit, stepped))
            return false
        case .resetTime:
            shift = 0
            return false
        }
    }

    private mutating func search(_ text: String, catalogue: CityCatalogue) {
        query = text
        suggestions = isFull ? [] : catalogue.suggestions(for: text, excluding: cities, limit: Self.suggestionLimit)
        highlighted = 0
    }
}

/// One line of the world clock: the city, its time, whether it is day or night there, its
/// weekday when that is not today here, its time zone's code ("AWST", or "GMT+7" for a zone
/// with no letters of its own), and
/// the public holiday there, if it is one. One line is the user's own time zone.
public struct WorldClockRow: Equatable {
    public let city: City
    public let time: String
    public let isDaytime: Bool
    public let weekday: String?
    public let isCurrentLocation: Bool
    public let zoneCode: String?
    public let holiday: String?

    public init(city: City, time: String, isDaytime: Bool, weekday: String?, isCurrentLocation: Bool = false,
                zoneCode: String? = nil, holiday: String? = nil) {
        self.city = city
        self.time = time
        self.isDaytime = isDaytime
        self.weekday = weekday
        self.isCurrentLocation = isCurrentLocation
        self.zoneCode = zoneCode
        self.holiday = holiday
    }
}

/// The slider's button: "Now" at the real time, otherwise how far the clocks have moved, as
/// "+2:30" or "−1:45".
public struct TimeShiftLabel: Equatable {
    static let ahead = "+"
    /// A minus sign, which lines up with the plus.
    static let behind = "\u{2212}"
    static let minutesFormat = "%d:%02d"

    public let text: String

    public init(shift: Int, now: String) {
        guard shift != 0 else {
            text = now
            return
        }
        let size = abs(shift)
        let minutesPerHour = WorldClockState.minutesPerHour
        text = (shift > 0 ? Self.ahead : Self.behind)
            + String(format: Self.minutesFormat, size / minutesPerHour, size % minutesPerHour)
    }
}

/// Reads the time in each city, earliest first: west to east, so a city already in tomorrow
/// comes after one still in today.
public struct WorldClock {
    /// Hour and minutes, in 12 or 24 hour time as the user's region prefers.
    public static let timeTemplate = "jmm"
    /// The hours that count as daytime, from six in the morning until six in the evening. The
    /// clock knows each city's time zone but not where in it the city sits, so there is no
    /// sunrise to go by, and the same hours stand in everywhere.
    public static let daytimeHours = 6..<18

    private let calendar: Calendar
    private let currentLocationName: String
    private let holidays: HolidayLookup
    private let zoneCode = ZoneCode()
    private let formatter = DateFormatter()

    /// The calendar's time zone is the user's own, shown as a row called currentLocationName.
    public init(calendar: Calendar, currentLocationName: String, holidays: HolidayLookup) {
        self.calendar = calendar
        self.currentLocationName = currentLocationName
        self.holidays = holidays
        formatter.locale = calendar.locale
        formatter.setLocalizedDateFormatFromTemplate(Self.timeTemplate)
    }

    /// The cities and the current location at a moment, which the slider may have moved away
    /// from now. A weekday shows wherever the moment falls on a different day from today here.
    public func rows(for cities: [City], at moment: Date, today now: Date) -> [WorldClockRow] {
        let here = Day(now, calendar: calendar)
        let current = City(name: currentLocationName, timeZoneIdentifier: calendar.timeZone.identifier)
        let placed: [(city: City, zone: TimeZone, isCurrent: Bool)] = [(current, calendar.timeZone, true)]
            + cities.compactMap { city in city.timeZone.map { (city, $0, false) } }
        let sorted = placed.sorted { a, b in
            let offsets = (a.zone.secondsFromGMT(for: moment), b.zone.secondsFromGMT(for: moment))
            if offsets.0 != offsets.1 { return offsets.0 < offsets.1 }
            if a.isCurrent != b.isCurrent { return a.isCurrent }
            return a.city.name.localizedStandardCompare(b.city.name) == .orderedAscending
        }
        return sorted.map { entry in
            WorldClockRow(city: entry.city, time: time(at: moment, in: entry.zone),
                          isDaytime: isDaytime(at: moment, in: entry.zone),
                          weekday: weekday(at: moment, in: entry.zone, unless: here),
                          isCurrentLocation: entry.isCurrent,
                          zoneCode: zoneCode.code(for: entry.zone, at: moment),
                          holiday: holiday(for: entry.city, at: moment, in: entry.zone))
        }
    }

    /// The holiday on the day it is in the city at the moment.
    private func holiday(for city: City, at moment: Date, in zone: TimeZone) -> String? {
        guard let region = HolidayRegion(city: city) else { return nil }
        var local = calendar
        local.timeZone = zone
        return holidays.holidays(in: region)[Day(moment, calendar: local)]
    }

    public func time(at now: Date, in zone: TimeZone) -> String {
        formatter.timeZone = zone
        return formatter.string(from: now)
    }

    public func isDaytime(at now: Date, in zone: TimeZone) -> Bool {
        var local = calendar
        local.timeZone = zone
        return Self.daytimeHours.contains(local.component(.hour, from: now))
    }

    private func weekday(at now: Date, in zone: TimeZone, unless here: Day) -> String? {
        var local = calendar
        local.timeZone = zone
        guard Day(now, calendar: local) != here else { return nil }
        return calendar.shortStandaloneWeekdaySymbols[local.component(.weekday, from: now) - 1]
    }
}

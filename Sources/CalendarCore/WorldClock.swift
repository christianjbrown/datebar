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
}

/// The world clock's cities, and the add field while editing.
public struct WorldClockState: Equatable {
    public static let suggestionLimit = 5

    public private(set) var cities: [City]
    public private(set) var isEditing = false
    public private(set) var query = ""
    public private(set) var suggestions: [City] = []
    public private(set) var highlighted = 0

    public init(cities: [City]) {
        self.cities = cities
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
            guard !cities.contains(city) else { return false }
            cities.append(city)
            search("", catalogue: catalogue)
            return true
        }
    }

    private mutating func search(_ text: String, catalogue: CityCatalogue) {
        query = text
        suggestions = catalogue.suggestions(for: text, excluding: cities, limit: Self.suggestionLimit)
        highlighted = 0
    }
}

/// One line of the world clock: the city, its time, whether it is day or night there, and its
/// weekday when that is not today here.
public struct WorldClockRow: Equatable {
    public let city: City
    public let time: String
    public let isDaytime: Bool
    public let weekday: String?

    public init(city: City, time: String, isDaytime: Bool, weekday: String?) {
        self.city = city
        self.time = time
        self.isDaytime = isDaytime
        self.weekday = weekday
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
    private let formatter = DateFormatter()

    public init(calendar: Calendar) {
        self.calendar = calendar
        formatter.locale = calendar.locale
        formatter.setLocalizedDateFormatFromTemplate(Self.timeTemplate)
    }

    public func rows(for cities: [City], at now: Date) -> [WorldClockRow] {
        let here = Day(now, calendar: calendar)
        let placed: [(city: City, zone: TimeZone)] = cities.compactMap { city in city.timeZone.map { (city, $0) } }
        let sorted = placed.sorted { a, b in
            let offsets = (a.zone.secondsFromGMT(for: now), b.zone.secondsFromGMT(for: now))
            if offsets.0 != offsets.1 { return offsets.0 < offsets.1 }
            return a.city.name.localizedStandardCompare(b.city.name) == .orderedAscending
        }
        return sorted.map { entry in
            WorldClockRow(city: entry.city, time: time(at: now, in: entry.zone),
                          isDaytime: isDaytime(at: now, in: entry.zone),
                          weekday: weekday(at: now, in: entry.zone, unless: here))
        }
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

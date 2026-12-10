import Foundation

/// A place on the world clock: the name people know it by, and its time zone.
public struct City: Hashable, Codable {
    public let name: String
    public let timeZoneIdentifier: String

    public init(name: String, timeZoneIdentifier: String) {
        self.name = name
        self.timeZoneIdentifier = timeZoneIdentifier
    }

    public var timeZone: TimeZone? {
        TimeZone(identifier: timeZoneIdentifier)
    }

    /// The world clock on first launch.
    public static let defaults = [
        City(name: "Sydney", timeZoneIdentifier: "Australia/Sydney"),
        City(name: "Singapore", timeZoneIdentifier: "Asia/Singapore"),
        City(name: "Berlin", timeZoneIdentifier: "Europe/Berlin"),
        City(name: "London", timeZoneIdentifier: "Europe/London"),
        City(name: "New York", timeZoneIdentifier: "America/New_York"),
        City(name: "São Paulo", timeZoneIdentifier: "America/Sao_Paulo"),
        City(name: "San Francisco", timeZoneIdentifier: "America/Los_Angeles"),
    ]
}

/// Every city the add field can find: well-known cities by name, plus the city in every
/// time zone the system knows (so "Kolkata" or "Port Moresby" work without being listed).
public struct CityCatalogue: Equatable {
    /// Time zone identifiers under these regions name a city. The rest are "UTC", "Etc/GMT+5"
    /// and the like.
    public static let cityRegions: Set<String> = [
        "Africa", "America", "Antarctica", "Asia", "Atlantic", "Australia", "Europe", "Indian", "Pacific",
    ]
    static let identifierSeparator: Character = "/"
    static let identifierSpace: Character = "_"

    public let cities: [City]

    public init(cities: [City]) {
        self.cities = cities
    }

    /// The listed cities, then one for each system time zone whose city is not already listed.
    public static func standard(knownIdentifiers: [String]) -> CityCatalogue {
        var seen = Set(listed.map { fold($0.name) })
        var cities = listed
        for identifier in knownIdentifiers {
            guard let city = city(fromIdentifier: identifier), seen.insert(fold(city.name)).inserted else { continue }
            cities.append(city)
        }
        return CityCatalogue(cities: cities)
    }

    /// "America/Argentina/Buenos_Aires" is Buenos Aires. Returns nil for zones that are not a city.
    static func city(fromIdentifier identifier: String) -> City? {
        let parts = identifier.split(separator: identifierSeparator)
        guard parts.count > 1, let region = parts.first, cityRegions.contains(String(region)) else { return nil }
        let name = parts.last!.replacingOccurrences(of: String(identifierSpace), with: " ")
        return City(name: name, timeZoneIdentifier: identifier)
    }

    /// Cities whose name, or a word in it, starts with the query. Accents and case do not
    /// matter, so "sao" finds São Paulo. Whole-name matches come first, then alphabetical.
    public func suggestions(for query: String, excluding taken: [City], limit: Int) -> [City] {
        let needle = Self.fold(query).trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return [] }
        let matches: [(city: City, startsName: Bool)] = cities.compactMap { city in
            guard !taken.contains(city) else { return nil }
            let name = Self.fold(city.name)
            if name.hasPrefix(needle) { return (city, true) }
            let words = name.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            return words.contains { $0.hasPrefix(needle) } ? (city, false) : nil
        }
        let sorted = matches.sorted { a, b in
            if a.startsName != b.startsName { return a.startsName }
            return a.city.name.localizedStandardCompare(b.city.name) == .orderedAscending
        }
        return Array(sorted.prefix(limit).map(\.city))
    }

    /// The two letter region code of the country a time zone is in, if the system knows it.
    static func countryCode(for zoneIdentifier: String) -> String? {
        zoneCountries[zoneIdentifier]
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}

/// How a city is named: with its flag on the clock ("🇦🇺 Perth"), and with its flag and country
/// in the add field ("🇦🇺 Perth, Australia") so cities that share a name can be told apart. A
/// city that is its own country ("Singapore") names the country once.
public struct CityLabeler {
    public static let separator = ", "
    public static let flagSeparator = " "

    private let locale: Locale

    /// With no locale, country names come out in the user's own language.
    public init(locale: Locale?) {
        self.locale = locale ?? .current
    }

    /// "🇦🇺 Perth", or just the name when the country is not known.
    public func name(for city: City) -> String {
        flagged(city.name, for: city)
    }

    /// "🇦🇺 Perth, Australia".
    public func label(for city: City) -> String {
        guard let code = CityCatalogue.countryCode(for: city.timeZoneIdentifier),
              let country = locale.localizedString(forRegionCode: code),
              CityCatalogue.fold(country) != CityCatalogue.fold(city.name) else { return name(for: city) }
        return flagged(city.name + Self.separator + country, for: city)
    }

    private func flagged(_ text: String, for city: City) -> String {
        guard let code = CityCatalogue.countryCode(for: city.timeZoneIdentifier) else { return text }
        return CountryFlag(regionCode: code).emoji + Self.flagSeparator + text
    }
}

/// A country's flag, which is the two letters of its region code written as regional
/// indicator symbols: "AU" becomes 🇦🇺.
public struct CountryFlag: Equatable {
    /// Regional indicator symbol letter A. The other letters follow it in order.
    static let indicatorA: UInt32 = 0x1F1E6
    static let letterA = Unicode.Scalar("A").value

    public let emoji: String

    public init(regionCode: String) {
        let scalars = regionCode.uppercased().unicodeScalars.compactMap {
            Unicode.Scalar(Self.indicatorA + $0.value - Self.letterA)
        }
        emoji = String(String.UnicodeScalarView(scalars))
    }
}

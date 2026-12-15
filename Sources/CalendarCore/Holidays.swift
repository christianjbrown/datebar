import Foundation

/// Where a city's public holidays come from: its country, or for Australia and the United
/// Kingdom its state or nation, whose holidays differ from one to the next. "AU-WA" for Perth,
/// "GB-SCT" for Edinburgh, "JP" for Tokyo.
public struct HolidayRegion: Hashable {
    static let separator = "-"

    /// The state or nation each time zone in those two countries keeps its holidays by.
    static let zoneSubdivisions = [
        "Australia/Sydney": "NSW", "Australia/Broken_Hill": "NSW", "Australia/Lord_Howe": "NSW",
        "Australia/Melbourne": "VIC", "Australia/Brisbane": "QLD", "Australia/Lindeman": "QLD",
        "Australia/Adelaide": "SA", "Australia/Perth": "WA", "Australia/Eucla": "WA",
        "Australia/Hobart": "TAS", "Australia/Currie": "TAS", "Australia/Darwin": "NT",
        "Europe/London": "ENG",
    ]

    /// Listed cities in a different state or nation from the one their time zone points to.
    static let citySubdivisions = [
        City(name: "Canberra", timeZoneIdentifier: "Australia/Sydney"): "ACT",
        City(name: "Edinburgh", timeZoneIdentifier: "Europe/London"): "SCT",
        City(name: "Glasgow", timeZoneIdentifier: "Europe/London"): "SCT",
        City(name: "Cardiff", timeZoneIdentifier: "Europe/London"): "WLS",
    ]

    public let code: String

    public init(code: String) {
        self.code = code
    }

    /// Nil when the city's time zone is not in a country, such as "UTC".
    public init?(city: City) {
        guard let country = CityCatalogue.countryCode(for: city.timeZoneIdentifier) else { return nil }
        let subdivision = Self.citySubdivisions[city] ?? Self.zoneSubdivisions[city.timeZoneIdentifier]
        code = country + (subdivision.map { Self.separator + $0 } ?? "")
    }
}

/// Finds a region's public holidays, by day, with their names.
public protocol HolidayLookup {
    func holidays(in region: HolidayRegion) -> [Day: String]
}

/// The public holidays python-holidays knows, from the table generated into HolidayData.swift,
/// named in the app's language where the table has that language for the region, otherwise in
/// English.
public final class HolidayBook: HolidayLookup {
    static let languageSeparator = "|"
    static let entrySeparator: Character = ","
    static let fieldSeparator: Character = ":"
    /// A date is written yyyyMMdd, which these take apart.
    static let yearFactor = 10_000
    static let monthFactor = 100

    private let language: String
    private let regions: [String: String]
    private let names: [String]
    private var read: [HolidayRegion: [Day: String]] = [:]

    /// language is a two letter code, as AppStrings.preferredLanguage gives.
    public convenience init(language: String) {
        self.init(language: language, regions: Self.regions, names: Self.names)
    }

    init(language: String, regions: [String: String], names: [String]) {
        self.language = language
        self.regions = regions
        self.names = names
    }

    /// Read from the table the first time a region is asked for.
    public func holidays(in region: HolidayRegion) -> [Day: String] {
        if let known = read[region] {
            return known
        }
        let text = regions[region.code + Self.languageSeparator + language] ?? regions[region.code] ?? ""
        var found: [Day: String] = [:]
        for entry in text.split(separator: Self.entrySeparator) {
            let fields = entry.split(separator: Self.fieldSeparator)
            let date = Int(fields[0])!
            let day = Day(year: date / Self.yearFactor, month: date / Self.monthFactor % Self.monthFactor,
                          day: date % Self.monthFactor)
            found[day] = names[Int(fields[1])!]
        }
        read[region] = found
        return found
    }
}

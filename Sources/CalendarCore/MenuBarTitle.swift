import Foundation

/// A city's time for the menu bar, "Tokyo (JST) 21:00", in the user's 12 or 24 hour time.
public struct MenuBarClock {
    static let format = "%@ (%@) %@"

    private let worldClock: WorldClock
    private let zoneCode: ZoneCode

    public init(worldClock: WorldClock, zoneCode: ZoneCode) {
        self.worldClock = worldClock
        self.zoneCode = zoneCode
    }

    /// nil for a city whose time zone the system no longer knows.
    public func text(for city: City, at moment: Date) -> String? {
        city.timeZone.map { zone in
            String(format: Self.format, city.name, zoneCode.code(for: zone, at: moment),
                   worldClock.time(at: moment, in: zone))
        }
    }
}

/// What sits beside the menu bar icon: a countdown first, otherwise a chosen city's time,
/// otherwise nothing, since the system clock already shows the time where the user is.
public struct MenuBarTitle: Equatable {
    /// Empty for the icon alone.
    public let title: String
    public let toolTip: String

    /// toolTip names the app, for when the title does not say more.
    public init(countdown: CountdownLabel?, cityTime: String?, toolTip: String) {
        if let countdown {
            title = countdown.title
            self.toolTip = countdown.detail
        } else {
            title = cityTime ?? ""
            self.toolTip = toolTip
        }
    }

    public var hasTitle: Bool {
        !title.isEmpty
    }
}

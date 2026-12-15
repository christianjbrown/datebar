import AppKit
import CalendarCore

/// Maps a cell's style to colours and fonts. Every colour is a system colour or a
/// light and dark pair, so drawing follows the system theme.
enum Palette {
    /// The accent used for today, with separate shades for light and dark mode.
    static let today = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(srgbRed: 0.20, green: 0.55, blue: 0.90, alpha: 1)
            : NSColor(srgbRed: 0.25, green: 0.60, blue: 1.00, alpha: 1)
    }

    /// How strongly the today colour shades the days of a picked range.
    static let rangeAlpha: CGFloat = 0.22
    static let range = today.withAlphaComponent(rangeAlpha)

    static let outline = NSColor.secondaryLabelColor
    static let separator = NSColor.separatorColor
    static let header = NSColor.secondaryLabelColor
    static let headerFont = NSFont.systemFont(ofSize: 11, weight: .medium)
    static let titleFont = NSFont.systemFont(ofSize: 13, weight: .semibold)
    /// Week numbers sit quietly beside the days.
    static let weekNumberFont = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular)
    static let weekNumber = NSColor.tertiaryLabelColor
    static let summaryFont = NSFont.systemFont(ofSize: 11)
    static let summaryCountFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
    static let summary = NSColor.secondaryLabelColor
    static let summaryHint = NSColor.tertiaryLabelColor
    /// Marks a public holiday under a day.
    static let holiday = NSColor.systemRed
    /// How strongly a holiday's name under a city is coloured, quieter than the city itself.
    static let holidayNameAlpha: CGFloat = 0.9
    static let holidayName = holiday.withAlphaComponent(holidayNameAlpha)
    /// How strongly a holiday in the next or last month is marked, like its dimmed number.
    static let adjacentHolidayAlpha: CGFloat = 0.4

    /// The holiday dot under a day: white on today, dimmed in the next or last month.
    static func holidayColor(_ text: CellStyle.Text) -> NSColor {
        switch text {
        case .today: return textColor(.today)
        case .current: return holiday
        case .adjacent: return holiday.withAlphaComponent(adjacentHolidayAlpha)
        }
    }

    static func background(_ background: CellStyle.Background) -> NSColor? {
        switch background {
        case .none: return nil
        case .today: return today
        case .range: return range
        case .hover: return .quaternaryLabelColor
        }
    }

    static func textColor(_ text: CellStyle.Text) -> NSColor {
        switch text {
        case .today: return .white
        case .current: return .labelColor
        case .adjacent: return .tertiaryLabelColor
        }
    }

    static func font(_ text: CellStyle.Text, size: CGFloat) -> NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: size, weight: text == .today ? .semibold : .regular)
    }
}

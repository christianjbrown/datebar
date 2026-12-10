import Foundation

/// How one cell should look, decided without any drawing code.
public struct CellStyle: Equatable {
    public enum Background: Equatable { case none, today, range, hover }
    public enum Text: Equatable { case today, current, adjacent }

    public let background: Background
    public let outlined: Bool
    public let text: Text

    public init(isToday: Bool, isSelected: Bool, isHovered: Bool, isAdjacent: Bool, isInRange: Bool = false) {
        if isToday {
            background = .today
        } else if isInRange {
            background = .range
        } else {
            background = isHovered ? .hover : .none
        }
        outlined = isSelected && !isToday
        text = isToday ? .today : (isAdjacent ? .adjacent : .current)
    }

    /// A day in the month view. Days from the neighbouring months are dimmed, days in the
    /// picked range are shaded, and both ends of the range are outlined like the selection.
    public init(day: Day, month: Month, today: Day, selected: Day, range: DayRange?, hovered: Day?) {
        self.init(isToday: day == today, isSelected: day == selected || range?.isEndpoint(day) == true,
                  isHovered: day == hovered, isAdjacent: !month.contains(day), isInRange: range?.contains(day) == true)
    }

    /// A month or year in a picker.
    public init(item: PickerItem, isHovered: Bool) {
        self.init(isToday: item.isCurrent, isSelected: item.isSelected, isHovered: isHovered, isAdjacent: false)
    }
}

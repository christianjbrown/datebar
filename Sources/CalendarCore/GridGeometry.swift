import CoreGraphics

/// Where the week numbers, weekday headers and date cells sit, in flipped (top-left origin)
/// coordinates. The week numbers take a narrow column on the left.
public struct GridGeometry: Equatable {
    /// The narrowest the grid gets. It widens when the world clock above it needs the room.
    public static let standard = GridGeometry(cellSize: CGSize(width: 28, height: 24), headerHeight: 20,
                                              weekColumnWidth: 20)

    public let cellSize: CGSize
    public let headerHeight: CGFloat
    public let weekColumnWidth: CGFloat

    public init(cellSize: CGSize, headerHeight: CGFloat, weekColumnWidth: CGFloat) {
        self.cellSize = cellSize
        self.headerHeight = headerHeight
        self.weekColumnWidth = weekColumnWidth
    }

    /// The same grid with its columns widened to fill a width, never narrower than they are.
    public func widened(to width: CGFloat) -> GridGeometry {
        let columnWidth = (width - weekColumnWidth) / CGFloat(MonthGrid.columns)
        return GridGeometry(cellSize: CGSize(width: max(cellSize.width, columnWidth), height: cellSize.height),
                            headerHeight: headerHeight, weekColumnWidth: weekColumnWidth)
    }

    public var size: CGSize {
        CGSize(width: weekColumnWidth + cellSize.width * CGFloat(MonthGrid.columns),
               height: headerHeight + cellSize.height * CGFloat(MonthGrid.rows))
    }

    /// Under the weekday headers, not the week number column.
    public var separatorRect: CGRect {
        CGRect(x: weekColumnWidth, y: headerHeight - 1, width: size.width - weekColumnWidth, height: 1)
    }

    public func headerRect(column: Int) -> CGRect {
        CGRect(x: weekColumnWidth + CGFloat(column) * cellSize.width, y: 3, width: cellSize.width, height: headerHeight)
    }

    public func cellRect(index: Int) -> CGRect {
        CGRect(x: weekColumnWidth + CGFloat(index % MonthGrid.columns) * cellSize.width,
               y: headerHeight + CGFloat(index / MonthGrid.columns) * cellSize.height,
               width: cellSize.width, height: cellSize.height)
    }

    /// The week number beside a row of days.
    public func weekRect(row: Int) -> CGRect {
        CGRect(x: 0, y: headerHeight + CGFloat(row) * cellSize.height, width: weekColumnWidth, height: cellSize.height)
    }

    /// A month or year cell in the picker, which uses the whole area, headers included.
    public func pickerCellRect(index: Int) -> CGRect {
        let width = size.width / CGFloat(PickerGrid.columns)
        let height = size.height / CGFloat(PickerGrid.rows)
        return CGRect(x: CGFloat(index % PickerGrid.columns) * width,
                      y: CGFloat(index / PickerGrid.columns) * height, width: width, height: height)
    }

    /// The picker cell under a point, or nil outside the grid.
    public func pickerIndex(at point: CGPoint) -> Int? {
        guard CGRect(origin: .zero, size: size).contains(point) else { return nil }
        let row = Int(point.y / (size.height / CGFloat(PickerGrid.rows)))
        let column = Int(point.x / (size.width / CGFloat(PickerGrid.columns)))
        return row * PickerGrid.columns + column
    }

    /// The day cell under a point, or nil over the headers, the week numbers or outside the grid.
    public func index(at point: CGPoint) -> Int? {
        let cells = CGRect(x: weekColumnWidth, y: headerHeight, width: size.width - weekColumnWidth,
                           height: size.height - headerHeight)
        guard cells.contains(point) else { return nil }
        let row = Int((point.y - headerHeight) / cellSize.height)
        let column = Int((point.x - weekColumnWidth) / cellSize.width)
        return row * MonthGrid.columns + column
    }
}

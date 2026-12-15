import AppKit
import CalendarCore

/// Receives what the user does in the grid. The grid itself never changes the calendar state.
@MainActor
protocol CalendarGridViewDelegate: AnyObject {
    func gridView(_ gridView: CalendarGridView, didRequest command: CalendarCommand)
    /// Returns false when the key is not a calendar shortcut, so it can travel up the responder chain.
    func gridView(_ gridView: CalendarGridView, handle key: Key) -> Bool
    func gridView(_ gridView: CalendarGridView, didScroll steps: Int)
    /// The menu for a right click on a day, or nil for none.
    func gridView(_ gridView: CalendarGridView, menuFor day: Day) -> NSMenu?
}

/// Draws the current page (a month of days, or a month or year picker) and reports
/// clicks, keys and scrolling to its delegate. Public holidays get a dot under the day, and
/// their name as its tooltip.
final class CalendarGridView: NSView {
    /// The holiday dot's size, and its gap from the bottom of the day.
    /// A day's number and the room around it inside its cell.
    static let dayFontSize: CGFloat = 12
    /// Days keep this width however wide their columns, so wider columns only add space.
    static let dayPillWidth: CGFloat = 24
    static let dayInsetHeight: CGFloat = 1.5
    static let holidayDotSide: CGFloat = 3
    static let holidayDotInset: CGFloat = 1.5
    /// A holiday's number moves up this much to leave room for its dot.
    static let holidayTextLift: CGFloat = 2

    /// Wider than standard when the popover widens for the world clock.
    var geometry = GridGeometry.standard {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
            updateToolTips()
        }
    }
    weak var delegate: CalendarGridViewDelegate?

    var page: CalendarPage? {
        didSet {
            hoveredIndex = nil
            needsDisplay = true
            updateToolTips()
        }
    }

    /// The public holidays where the user is, by day.
    var holidays: [Day: String] = [:] {
        didSet {
            needsDisplay = true
            updateToolTips()
        }
    }

    private(set) var hoveredIndex: Int? {
        didSet {
            if hoveredIndex != oldValue {
                needsDisplay = true
            }
        }
    }

    /// The holiday tooltips on the days showing.
    private(set) var holidayTips: [(rect: NSRect, name: String)] = []
    private var stepper = ScrollStepper()

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var intrinsicContentSize: NSSize { geometry.size }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds,
                                       options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        switch page {
        case .days(let grid, let today, let selected, let range)?:
            drawDays(grid, today: today, selected: selected, range: range)
        case .picker(let picker)?:
            drawPicker(picker)
        case nil:
            break
        }
    }

    private func drawDays(_ grid: MonthGrid, today: Day, selected: Day, range: DayRange?) {
        let attributes = textAttributes(font: Palette.headerFont, color: Palette.header)
        for (column, symbol) in grid.weekdaySymbols.enumerated() {
            (symbol as NSString).draw(in: geometry.headerRect(column: column), withAttributes: attributes)
        }
        Palette.separator.setFill()
        geometry.separatorRect.fill()

        let weekAttributes = textAttributes(font: Palette.weekNumberFont, color: Palette.weekNumber)
        for (row, week) in grid.weekNumbers.enumerated() {
            drawCentred("\(week)", in: geometry.weekRect(row: row), attributes: weekAttributes)
        }

        let hovered = hoveredIndex.map { grid.days[$0] }
        for (index, day) in grid.days.enumerated() {
            let style = CellStyle(day: day, month: grid.month, today: today, selected: selected, range: range,
                                  hovered: hovered)
            let rect = Self.pill(in: geometry.cellRect(index: index))
            let isHoliday = holidays[day] != nil
            drawCell("\(day.day)", in: rect, style: style, fontSize: Self.dayFontSize, textLift: isHoliday ? Self.holidayTextLift : 0)
            if isHoliday {
                drawHolidayDot(in: rect, color: Palette.holidayColor(style.text))
            }
        }
    }

    /// A day's pill, centred in its cell.
    static func pill(in cell: NSRect) -> NSRect {
        cell.insetBy(dx: (cell.width - dayPillWidth) / 2, dy: dayInsetHeight)
    }

    private func drawHolidayDot(in rect: NSRect, color: NSColor) {
        let side = Self.holidayDotSide
        color.setFill()
        NSBezierPath(ovalIn: NSRect(x: rect.midX - side / 2, y: rect.maxY - Self.holidayDotInset - side,
                                    width: side, height: side)).fill()
    }

    /// Each holiday's name shows when the pointer rests on its day.
    private func updateToolTips() {
        removeAllToolTips()
        guard case .days(let grid, _, _, _)? = page else {
            holidayTips = []
            return
        }
        holidayTips = grid.days.enumerated().compactMap { index, day in
            holidays[day].map { (geometry.cellRect(index: index), $0) }
        }
        for tip in holidayTips {
            addToolTip(tip.rect, owner: tip.name as NSString, userData: nil)
        }
    }

    private func drawPicker(_ picker: PickerGrid) {
        for (index, item) in picker.items.enumerated() {
            let style = CellStyle(item: item, isHovered: index == hoveredIndex)
            drawCell(item.label, in: geometry.pickerCellRect(index: index).insetBy(dx: 3, dy: 6),
                     style: style, fontSize: 13)
        }
    }

    private func drawCell(_ label: String, in rect: NSRect, style: CellStyle, fontSize: CGFloat, textLift: CGFloat = 0) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)
        if let fill = Palette.background(style.background) {
            fill.setFill()
            path.fill()
        }
        if style.outlined {
            Palette.outline.setStroke()
            path.lineWidth = 1.25
            path.stroke()
        }

        drawCentred(label, in: rect.offsetBy(dx: 0, dy: -textLift), attributes: textAttributes(font: Palette.font(style.text, size: fontSize),
                                                                color: Palette.textColor(style.text)))
    }

    private func drawCentred(_ label: String, in rect: NSRect, attributes: [NSAttributedString.Key: Any]) {
        let text = label as NSString
        let height = text.size(withAttributes: attributes).height
        text.draw(in: NSRect(x: rect.minX, y: rect.midY - height / 2, width: rect.width, height: height),
                  withAttributes: attributes)
    }

    private func textAttributes(font: NSFont, color: NSColor) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        return [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
    }

    // MARK: Input

    private func cellIndex(for event: NSEvent) -> Int? {
        let point = convert(event.locationInWindow, from: nil)
        switch page {
        case .days?: return geometry.index(at: point)
        case .picker?: return geometry.pickerIndex(at: point)
        case nil: return nil
        }
    }

    override func mouseMoved(with event: NSEvent) {
        hoveredIndex = cellIndex(for: event)
    }

    override func mouseExited(with event: NSEvent) {
        hoveredIndex = nil
    }

    override func mouseDown(with event: NSEvent) {
        guard let page, let index = cellIndex(for: event) else { return }
        delegate?.gridView(self, didRequest: page.command(at: index))
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard case .days(let grid, _, _, _)? = page, let index = cellIndex(for: event) else { return nil }
        return delegate?.gridView(self, menuFor: grid.days[index])
    }

    override func keyDown(with event: NSEvent) {
        if delegate?.gridView(self, handle: Key(event: event)) != true {
            super.keyDown(with: event)
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let steps = stepper.consume(deltaY: Double(event.scrollingDeltaY),
                                    isPrecise: event.hasPreciseScrollingDeltas,
                                    gestureEnded: event.phase == .ended || event.momentumPhase == .ended)
        if steps != 0 {
            delegate?.gridView(self, didScroll: steps)
        }
    }
}

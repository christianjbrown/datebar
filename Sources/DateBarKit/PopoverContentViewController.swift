import AppKit

/// Everything in the popover: the world clock, a line, then the calendar.
public final class PopoverContentViewController: NSViewController, TodayRefreshing {
    let worldClock: WorldClockViewController
    let calendar: CalendarViewController
    let separator = NSBox()
    /// Room left after the longest row once the popover has widened for it.
    static let widthPadding: CGFloat = 12

    weak var dismisser: CalendarDismissing? {
        didSet { calendar.dismisser = dismisser }
    }

    public init(worldClock: WorldClockViewController, calendar: CalendarViewController) {
        self.worldClock = worldClock
        self.calendar = calendar
        super.init(nibName: nil, bundle: nil)
    }

    /// The popover is built in code, never from a nib.
    required init?(coder: NSCoder) {
        return nil
    }

    public override func loadView() {
        addChild(worldClock)
        addChild(calendar)
        worldClock.onFinishEditing = { [weak self] in self?.focusGrid() }
        // Before the calendar's view loads, so its first selection reaches the world clock too.
        calendar.onSelect = { [weak self] day in self?.worldClock.show(day: day) }
        separator.boxType = .separator

        let stack = NSStackView(views: [worldClock.view, separator, calendar.view])
        stack.orientation = .vertical
        stack.spacing = 0
        let inset = CalendarViewController.horizontalInset
        NSLayoutConstraint.activate([
            worldClock.view.widthAnchor.constraint(equalTo: calendar.view.widthAnchor),
            separator.widthAnchor.constraint(equalTo: calendar.view.widthAnchor, constant: -2 * inset),
        ])
        view = stack
        // A popover grows to fit its content by itself, but never shrinks back, so it is told.
        worldClock.onContentChange = { [weak self] in self?.fitContent() }
        calendar.onContentChange = { [weak self] in self?.fitContent() }
        fitContent()
    }

    /// The popover pins this view to its current size, so the view's own fitting size only
    /// ever reports that. The parts are not pinned, so their heights are added up instead.
    /// The popover is as narrow as the calendar allows, and widens, with some room to spare,
    /// when a city's row needs more.
    func fitContent() {
        let needed = worldClock.neededWidth
        let minimum = CalendarViewController.minimumWidth
        calendar.fit(width: needed > minimum ? needed + Self.widthPadding : minimum)
        let parts = [worldClock.view, separator, calendar.view]
        preferredContentSize = NSSize(width: calendar.view.fittingSize.width,
                                      height: parts.map(\.fittingSize.height).reduce(0, +))
    }

    /// Starts afresh each time the popover opens.
    func showToday() {
        worldClock.reset()
        calendar.showToday()
    }

    func focusGrid() {
        calendar.focusGrid()
    }

    public func refreshToday() {
        worldClock.refresh()
        calendar.refreshToday()
    }
}

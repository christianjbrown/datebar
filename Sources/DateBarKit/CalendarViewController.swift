import AppKit
import CalendarCore

/// Accepts a nudge to re-read today's date, after midnight or a clock change.
@MainActor
public protocol TodayRefreshing: AnyObject {
    func refreshToday()
}

/// Closes whatever is showing the calendar.
@MainActor
protocol CalendarDismissing: AnyObject {
    func close()
}

/// The calendar half of the popover: a clickable title and navigation buttons above the grid,
/// and the day count for a picked range below it.
/// It owns the calendar state and turns user input into state changes.
public final class CalendarViewController: NSViewController, CalendarGridViewDelegate, TodayRefreshing {
    /// Space around the calendar inside the popover.
    static let horizontalInset: CGFloat = 14
    static let verticalInset: CGFloat = 12
    /// Space between the header, the grid and the summary line.
    static let rowSpacing: CGFloat = 6
    /// The popover never gets narrower than the calendar at its standard size.
    static let minimumWidth = GridGeometry.standard.size.width + 2 * horizontalInset
    /// A long count wraps, between its parts, rather than being cut short. Thousands of days
    /// with work days, in the wordiest language, take three lines.
    static let summaryLines = 3

    let grid = CalendarGridView()
    /// "Click two dates to count days", then the count.
    let summaryLabel = NSTextField(labelWithString: "")
    /// "8 nights until 18 December", or how to start a countdown.
    let countdownLabel = NSTextField(labelWithString: "")
    /// The title pieces: month name and year, just the year, or a range of years.
    let titleButtons = [makeTitleButton(tag: 0), makeTitleButton(tag: 1)]
    let previousButton: NSButton
    let nextButton: NSButton
    /// Back to this month, shown only while another month, or a picker, is on screen.
    let todayButton: NSButton
    weak var dismisser: CalendarDismissing?
    /// The selected day changed, so the world clock can show that day's times.
    var onSelect: ((Day) -> Void)?
    /// Called when the count under the grid changes, since it may take another line.
    var onContentChange: (() -> Void)?
    private var reportedSelection: Day?

    static let todayFont = NSFont.systemFont(ofSize: 11, weight: .medium)

    private let clock: Clock
    private let calendar: Calendar
    private let strings: AppStrings
    private let countdown: Countdowning
    /// Whose holidays the work days leave out: the menu bar's city, or where the Mac is.
    private let menuBarCity: MenuBarCityChoosing
    private let holidays: HolidayLookup
    private(set) var state: CalendarState
    private var titleParts: [HeaderPart] = []

    public init(clock: Clock, calendar: Calendar, strings: AppStrings, countdown: Countdowning,
                holidays: HolidayLookup, menuBarCity: MenuBarCityChoosing) {
        self.clock = clock
        self.calendar = calendar
        self.strings = strings
        self.countdown = countdown
        self.holidays = holidays
        self.menuBarCity = menuBarCity
        previousButton = Self.makeButton(symbol: "chevron.left", label: strings.previous, pointSize: 11)
        nextButton = Self.makeButton(symbol: "chevron.right", label: strings.next, pointSize: 11)
        todayButton = NSButton(title: strings.today, target: nil, action: nil)
        state = CalendarState(today: Day(clock.now(), calendar: calendar))
        super.init(nibName: nil, bundle: nil)
    }

    /// The calendar is built in code, never from a nib.
    required init?(coder: NSCoder) {
        return nil
    }

    public override func loadView() {
        for button in titleButtons {
            button.target = self
            button.action = #selector(titleClicked(_:))
        }
        previousButton.target = self
        previousButton.action = #selector(showPrevious)
        nextButton.target = self
        nextButton.action = #selector(showNext)
        todayButton.target = self
        todayButton.action = #selector(todayClicked)
        todayButton.isBordered = false
        todayButton.attributedTitle = NSAttributedString(
            string: strings.today, attributes: [.font: Self.todayFont, .foregroundColor: Palette.today])
        grid.delegate = self

        let title = NSStackView(views: titleButtons)
        title.spacing = 4
        let buttons = NSStackView(views: [previousButton, nextButton])
        buttons.spacing = 2
        let header = NSStackView(views: [title, NSView(), todayButton, buttons])
        summaryLabel.alignment = .center
        summaryLabel.lineBreakMode = .byWordWrapping
        summaryLabel.maximumNumberOfLines = Self.summaryLines
        summaryLabel.preferredMaxLayoutWidth = grid.geometry.size.width
        countdownLabel.alignment = .center
        countdownLabel.lineBreakMode = .byTruncatingTail
        countdownLabel.allowsDefaultTighteningForTruncation = true
        let stack = NSStackView(views: [header, grid, summaryLabel, countdownLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = Self.rowSpacing
        stack.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            header.widthAnchor.constraint(equalTo: grid.widthAnchor),
            summaryLabel.widthAnchor.constraint(equalTo: grid.widthAnchor),
            countdownLabel.widthAnchor.constraint(equalTo: grid.widthAnchor),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: Self.horizontalInset),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -Self.horizontalInset),
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: Self.verticalInset),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -Self.verticalInset),
        ])
        view = container
        countdown.addObserver { [weak self] in self?.render() }
        menuBarCity.addObserver { [weak self] in self?.render() }
        render()
    }

    /// Starts afresh on today's month, as each time the popover opens.
    func showToday() {
        state = CalendarState(today: Day(clock.now(), calendar: calendar))
        render()
    }

    public func refreshToday() {
        state.updateToday(Day(clock.now(), calendar: calendar))
        render()
    }

    /// Widens the calendar's columns to fill a popover this wide.
    func fit(width: CGFloat) {
        let geometry = GridGeometry.standard.widened(to: width - 2 * Self.horizontalInset)
        if grid.geometry != geometry {
            grid.geometry = geometry
            summaryLabel.preferredMaxLayoutWidth = geometry.size.width
        }
    }

    func focusGrid() {
        view.window?.makeFirstResponder(grid)
    }

    // MARK: Actions

    @objc func titleClicked(_ sender: NSButton) {
        if let command = titleParts[sender.tag].command {
            apply(command)
        }
    }

    @objc func showPrevious() {
        apply(.step(-1))
    }

    @objc func showNext() {
        apply(.step(1))
    }

    @objc func todayClicked() {
        apply(.showToday)
    }

    // MARK: CalendarGridViewDelegate

    func gridView(_ gridView: CalendarGridView, didRequest command: CalendarCommand) {
        apply(command)
    }

    func gridView(_ gridView: CalendarGridView, handle key: Key) -> Bool {
        switch KeyMap.action(for: key) {
        case .command(let command)?:
            apply(command)
            return true
        case .dismiss?:
            dismisser?.close()
            return true
        case nil:
            return false
        }
    }

    func gridView(_ gridView: CalendarGridView, didScroll steps: Int) {
        apply(.step(steps))
    }

    /// A day still to come can be counted down to, and a running countdown can be stopped.
    func gridView(_ gridView: CalendarGridView, menuFor day: Day) -> NSMenu? {
        let menu = NSMenu()
        if day > state.today && countdown.countdown?.target != day {
            let title = String(format: strings.countDownTo, CountdownLabel.date(day, calendar: calendar))
            let item = NSMenuItem(title: title, action: #selector(countDownClicked(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = day
            menu.addItem(item)
        }
        if countdown.countdown != nil {
            let item = NSMenuItem(title: strings.stopCountdown, action: #selector(stopCountdownClicked), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        return menu.items.isEmpty ? nil : menu
    }

    @objc func countDownClicked(_ sender: NSMenuItem) {
        countdown.start(to: sender.representedObject as! Day)
    }

    @objc func stopCountdownClicked() {
        countdown.stop()
    }

    // MARK: Private

    private func apply(_ command: CalendarCommand) {
        state.apply(command, calendar: calendar)
        render()
    }

    private func holidayDays(for city: City) -> [Day: String] {
        HolidayRegion(city: city).map { holidays.holidays(in: $0) } ?? [:]
    }

    private func render() {
        grid.page = CalendarPage(state: state, calendar: calendar)
        let here = City(name: strings.currentLocation, timeZoneIdentifier: calendar.timeZone.identifier)
        grid.holidays = holidayDays(for: here)
        todayButton.isHidden = state.isShowingToday
        if state.selected != reportedSelection {
            reportedSelection = state.selected
            onSelect?(state.selected)
        }
        titleParts = CalendarHeader.parts(for: state, calendar: calendar)
        for (index, button) in titleButtons.enumerated() {
            button.isHidden = index >= titleParts.count
            button.attributedTitle = NSAttributedString(
                string: button.isHidden ? "" : titleParts[index].text,
                attributes: [.font: Palette.titleFont, .foregroundColor: NSColor.labelColor])
        }
        let workCity = menuBarCity.city ?? here
        let summary = RangeSummary(state: state, strings: strings, calendar: calendar,
                                   holidays: Set(holidayDays(for: workCity).keys))
        let summaryChanged = summaryLabel.stringValue != summary.text
        summaryLabel.stringValue = summary.text
        summaryLabel.font = summary.isCount ? Palette.summaryCountFont : Palette.summaryFont
        summaryLabel.textColor = summary.isCount ? Palette.summary : Palette.summaryHint
        let label = countdown.countdown.flatMap {
            CountdownLabel(countdown: $0, today: state.today, strings: strings, calendar: calendar)
        }
        countdownLabel.stringValue = label?.detail ?? strings.countdownHint
        countdownLabel.font = label == nil ? Palette.summaryFont : Palette.summaryCountFont
        countdownLabel.textColor = label == nil ? Palette.summaryHint : Palette.summary
        if summaryChanged {
            onContentChange?()
        }
        countdownLabel.toolTip = label == nil ? nil : strings.countdownChangeHint
    }

    private static func makeTitleButton(tag: Int) -> NSButton {
        let button = NSButton(title: "", target: nil, action: nil)
        button.isBordered = false
        button.tag = tag
        return button
    }

    private static func makeButton(symbol: String, label: String, pointSize: CGFloat) -> NSButton {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)!
            .withSymbolConfiguration(configuration)!
        let button = NSButton(image: image, target: nil, action: nil)
        button.isBordered = false
        button.contentTintColor = .secondaryLabelColor
        button.toolTip = label
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 20),
            button.heightAnchor.constraint(equalToConstant: 20),
        ])
        return button
    }
}

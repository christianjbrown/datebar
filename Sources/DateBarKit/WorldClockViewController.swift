import AppKit
import CalendarCore

/// The world clock above the calendar: each city with its time, earliest first.
/// The cog shows a remove button on each city and a field to add more.
public final class WorldClockViewController: NSViewController, NSTextFieldDelegate {
    public struct Dependencies {
        let clock: Clock
        let calendar: Calendar
        let strings: AppStrings
        let catalogue: CityCatalogue
        let store: CityStore
        let ticker: Ticking
        let pasteboard: TextPasteboard
        let holidays: HolidayLookup
        let menuBarCity: MenuBarCityChoosing

        public init(clock: Clock, calendar: Calendar, strings: AppStrings, catalogue: CityCatalogue,
                    store: CityStore, ticker: Ticking, pasteboard: TextPasteboard, holidays: HolidayLookup,
                    menuBarCity: MenuBarCityChoosing) {
            self.clock = clock
            self.calendar = calendar
            self.strings = strings
            self.catalogue = catalogue
            self.store = store
            self.ticker = ticker
            self.pasteboard = pasteboard
            self.holidays = holidays
            self.menuBarCity = menuBarCity
        }
    }

    static let topInset: CGFloat = 10
    static let bottomInset: CGFloat = 8
    static let rowSpacing: CGFloat = 4
    /// Strong enough to size the world clock to its contents, weak enough to give way to the popover.
    static let snugBottomPriority = NSLayoutConstraint.Priority.defaultLow
    static let cogSymbol = "gearshape"
    static let editingCogSymbol = "gearshape.fill"
    static let cogPointSize: CGFloat = 11
    /// "Mon 15 December" in the header: the day the times are for.
    static let dateTemplate = "EEEdMMMM"

    let titleLabel: NSTextField
    /// The date the clocks show, quiet on today and in the today colour on any other day.
    let dateLabel = NSTextField(labelWithString: "")
    let cogButton: NSButton
    let rowsStack = NSStackView()
    let field = NSTextField()
    let suggestionsStack = NSStackView()
    private(set) lazy var timeShift = TimeShiftView(strings: dependencies.strings, target: self,
                                                     sliderAction: #selector(sliderMoved), copyAction: #selector(copyClicked),
                                                     nowAction: #selector(nowClicked))
    /// Puts keyboard focus back on the calendar once editing ends.
    var onFinishEditing: (() -> Void)?
    /// Rows, the add field or suggestions came or went, so the popover can resize.
    var onContentChange: (() -> Void)?

    private let dependencies: Dependencies
    private let worldClock: WorldClock
    private let labeler: CityLabeler
    private let sharedTimes: SharedTimes
    private let dateFormatter = DateFormatter()
    private(set) var state: WorldClockState
    private(set) var rows: [WorldClockRow] = []
    /// The day picked in the calendar, whose times the clocks show. Nil until the calendar says.
    private(set) var shownDay: Day?
    /// How wide the world clock must be for its longest row to show in full. It grows as rows
    /// do, and only shrinks when the popover opens again or the cities change, so it never
    /// jumps back and forth under the slider.
    private(set) var neededWidth: CGFloat = 0
    private var neededWidthMayShrink = true

    public init(dependencies: Dependencies) {
        self.dependencies = dependencies
        worldClock = WorldClock(calendar: dependencies.calendar, currentLocationName: dependencies.strings.currentLocation,
                                holidays: dependencies.holidays)
        labeler = CityLabeler(locale: dependencies.calendar.locale)
        sharedTimes = SharedTimes(calendar: dependencies.calendar, fallbackName: dependencies.strings.currentLocation)
        dateFormatter.locale = dependencies.calendar.locale
        dateFormatter.setLocalizedDateFormatFromTemplate(Self.dateTemplate)
        state = WorldClockState(cities: dependencies.store.load() ?? City.defaults)
        titleLabel = NSTextField(labelWithString: dependencies.strings.worldClock)
        cogButton = NSButton(image: Self.cogImage(editing: false, label: dependencies.strings.editCities),
                             target: nil, action: nil)
        super.init(nibName: nil, bundle: nil)
    }

    /// The world clock is built in code, never from a nib.
    required init?(coder: NSCoder) {
        return nil
    }

    public override func loadView() {
        titleLabel.font = Palette.headerFont
        titleLabel.textColor = Palette.header
        cogButton.isBordered = false
        cogButton.contentTintColor = .secondaryLabelColor
        cogButton.toolTip = dependencies.strings.editCities
        cogButton.target = self
        cogButton.action = #selector(cogClicked)
        dateLabel.font = Palette.headerFont
        dateLabel.lineBreakMode = .byTruncatingTail
        dateLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let header = NSStackView(views: [titleLabel, NSView(), dateLabel, cogButton])

        rowsStack.orientation = .vertical
        rowsStack.spacing = Self.rowSpacing
        suggestionsStack.orientation = .vertical
        suggestionsStack.spacing = 0
        field.delegate = self

        let stack = NSStackView(views: [header, rowsStack, timeShift, field, suggestionsStack])
        stack.orientation = .vertical
        stack.spacing = Self.rowSpacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        let container = NSView()
        container.addSubview(stack)
        let inset = CalendarViewController.horizontalInset
        // Spare height, if the popover hands over any, always goes under the slider. Left for the
        // stacks to share out, it moved between the cities and the slider as the slider moved.
        for view in [stack, rowsStack, suggestionsStack] {
            view.setHuggingPriority(.required, for: .vertical)
        }
        let snugBottom = stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -Self.bottomInset)
        snugBottom.priority = Self.snugBottomPriority
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: inset),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -inset),
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: Self.topInset),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor, constant: -Self.bottomInset),
            snugBottom,
        ] + [header, rowsStack, timeShift, field, suggestionsStack].map { $0.widthAnchor.constraint(equalTo: stack.widthAnchor) })
        view = container
        dependencies.ticker.start { [weak self] in self?.render() }
        dependencies.menuBarCity.addObserver { [weak self] in self?.render() }
        if let chosen = dependencies.menuBarCity.city, !state.cities.contains(chosen) {
            dependencies.menuBarCity.choose(nil)
        }
        render()
    }

    /// Each time the popover opens: the real time, and editing put away.
    func reset() {
        if state.isEditing {
            state.apply(.toggleEditing, catalogue: dependencies.catalogue)
        }
        state.apply(.resetTime, catalogue: dependencies.catalogue)
        neededWidthMayShrink = true
        render()
    }

    /// Re-reads the times, after a clock or time zone change.
    func refresh() {
        render()
    }

    /// Shows the times on another day, at the time it is now: daylight saving, codes and
    /// holidays as they will be, or were, on that day.
    func show(day: Day) {
        shownDay = day
        render()
    }

    // MARK: Actions

    @objc func cogClicked() {
        apply(.toggleEditing)
        if state.isEditing {
            view.window?.makeFirstResponder(field)
        } else {
            onFinishEditing?()
        }
    }

    @objc func sliderMoved() {
        apply(.shiftTime(minutes: timeShift.slider.integerValue))
    }

    /// Puts every clock's time on the clipboard, at the time the slider shows.
    @objc func copyClicked() {
        dependencies.pasteboard.clearContents()
        let moment = moment
        let date = moment.isToday ? nil : dateFormatter.string(from: moment.shown)
        dependencies.pasteboard.setString(sharedTimes.text(for: rows, at: moment.shown, date: date), forType: .string)
        timeShift.showCopied()
    }

    @objc func nowClicked() {
        apply(.resetTime)
    }

    @objc func removeClicked(_ sender: NSButton) {
        let city = rows[sender.tag].city
        if city == dependencies.menuBarCity.city {
            dependencies.menuBarCity.choose(nil)
        }
        apply(.remove(city))
    }

    /// Puts a city's time in the menu bar, or for the current location, takes it away.
    @objc func chooseClicked(_ sender: NSButton) {
        let row = rows[sender.tag]
        dependencies.menuBarCity.choose(row.isCurrentLocation ? nil : row.city)
    }

    // MARK: NSTextFieldDelegate

    public func controlTextDidChange(_ notification: Notification) {
        apply(.search(field.stringValue))
    }

    public func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)): apply(.addHighlighted)
        case #selector(NSResponder.moveUp(_:)): apply(.moveHighlight(-1))
        case #selector(NSResponder.moveDown(_:)): apply(.moveHighlight(1))
        case #selector(NSResponder.cancelOperation(_:)): cogClicked()
        default: return false
        }
        return true
    }

    // MARK: Private

    private func apply(_ command: WorldClockCommand) {
        let wasEditing = state.isEditing
        if state.apply(command, catalogue: dependencies.catalogue) {
            dependencies.store.save(state.cities)
            neededWidthMayShrink = true
        }
        if state.isEditing != wasEditing {
            neededWidthMayShrink = true
        }
        render()
    }

    private func render() {
        let moment = moment
        let now = moment.shown
        rows = worldClock.rows(for: state.cities, at: now, today: moment.base)
        dateFormatter.timeZone = dependencies.calendar.timeZone
        dateLabel.stringValue = dateFormatter.string(from: now)
        dateLabel.textColor = moment.isToday ? Palette.header : Palette.today
        let removeLabel = state.isEditing ? dependencies.strings.remove : nil
        let rowViews = rows.enumerated().map { index, row in
            WorldClockRowView(row: row, name: labeler.name(for: row.city), periodLabel: periodLabel(isDaytime: row.isDaytime), removeLabel: removeLabel, target: self,
                              removeAction: #selector(removeClicked(_:)), tag: index,
                              isChosen: isChosen(row), chooseLabel: dependencies.strings.showInMenuBar,
                              chooseAction: #selector(chooseClicked(_:)))
        }
        // Measured before they are pinned to the stack's width, so each reports its own.
        let widest = rowViews.map(\.fittingSize.width).reduce(0, max)
        let needed = widest + 2 * CalendarViewController.horizontalInset
        neededWidth = neededWidthMayShrink ? needed : max(neededWidth, needed)
        neededWidthMayShrink = false
        rowsStack.setViews(rowViews, in: .top)
        rowViews.forEach { $0.widthAnchor.constraint(equalTo: rowsStack.widthAnchor).isActive = true }

        cogButton.image = Self.cogImage(editing: state.isEditing, label: dependencies.strings.editCities)
        field.isHidden = !state.isEditing
        field.isEnabled = !state.isFull
        field.placeholderString = state.isFull
            ? String(format: dependencies.strings.cityLimit, WorldClockState.cityLimit) : dependencies.strings.addCity
        if field.stringValue != state.query {
            field.stringValue = state.query
        }
        let suggestionViews = state.suggestions.enumerated().map { index, city in
            let zone = city.timeZone!
            let isDaytime = worldClock.isDaytime(at: now, in: zone)
            return SuggestionView(label: labeler.label(for: city), time: worldClock.time(at: now, in: zone),
                                  isDaytime: isDaytime, periodLabel: periodLabel(isDaytime: isDaytime),
                                  isHighlighted: index == state.highlighted) { [weak self] in self?.apply(.add(city)) }
        }
        timeShift.show(shift: state.shift, now: dependencies.strings.now)
        suggestionsStack.setViews(suggestionViews, in: .top)
        // An empty stack has no height of its own, so left in the layout it would leave the
        // spare room to be handed out differently each time, and the clock would shift.
        suggestionsStack.isHidden = suggestionViews.isEmpty
        suggestionViews.forEach { $0.widthAnchor.constraint(equalTo: suggestionsStack.widthAnchor).isActive = true }
        onContentChange?()
    }

    /// What the clocks show: now, or this time of day on the day picked, moved by the slider.
    private var moment: ClockMoment {
        ClockMoment(now: dependencies.clock.now(), day: shownDay, shiftMinutes: state.shift,
                    calendar: dependencies.calendar)
    }

    /// The current location stands for no city in the menu bar.
    private func isChosen(_ row: WorldClockRow) -> Bool {
        row.isCurrentLocation ? dependencies.menuBarCity.city == nil : row.city == dependencies.menuBarCity.city
    }

    private func periodLabel(isDaytime: Bool) -> String {
        isDaytime ? dependencies.strings.daytime : dependencies.strings.nighttime
    }

    private static func cogImage(editing: Bool, label: String) -> NSImage {
        let configuration = NSImage.SymbolConfiguration(pointSize: cogPointSize, weight: .semibold)
        return NSImage(systemSymbolName: editing ? editingCogSymbol : cogSymbol, accessibilityDescription: label)!
            .withSymbolConfiguration(configuration)!
    }
}

import AppKit
import CalendarCore

/// Fonts, sizes and symbols shared by the world clock's rows and suggestions.
enum WorldClockStyle {
    static let cityFont = NSFont.systemFont(ofSize: 13)
    static let timeFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    /// The current location stands out from the cities.
    static let currentLocationFont = NSFont.boldSystemFont(ofSize: 13)
    static let currentLocationTimeFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .bold)
    static let shiftFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
    /// Wide enough for "−12:00" or the longest word for now, so the slider never jumps.
    static let shiftButtonWidth: CGFloat = 64
    /// A tick on the slider every this many hours.
    static let shiftTickHours = 3
    static let weekdayFont = NSFont.systemFont(ofSize: 11)
    static let removeSymbol = "minus.circle.fill"
    static let removePointSize: CGFloat = 12
    static let buttonSide: CGFloat = 16
    static let itemSpacing: CGFloat = 6
    static let suggestionHeight: CGFloat = 20
    static let suggestionPadding: CGFloat = 6
    static let suggestionCornerRadius: CGFloat = 4
    /// A city's name stretches to push its time to the right, before anything else does. The
    /// name stretching, rather than an empty view between them, saves the gap either side of
    /// that view, which is room a long name needs.
    static let nameHugging = NSLayoutConstraint.Priority(1)
    static let sunSymbol = "sun.max.fill"
    static let moonSymbol = "moon.fill"
    static let periodPointSize: CGFloat = 11
    static let sunColor = NSColor.systemOrange
    static let moonColor = NSColor.systemIndigo
    /// Wide enough for either symbol, so times line up whether it is day or night.
    static let periodWidth: CGFloat = 14
    /// The time zone's code follows the name, quieter: "Perth (AWST)", "Hanoi (GMT+7)".
    static let zoneCodeFormat = "(%@)"
    static let zoneCodeFont = NSFont.systemFont(ofSize: 11)
    static let zoneCodeColor = NSColor.secondaryLabelColor
    /// The letters sit closer to the name than the other parts of a row do.
    static let zoneCodeSpacing: CGFloat = 3
    /// A public holiday's name sits under the city's, small and in a quieter red.
    static let holidayFont = NSFont.systemFont(ofSize: 11, weight: .medium)
    /// A long holiday name is cut short, with the whole name in its tooltip, rather than
    /// widening the popover: just below the priority the popover's fitted size is worked out at.
    static let holidayCompression = NSLayoutConstraint.Priority(NSLayoutConstraint.Priority.fittingSizeCompression.rawValue - 1)

    static func label(_ text: String, font: NSFont, color: NSColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = font
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail
        return label
    }

    /// A sun by day or a moon by night, beside a time. Tinted to match the text on a highlight.
    static func periodIcon(isDaytime: Bool, description: String, highlightColor: NSColor? = nil) -> NSImageView {
        let configuration = NSImage.SymbolConfiguration(pointSize: periodPointSize, weight: .regular)
        let image = NSImage(systemSymbolName: isDaytime ? sunSymbol : moonSymbol, accessibilityDescription: description)!
            .withSymbolConfiguration(configuration)!
        let view = NSImageView(image: image)
        view.contentTintColor = highlightColor ?? (isDaytime ? sunColor : moonColor)
        view.toolTip = description
        view.widthAnchor.constraint(equalToConstant: periodWidth).isActive = true
        return view
    }
}

/// One city on the world clock: a radio button that puts it in the menu bar, an optional remove
/// button, the name with its time zone and under it any public holiday, and on the right a sun or
/// moon and the time.
final class WorldClockRowView: NSStackView {
    /// On for the one city the menu bar shows, or for the current location when it shows none.
    let chooseButton: NSButton
    let nameLabel: NSTextField
    /// The time zone's code, "(AWST)" or "(GMT+7)". Cities only: the current location is not a city.
    let zoneCodeLabel: NSTextField?
    /// Only on a public holiday there: its name, also in the tooltip in case it is cut short.
    let holidayLabel: NSTextField?
    let timeLabel: NSTextField
    let periodIcon: NSImageView
    /// The weekday, shown only when it is not today here.
    let weekdayLabel: NSTextField?
    /// Only while editing.
    let removeButton: NSButton?
    /// Holds the current location's name in line with the cities while they show remove buttons.
    let removeGap: NSView?

    /// The current location is bold and has no remove button.
    init(row: WorldClockRow, name: String, periodLabel: String, removeLabel: String?, target: AnyObject?,
         removeAction: Selector?, tag: Int, isChosen: Bool = false, chooseLabel: String = "", chooseAction: Selector? = nil) {
        let isCurrent = row.isCurrentLocation
        chooseButton = NSButton(radioButtonWithTitle: "", target: target, action: chooseAction)
        chooseButton.controlSize = .small
        chooseButton.state = isChosen ? .on : .off
        chooseButton.tag = tag
        chooseButton.toolTip = chooseLabel
        chooseButton.setAccessibilityLabel("\(chooseLabel): \(row.city.name)")
        let nameFont = isCurrent ? WorldClockStyle.currentLocationFont : WorldClockStyle.cityFont
        nameLabel = WorldClockStyle.label(name, font: nameFont, color: .labelColor)
        zoneCodeLabel = (isCurrent ? nil : row.zoneCode).map {
            WorldClockStyle.label(String(format: WorldClockStyle.zoneCodeFormat, $0), font: WorldClockStyle.zoneCodeFont,
                                  color: WorldClockStyle.zoneCodeColor)
        }
        holidayLabel = row.holiday.map { holiday in
            let label = WorldClockStyle.label(holiday, font: WorldClockStyle.holidayFont, color: Palette.holidayName)
            label.toolTip = holiday
            label.setContentCompressionResistancePriority(WorldClockStyle.holidayCompression, for: .horizontal)
            return label
        }
        timeLabel = WorldClockStyle.label(row.time, font: isCurrent ? WorldClockStyle.currentLocationTimeFont
                                                                    : WorldClockStyle.timeFont, color: .labelColor)
        periodIcon = WorldClockStyle.periodIcon(isDaytime: row.isDaytime, description: periodLabel)
        weekdayLabel = row.weekday.map {
            WorldClockStyle.label($0, font: WorldClockStyle.weekdayFont, color: .secondaryLabelColor)
        }
        removeButton = (isCurrent ? nil : removeLabel).map { label in
            let description = "\(label) \(row.city.name)"
            let configuration = NSImage.SymbolConfiguration(pointSize: WorldClockStyle.removePointSize, weight: .regular)
            let image = NSImage(systemSymbolName: WorldClockStyle.removeSymbol, accessibilityDescription: description)!
                .withSymbolConfiguration(configuration)!
            let button = NSButton(image: image, target: target, action: removeAction)
            button.isBordered = false
            button.contentTintColor = .systemRed
            button.toolTip = description
            button.tag = tag
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: WorldClockStyle.buttonSide),
                button.heightAnchor.constraint(equalToConstant: WorldClockStyle.buttonSide),
            ])
            return button
        }
        removeGap = (isCurrent && removeLabel != nil) ? NSView() : nil
        super.init(frame: .zero)
        removeGap?.widthAnchor.constraint(equalToConstant: WorldClockStyle.buttonSide).isActive = true
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // The name and its letters stretch together, so the letters sit right after the name,
        // with any holiday underneath.
        let nameLine = NSStackView(views: [nameLabel] + [zoneCodeLabel].compactMap { $0 })
        nameLine.spacing = WorldClockStyle.zoneCodeSpacing
        let nameGroup = NSStackView(views: [nameLine] + [holidayLabel].compactMap { $0 })
        nameGroup.orientation = .vertical
        nameGroup.alignment = .leading
        nameGroup.spacing = 0
        nameGroup.setHuggingPriority(WorldClockStyle.nameHugging, for: .horizontal)
        let views: [NSView?] = [chooseButton, removeButton ?? removeGap, nameGroup, weekdayLabel, periodIcon, timeLabel]
        for view in views.compactMap({ $0 }) {
            addArrangedSubview(view)
        }
        spacing = WorldClockStyle.itemSpacing
    }

    /// Rows are built in code, never from a nib.
    required init?(coder: NSCoder) {
        return nil
    }
}

/// A city the add field found, named with its country, with a sun or moon and its time. Click it,
/// or highlight it with the arrow keys and press Return.
final class SuggestionView: NSView {
    let nameLabel: NSTextField
    let timeLabel: NSTextField
    let periodIcon: NSImageView
    let isHighlighted: Bool
    private let onPick: () -> Void

    init(label: String, time: String, isDaytime: Bool, periodLabel: String, isHighlighted: Bool,
         onPick: @escaping () -> Void) {
        let color: NSColor = isHighlighted ? Palette.textColor(.today) : .labelColor
        nameLabel = WorldClockStyle.label(label, font: WorldClockStyle.cityFont, color: color)
        periodIcon = WorldClockStyle.periodIcon(isDaytime: isDaytime, description: periodLabel,
                                                highlightColor: isHighlighted ? color : nil)
        timeLabel = WorldClockStyle.label(time, font: WorldClockStyle.timeFont,
                                          color: isHighlighted ? color : .secondaryLabelColor)
        self.isHighlighted = isHighlighted
        self.onPick = onPick
        super.init(frame: .zero)
        nameLabel.setContentHuggingPriority(WorldClockStyle.nameHugging, for: .horizontal)
        let row = NSStackView(views: [nameLabel, periodIcon, timeLabel])
        row.spacing = WorldClockStyle.itemSpacing
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        let padding = WorldClockStyle.suggestionPadding
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: WorldClockStyle.suggestionHeight),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: padding),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -padding),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    /// Suggestions are built in code, never from a nib.
    required init?(coder: NSCoder) {
        return nil
    }

    override func draw(_ dirtyRect: NSRect) {
        guard isHighlighted else { return }
        Palette.today.setFill()
        let radius = WorldClockStyle.suggestionCornerRadius
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
    }

    override func mouseDown(with event: NSEvent) {
        onPick()
    }
}

/// Under the cities: a slider that moves every clock up to twelve hours either way from now, a
/// button that copies the times as text, and a button that says how far the clocks have moved
/// and brings them back to now when clicked.
final class TimeShiftView: NSStackView {
    /// Both sides of now.
    static let sides = 2
    static let copySymbol = "doc.on.doc"
    static let copiedSymbol = "checkmark"
    static let copyPointSize: CGFloat = 11

    let slider: NSSlider
    let copyButton: NSButton
    let nowButton: NSButton
    private let copyDescription: String
    private let copiedDescription: String

    init(strings: AppStrings, target: AnyObject, sliderAction: Selector, copyAction: Selector, nowAction: Selector) {
        let description = strings.shiftTime
        let limit = Double(WorldClockState.shiftLimit)
        slider = NSSlider(value: 0, minValue: -limit, maxValue: limit, target: target, action: sliderAction)
        copyButton = NSButton(image: Self.symbol(Self.copySymbol, description: strings.copyTimes),
                              target: target, action: copyAction)
        nowButton = NSButton(title: "", target: target, action: nowAction)
        copyDescription = strings.copyTimes
        copiedDescription = strings.copied
        super.init(frame: .zero)
        copyButton.isBordered = false
        copyButton.contentTintColor = .secondaryLabelColor
        copyButton.toolTip = copyDescription
        copyButton.widthAnchor.constraint(equalToConstant: WorldClockStyle.buttonSide).isActive = true
        slider.controlSize = .small
        slider.isContinuous = true
        slider.numberOfTickMarks = WorldClockState.shiftHours * Self.sides / WorldClockStyle.shiftTickHours + 1
        slider.toolTip = description
        slider.setAccessibilityLabel(description)
        nowButton.isBordered = false
        nowButton.font = WorldClockStyle.shiftFont
        nowButton.alignment = .right
        nowButton.widthAnchor.constraint(equalToConstant: WorldClockStyle.shiftButtonWidth).isActive = true
        addArrangedSubview(slider)
        addArrangedSubview(copyButton)
        addArrangedSubview(nowButton)
        spacing = WorldClockStyle.itemSpacing
    }

    /// The slider is built in code, never from a nib.
    required init?(coder: NSCoder) {
        return nil
    }

    /// The copy button turns into a tick until the clocks next change.
    func showCopied() {
        copyButton.image = Self.symbol(Self.copiedSymbol, description: copiedDescription)
        copyButton.toolTip = copiedDescription
    }

    func show(shift: Int, now: String) {
        copyButton.image = Self.symbol(Self.copySymbol, description: copyDescription)
        copyButton.toolTip = copyDescription
        slider.integerValue = shift
        nowButton.title = TimeShiftLabel(shift: shift, now: now).text
        nowButton.isEnabled = shift != 0
        nowButton.toolTip = shift != 0 ? now : nil
    }

    private static func symbol(_ name: String, description: String) -> NSImage {
        let configuration = NSImage.SymbolConfiguration(pointSize: copyPointSize, weight: .semibold)
        return NSImage(systemSymbolName: name, accessibilityDescription: description)!
            .withSymbolConfiguration(configuration)!
    }
}

import AppKit
import CalendarCore

/// Fonts, sizes and symbols shared by the world clock's rows and suggestions.
enum WorldClockStyle {
    static let cityFont = NSFont.systemFont(ofSize: 13)
    static let timeFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    static let weekdayFont = NSFont.systemFont(ofSize: 11)
    static let removeSymbol = "minus.circle.fill"
    static let removePointSize: CGFloat = 12
    static let buttonSide: CGFloat = 16
    static let itemSpacing: CGFloat = 6
    static let suggestionHeight: CGFloat = 20
    static let suggestionPadding: CGFloat = 6
    static let suggestionCornerRadius: CGFloat = 4
    /// The gap between a city and its time gives way before anything else does.
    static let spacerHugging = NSLayoutConstraint.Priority(1)

    static func label(_ text: String, font: NSFont, color: NSColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = font
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail
        return label
    }
}

/// One city on the world clock: an optional remove button, the name, and the time on the right.
final class WorldClockRowView: NSStackView {
    let nameLabel: NSTextField
    let timeLabel: NSTextField
    /// The weekday, shown only when it is not today here.
    let weekdayLabel: NSTextField?
    /// Only while editing.
    let removeButton: NSButton?

    init(row: WorldClockRow, removeLabel: String?, target: AnyObject?, removeAction: Selector?, tag: Int) {
        nameLabel = WorldClockStyle.label(row.city.name, font: WorldClockStyle.cityFont, color: .labelColor)
        timeLabel = WorldClockStyle.label(row.time, font: WorldClockStyle.timeFont, color: .labelColor)
        weekdayLabel = row.weekday.map {
            WorldClockStyle.label($0, font: WorldClockStyle.weekdayFont, color: .secondaryLabelColor)
        }
        removeButton = removeLabel.map { label in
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
        super.init(frame: .zero)
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let spacer = NSView()
        spacer.setContentHuggingPriority(WorldClockStyle.spacerHugging, for: .horizontal)
        let views: [NSView?] = [removeButton, nameLabel, spacer, weekdayLabel, timeLabel]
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

/// A city the add field found. Click it, or highlight it with the arrow keys and press Return.
final class SuggestionView: NSView {
    let nameLabel: NSTextField
    let timeLabel: NSTextField
    let isHighlighted: Bool
    private let onPick: () -> Void

    init(city: City, time: String, isHighlighted: Bool, onPick: @escaping () -> Void) {
        let color: NSColor = isHighlighted ? Palette.textColor(.today) : .labelColor
        nameLabel = WorldClockStyle.label(city.name, font: WorldClockStyle.cityFont, color: color)
        timeLabel = WorldClockStyle.label(time, font: WorldClockStyle.timeFont,
                                          color: isHighlighted ? color : .secondaryLabelColor)
        self.isHighlighted = isHighlighted
        self.onPick = onPick
        super.init(frame: .zero)
        let row = NSStackView(views: [nameLabel, NSView(), timeLabel])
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

// Draws the Mac App Store screenshots: the real popover (world clock and calendar), rendered
// at high resolution under a menu bar, with a caption, in every language the app speaks.
//
// Usage: swift run StoreScreenshotTool <output folder> [<readme folder>]
// With a second folder it also writes the bare English popovers the README shows.
// It needs a debug build (the default for `swift run`) for the @testable import.
import AppKit
import CalendarCore
@testable import DateBarKit

/// The largest size the Mac App Store takes, in pixels.
let canvasPixels = NSSize(width: 2880, height: 1800)
/// Points to pixels, as on a Retina screen.
let canvasScale: CGFloat = 2
/// How much bigger than life the menu bar and calendar are drawn, so they read at store size.
let zoom: CGFloat = 1.55
let menuBarHeight: CGFloat = 24
/// The size macOS draws menu bar text at, and the gap it leaves between an icon and its title.
let menuBarFontSize: CGFloat = 13
let menuBarTitleGap: CGFloat = 4
let popoverCornerRadius: CGFloat = 10
let arrowSize = NSSize(width: 18, height: 9)
/// The icon sits this far in from the right of the menu bar, as if a few others sat beside it.
let iconInset: CGFloat = 420
let captionFontSize: CGFloat = 56
let captionInset: CGFloat = 110
/// Any day will do. This one is fictional and only picks which month is on show.
let shownDay = DateComponents(year: 2027, month: 5, day: 13, hour: 12)
/// The two dates clicked to show off the day count.
let rangeEnds = [Day(year: 2027, month: 5, day: 10), Day(year: 2027, month: 5, day: 21)]
/// The time zone the screenshots are taken in, which the world clock's current location row
/// shows. Fictional, and picked to sit between the default cities.
let shownTimeZone = TimeZone(identifier: "America/Chicago")!
/// The screenshots never copy anything, but the world clock needs somewhere it could copy to.
let screenshotPasteboard = "DateBarStoreScreenshots"
/// Where on the command line the optional README folder goes.
let readmeArgument = 2
/// Typed into the add field to show the suggestions.
let typedCity = "Tok"

struct FixedClock: Clock {
    let date: Date
    func now() -> Date { date }
}

/// Starts from the default cities and forgets any changes.
final class DefaultCities: CityStore {
    func load() -> [City]? { nil }
    func save(_ cities: [City]) {}
}

/// The day the screenshots count down to. Fictional, a few weeks after the shown day.
let countdownDay = Day(year: 2027, month: 6, day: 4)

/// The screenshots always count down to the same day, and never keep a change.
final class ShownCountdown: CountdownStore {
    func load() -> Day? { countdownDay }
    func save(_ day: Day?) {}
}

/// The screenshots are still pictures, so the clock never needs to tick.
final class StillTicker: Ticking {
    func start(_ tick: @escaping @MainActor () -> Void) {}
}

/// What the popover is doing in a shot.
enum Scene {
    case dayCount
    case addingCity
    case months
}

struct Shot {
    let name: String
    let dark: Bool
    let scene: Scene
    let caption: KeyPath<Captions, String>
}

struct Captions {
    let dayCount: String
    let addCity: String
    let months: String
    let dark: String
}

/// App Store Connect locale, app language, region for the calendar, and the captions.
let languages: [(store: String, app: String, locale: String, captions: Captions)] = [
    ("en-GB", "en", "en_GB", Captions(
        dayCount: "Count the days between any two dates", addCity: "Add any city to your world clock",
        months: "Click the month to see the whole year", dark: "Follows light and dark mode")),
    ("de-DE", "de", "de_DE", Captions(
        dayCount: "Zählt die Tage zwischen zwei Daten", addCity: "Beliebige Städte zur Weltuhr hinzufügen",
        months: "Ein Klick auf den Monat zeigt das ganze Jahr", dark: "Passt sich dem hellen und dunklen Modus an")),
    ("fr-FR", "fr", "fr_FR", Captions(
        dayCount: "Comptez les jours entre deux dates", addCity: "Ajoutez n’importe quelle ville à l’horloge mondiale",
        months: "Cliquez sur le mois pour voir toute l’année", dark: "Suit le mode clair et le mode sombre")),
    ("es-ES", "es", "es_ES", Captions(
        dayCount: "Cuenta los días entre dos fechas", addCity: "Añade cualquier ciudad al reloj mundial",
        months: "Haz clic en el mes para ver todo el año", dark: "Se adapta al modo claro y al oscuro")),
    ("nl-NL", "nl", "nl_NL", Captions(
        dayCount: "Tel de dagen tussen twee datums", addCity: "Voeg elke stad toe aan de wereldklok",
        months: "Klik op de maand om het hele jaar te zien", dark: "Volgt de lichte en donkere modus")),
    ("da", "da", "da_DK", Captions(
        dayCount: "Tæl dagene mellem to datoer", addCity: "Tilføj enhver by til verdensuret",
        months: "Klik på måneden for at se hele året", dark: "Følger lys og mørk tilstand")),
]

let shots = [
    Shot(name: "1-day-count", dark: false, scene: .dayCount, caption: \.dayCount),
    Shot(name: "2-world-clock", dark: false, scene: .addingCity, caption: \.addCity),
    Shot(name: "3-months", dark: false, scene: .months, caption: \.months),
    Shot(name: "4-dark", dark: true, scene: .dayCount, caption: \.dark),
]

/// The README's bare popovers: file name, light or dark, and what is on show.
let readmeShots: [(name: String, dark: Bool, scene: Scene)] = [
    ("day-count-light", false, .dayCount), ("day-count-dark", true, .dayCount),
    ("world-clock-light", false, .addingCity), ("world-clock-dark", true, .addingCity),
    ("months-light", false, .months), ("months-dark", true, .months),
]

struct Palette {
    let backgroundTop: NSColor
    let backgroundBottom: NSColor
    let menuBar: NSColor
    let ink: NSColor
    let popover: NSColor

    static let light = Palette(
        backgroundTop: NSColor(srgbRed: 0.62, green: 0.78, blue: 0.98, alpha: 1),
        backgroundBottom: NSColor(srgbRed: 0.93, green: 0.95, blue: 0.99, alpha: 1),
        menuBar: NSColor(white: 1, alpha: 0.55), ink: .black, popover: NSColor(white: 0.97, alpha: 1))
    static let dark = Palette(
        backgroundTop: NSColor(srgbRed: 0.05, green: 0.09, blue: 0.22, alpha: 1),
        backgroundBottom: NSColor(srgbRed: 0.13, green: 0.16, blue: 0.27, alpha: 1),
        menuBar: NSColor(white: 0, alpha: 0.35), ink: .white, popover: NSColor(white: 0.16, alpha: 1))
}

@MainActor
func popoverImage(scene: Scene, strings: AppStrings, calendar: Calendar, appearance: NSAppearance,
                  pixelScale: CGFloat = zoom * canvasScale) -> NSBitmapImageRep {
    let clock = FixedClock(date: calendar.date(from: shownDay)!)
    let holidays = HolidayBook(language: AppStrings.byLanguage.first { $0.value == strings }!.key)
    let calendarController = CalendarViewController(clock: clock, calendar: calendar, strings: strings,
                                                    countdown: CountdownKeeper(store: ShownCountdown()),
                                                    holidays: holidays)
    let worldClock = WorldClockViewController(dependencies: .init(
        clock: clock, calendar: calendar, strings: strings,
        catalogue: .standard(knownIdentifiers: TimeZone.knownTimeZoneIdentifiers),
        store: DefaultCities(), ticker: StillTicker(), pasteboard: NSPasteboard(name: .init(screenshotPasteboard)),
        holidays: holidays))
    let controller = PopoverContentViewController(worldClock: worldClock, calendar: calendarController)
    let view = controller.view
    // The view takes its light or dark look from the window it sits in.
    let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    window.appearance = appearance
    window.contentView = view
    switch scene {
    case .dayCount:
        for day in rangeEnds {
            calendarController.gridView(calendarController.grid, didRequest: .select(day))
        }
    case .addingCity:
        worldClock.cogClicked()
        worldClock.field.stringValue = typedCity
        worldClock.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification))
    case .months:
        calendarController.gridView(calendarController.grid, didRequest: .showMonths)
    }
    view.layoutSubtreeIfNeeded()
    view.setFrameSize(view.fittingSize)
    view.layoutSubtreeIfNeeded()
    let size = view.bounds.size
    let sharp = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * pixelScale),
                                 pixelsHigh: Int(size.height * pixelScale), bitsPerSample: 8,
                                 samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    sharp.size = size
    appearance.performAsCurrentDrawingAppearance {
        view.cacheDisplay(in: view.bounds, to: sharp)
    }
    return sharp
}

@MainActor
func render(shot: Shot, strings: AppStrings, calendar: Calendar, caption: String) -> Data {
    let palette = shot.dark ? Palette.dark : Palette.light
    let appearance = NSAppearance(named: shot.dark ? .darkAqua : .aqua)!
    let calendarRep = popoverImage(scene: shot.scene, strings: strings, calendar: calendar, appearance: appearance)

    let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvasPixels.width),
                                  pixelsHigh: Int(canvasPixels.height), bitsPerSample: 8, samplesPerPixel: 4,
                                  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    let size = NSSize(width: canvasPixels.width / canvasScale, height: canvasPixels.height / canvasScale)
    canvas.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: canvas)
    appearance.performAsCurrentDrawingAppearance {
        let bounds = NSRect(origin: .zero, size: size)
        NSGradient(starting: palette.backgroundBottom, ending: palette.backgroundTop)!.draw(in: bounds, angle: 90)

        // Menu bar, with the app's icon in it.
        let barHeight = menuBarHeight * zoom
        let bar = NSRect(x: 0, y: size.height - barHeight, width: size.width, height: barHeight)
        palette.menuBar.setFill()
        bar.fill()
        let icon = StatusIconRenderer.makeImage(description: strings.calendar)
        let iconSize = NSSize(width: icon.size.width * zoom, height: icon.size.height * zoom)
        let iconRect = NSRect(x: size.width - iconInset - iconSize.width / 2, y: bar.midY - iconSize.height / 2,
                              width: iconSize.width, height: iconSize.height)
        let tinted = NSImage(size: iconSize, flipped: false) { rect in
            icon.draw(in: rect)
            palette.ink.setFill()
            rect.fill(using: .sourceAtop)
            return true
        }
        tinted.draw(in: iconRect)
        // The countdown beside the icon, as the menu bar shows it.
        let today = Day(calendar.date(from: shownDay)!, calendar: calendar)
        let countdown = CountdownLabel(countdown: Countdown(target: countdownDay), today: today, strings: strings,
                                       calendar: calendar)!
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.menuBarFont(ofSize: menuBarFontSize * zoom), .foregroundColor: palette.ink,
        ]
        let title = countdown.title as NSString
        let titleSize = title.size(withAttributes: titleAttributes)
        title.draw(at: NSPoint(x: iconRect.maxX + menuBarTitleGap * zoom, y: bar.midY - titleSize.height / 2),
                   withAttributes: titleAttributes)

        // The popover hanging from the icon.
        let content = NSSize(width: calendarRep.size.width * zoom, height: calendarRep.size.height * zoom)
        let arrow = NSSize(width: arrowSize.width * zoom, height: arrowSize.height * zoom)
        let top = bar.minY - 4 * zoom
        let body = NSRect(x: iconRect.midX - content.width / 2, y: top - arrow.height - content.height,
                          width: content.width, height: content.height)
        let shape = NSBezierPath(roundedRect: body, xRadius: popoverCornerRadius * zoom, yRadius: popoverCornerRadius * zoom)
        let point = NSBezierPath()
        point.move(to: NSPoint(x: iconRect.midX - arrow.width / 2, y: body.maxY - 1))
        point.line(to: NSPoint(x: iconRect.midX, y: top))
        point.line(to: NSPoint(x: iconRect.midX + arrow.width / 2, y: body.maxY - 1))
        point.close()
        shape.append(point)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor(white: 0, alpha: 0.35)
        shadow.shadowBlurRadius = 30
        shadow.shadowOffset = NSSize(width: 0, height: -10)
        shadow.set()
        palette.popover.setFill()
        shape.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: body, xRadius: popoverCornerRadius * zoom, yRadius: popoverCornerRadius * zoom).addClip()
        // A bare draw(in:) copies, transparency and all, which would punch a hole in the popover.
        calendarRep.draw(in: body, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        NSGraphicsContext.restoreGraphicsState()

        // Caption, to the left of the popover.
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .left
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: captionFontSize, weight: .bold),
            .foregroundColor: palette.ink,
            .paragraphStyle: paragraph,
        ]
        let captionWidth = body.minX - captionInset * 2
        let text = NSAttributedString(string: caption, attributes: attributes)
        let textSize = text.boundingRect(with: NSSize(width: captionWidth, height: size.height),
                                         options: [.usesLineFragmentOrigin]).size
        text.draw(with: NSRect(x: captionInset, y: body.midY - textSize.height / 2,
                               width: captionWidth, height: textSize.height),
                  options: [.usesLineFragmentOrigin])
    }
    NSGraphicsContext.restoreGraphicsState()
    return canvas.representation(using: .png, properties: [:])!
}

/// A bare popover for the README, on the popover's own background colour.
@MainActor
func renderReadme(dark: Bool, scene: Scene, calendar: Calendar) -> Data {
    let palette = dark ? Palette.dark : Palette.light
    let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
    let content = popoverImage(scene: scene, strings: .english, calendar: calendar, appearance: appearance,
                               pixelScale: canvasScale)
    let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: content.pixelsWide,
                                  pixelsHigh: content.pixelsHigh, bitsPerSample: 8, samplesPerPixel: 4,
                                  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    canvas.size = content.size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: canvas)
    appearance.performAsCurrentDrawingAppearance {
        let bounds = NSRect(origin: .zero, size: content.size)
        palette.popover.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: popoverCornerRadius, yRadius: popoverCornerRadius).fill()
        content.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
    NSGraphicsContext.restoreGraphicsState()
    return canvas.representation(using: .png, properties: [:])!
}

MainActor.assumeIsolated {
    let output = URL(fileURLWithPath: CommandLine.arguments[1])
    for language in languages {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: language.locale)
        calendar.timeZone = shownTimeZone
        let strings = AppStrings.byLanguage[language.app]!
        let folder = output.appendingPathComponent(language.store)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for shot in shots {
            let png = render(shot: shot, strings: strings, calendar: calendar,
                             caption: language.captions[keyPath: shot.caption])
            try! png.write(to: folder.appendingPathComponent("\(shot.name).png"))
        }
    }

    if CommandLine.arguments.indices.contains(readmeArgument) {
        let readme = URL(fileURLWithPath: CommandLine.arguments[readmeArgument])
        try! FileManager.default.createDirectory(at: readme, withIntermediateDirectories: true)
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_GB")
        calendar.timeZone = shownTimeZone
        for shot in readmeShots {
            try! renderReadme(dark: shot.dark, scene: shot.scene, calendar: calendar)
                .write(to: readme.appendingPathComponent("\(shot.name).png"))
        }
    }
}

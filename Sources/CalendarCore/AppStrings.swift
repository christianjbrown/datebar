import Foundation

/// A noun with its singular and plural, for counts like "1 day" and "12 days".
/// Every supported language puts the number first and needs only these two forms.
public struct PluralNoun: Equatable {
    public let one: String
    public let other: String

    public init(one: String, other: String) {
        self.one = one
        self.other = other
    }

    /// "1,234 days", with the digits grouped for the locale (the user's own when nil).
    public func counted(_ count: Int, locale: Locale?) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = locale
        return "\(formatter.string(from: NSNumber(value: count))!) \(count == 1 ? one : other)"
    }
}

/// The app's own words. Dates, month and weekday names come from the system calendar's
/// locale instead, so they follow the user's region.
public struct AppStrings: Equatable {
    public let calendar: String
    public let previous: String
    public let next: String
    public let launchAtLogin: String
    public let quit: String
    public let launchAtLoginFailed: String
    public let launchAtLoginQuestion: String
    public let launchAtLoginQuestionDetail: String
    public let yes: String
    public let no: String
    public let worldClock: String
    public let editCities: String
    public let addCity: String
    public let remove: String
    public let rangeHint: String
    public let rangePending: String
    public let days: PluralNoun
    public let nights: PluralNoun
    public let weekdays: PluralNoun
    /// The weekdays that are not public holidays, shown only when there are holidays to take off.
    public let workDays: PluralNoun
    /// Read out for the sun beside a city's time.
    public let daytime: String
    /// Read out for the moon beside a city's time.
    public let nighttime: String
    /// The bold row on the world clock for the user's own time zone.
    public let currentLocation: String
    /// The slider's button while the clocks show the real time; clicking it when they do not
    /// brings them back.
    public let now: String
    /// Read out for the slider that moves every clock forwards or back.
    public let shiftTime: String
    /// The button beside the slider that copies every clock's time as text.
    public let copyTimes: String
    /// Read out once the times are copied.
    public let copied: String
    /// The calendar's right-click menu item that starts a countdown to a day: "Count Down to %@".
    public let countDownTo: String
    /// The calendar's right-click menu item that ends the countdown.
    public let stopCountdown: String
    /// The countdown's tooltip, "15 nights until 25 December": the nights, then the day.
    public let until: String
    /// The countdown in the menu bar on the day itself.
    public let today: String
    /// Under the calendar while there is no countdown.
    public let countdownHint: String
    /// The tooltip on the countdown under the calendar.
    public let countdownChangeHint: String
    /// In the add field once the world clock is full: "Up to %d cities".
    public let cityLimit: String
    /// The radio button beside each city that puts its time in the menu bar.
    public let showInMenuBar: String

    /// Sits between the counts.
    public static let summarySeparator = " · "
    /// Holds each count together, "11 work days", so a line that wraps breaks only between them.
    public static let nonBreakingSpace = "\u{00A0}"
    static let space = " "

    /// "12 days · 11 nights · 8 weekdays", then "· 7 work days" when a holiday falls on one of
    /// the weekdays.
    public func summary(_ count: DayCount, locale: Locale?) -> String {
        let parts = [days.counted(count.days, locale: locale), nights.counted(count.nights, locale: locale),
                     weekdays.counted(count.weekdays, locale: locale)]
        let work = count.hasHolidays ? [workDays.counted(count.workDays, locale: locale)] : []
        return (parts + work).map { $0.replacingOccurrences(of: Self.space, with: Self.nonBreakingSpace) }
            .joined(separator: Self.summarySeparator)
    }

    public static let english = AppStrings(
        calendar: "Calendar", previous: "Previous", next: "Next",
        launchAtLogin: "Launch at Login", quit: "Quit DateBar",
        launchAtLoginFailed: "Could not change Launch at Login",
        launchAtLoginQuestion: "Open DateBar when you log in?",
        launchAtLoginQuestionDetail: "You can change this later by right-clicking the calendar in the menu bar.",
        yes: "Yes", no: "No",
        worldClock: "World Clock", editCities: "Edit Cities", addCity: "Add a city", remove: "Remove",
        rangeHint: "Click two dates to count days", rangePending: "Now click the end date",
        days: PluralNoun(one: "day", other: "days"), nights: PluralNoun(one: "night", other: "nights"),
        weekdays: PluralNoun(one: "weekday", other: "weekdays"),
        workDays: PluralNoun(one: "work day", other: "work days"),
        daytime: "Daytime", nighttime: "Night-time",
        currentLocation: "Current location", now: "Now", shiftTime: "Move the clocks forwards or back",
        copyTimes: "Copy the times to share", copied: "Copied",
        countDownTo: "Count Down to %@", stopCountdown: "Stop Counting Down", until: "%@ until %@", today: "Today",
        countdownHint: "Right-click a date to count down",
        countdownChangeHint: "Right-click a date to change or stop the countdown",
        cityLimit: "Up to %d cities",
        showInMenuBar: "Show in the menu bar")

    public static let german = AppStrings(
        calendar: "Kalender", previous: "Zurück", next: "Weiter",
        launchAtLogin: "Beim Anmelden öffnen", quit: "DateBar beenden",
        launchAtLoginFailed: "„Beim Anmelden öffnen“ konnte nicht geändert werden",
        launchAtLoginQuestion: "DateBar beim Anmelden öffnen?",
        launchAtLoginQuestionDetail: "Das lässt sich später per Rechtsklick auf den Kalender in der Menüleiste ändern.",
        yes: "Ja", no: "Nein",
        worldClock: "Weltuhr", editCities: "Städte bearbeiten", addCity: "Stadt hinzufügen", remove: "Entfernen",
        rangeHint: "Zum Zählen zwei Daten anklicken", rangePending: "Jetzt das Enddatum anklicken",
        days: PluralNoun(one: "Tag", other: "Tage"), nights: PluralNoun(one: "Nacht", other: "Nächte"),
        weekdays: PluralNoun(one: "Wochentag", other: "Wochentage"),
        workDays: PluralNoun(one: "Arbeitstag", other: "Arbeitstage"),
        daytime: "Tag", nighttime: "Nacht",
        currentLocation: "Aktueller Ort", now: "Jetzt", shiftTime: "Uhren vor- oder zurückstellen",
        copyTimes: "Zeiten zum Teilen kopieren", copied: "Kopiert",
        countDownTo: "Countdown bis %@", stopCountdown: "Countdown beenden", until: "%@ bis %@", today: "Heute",
        countdownHint: "Rechtsklick für einen Countdown",
        countdownChangeHint: "Rechtsklick auf ein Datum, um den Countdown zu ändern oder zu beenden",
        cityLimit: "Bis zu %d Städte",
        showInMenuBar: "In der Menüleiste zeigen")

    public static let french = AppStrings(
        calendar: "Calendrier", previous: "Précédent", next: "Suivant",
        launchAtLogin: "Ouvrir à la connexion", quit: "Quitter DateBar",
        launchAtLoginFailed: "Impossible de modifier « Ouvrir à la connexion »",
        launchAtLoginQuestion: "Ouvrir DateBar à la connexion ?",
        launchAtLoginQuestionDetail: "Vous pourrez modifier ce choix plus tard en cliquant avec le bouton droit sur le calendrier dans la barre des menus.",
        yes: "Oui", no: "Non",
        worldClock: "Horloge mondiale", editCities: "Modifier les villes", addCity: "Ajouter une ville",
        remove: "Supprimer",
        rangeHint: "Cliquez deux dates pour compter", rangePending: "Cliquez sur la date de fin",
        days: PluralNoun(one: "jour", other: "jours"), nights: PluralNoun(one: "nuit", other: "nuits"),
        weekdays: PluralNoun(one: "jour de semaine", other: "jours de semaine"),
        workDays: PluralNoun(one: "jour ouvré", other: "jours ouvrés"),
        daytime: "Jour", nighttime: "Nuit",
        currentLocation: "Position actuelle", now: "Maintenant", shiftTime: "Avancer ou reculer les horloges",
        copyTimes: "Copier les heures à partager", copied: "Copié",
        countDownTo: "Compte à rebours jusqu’au %@", stopCountdown: "Arrêter le compte à rebours",
        until: "%@ avant le %@", today: "Aujourd’hui",
        countdownHint: "Clic droit : compte à rebours",
        countdownChangeHint: "Clic droit sur une date pour modifier ou arrêter le compte à rebours",
        cityLimit: "Jusqu’à %d villes",
        showInMenuBar: "Afficher dans la barre des menus")

    public static let spanish = AppStrings(
        calendar: "Calendario", previous: "Anterior", next: "Siguiente",
        launchAtLogin: "Abrir al iniciar sesión", quit: "Salir de DateBar",
        launchAtLoginFailed: "No se ha podido cambiar «Abrir al iniciar sesión»",
        launchAtLoginQuestion: "¿Abrir DateBar al iniciar sesión?",
        launchAtLoginQuestionDetail: "Puedes cambiarlo más tarde haciendo clic con el botón derecho en el calendario de la barra de menús.",
        yes: "Sí", no: "No",
        worldClock: "Reloj mundial", editCities: "Editar ciudades", addCity: "Añadir una ciudad", remove: "Eliminar",
        rangeHint: "Pulsa dos fechas para contarlas", rangePending: "Ahora pulsa la fecha final",
        days: PluralNoun(one: "día", other: "días"),
        nights: PluralNoun(one: "noche", other: "noches"),
        weekdays: PluralNoun(one: "día entre semana", other: "días entre semana"),
        workDays: PluralNoun(one: "día laborable", other: "días laborables"),
        daytime: "Día", nighttime: "Noche",
        currentLocation: "Ubicación actual", now: "Ahora", shiftTime: "Adelantar o atrasar los relojes",
        copyTimes: "Copiar las horas para compartir", copied: "Copiado",
        countDownTo: "Cuenta atrás hasta el %@", stopCountdown: "Detener la cuenta atrás", until: "%@ hasta el %@",
        today: "Hoy",
        countdownHint: "Clic derecho para cuenta atrás",
        countdownChangeHint: "Clic derecho en una fecha para cambiar o detener la cuenta atrás",
        cityLimit: "Hasta %d ciudades",
        showInMenuBar: "Mostrar en la barra de menús")

    public static let dutch = AppStrings(
        calendar: "Kalender", previous: "Vorige", next: "Volgende",
        launchAtLogin: "Open bij inloggen", quit: "Stop DateBar",
        launchAtLoginFailed: "Kan ‘Open bij inloggen’ niet wijzigen",
        launchAtLoginQuestion: "DateBar openen bij inloggen?",
        launchAtLoginQuestionDetail: "Je kunt dit later wijzigen door met de rechtermuisknop op de kalender in de menubalk te klikken.",
        yes: "Ja", no: "Nee",
        worldClock: "Wereldklok", editCities: "Steden wijzigen", addCity: "Stad toevoegen", remove: "Verwijder",
        rangeHint: "Klik twee datums om te tellen", rangePending: "Klik nu op de einddatum",
        days: PluralNoun(one: "dag", other: "dagen"), nights: PluralNoun(one: "nacht", other: "nachten"),
        weekdays: PluralNoun(one: "weekdag", other: "weekdagen"),
        workDays: PluralNoun(one: "werkdag", other: "werkdagen"),
        daytime: "Dag", nighttime: "Nacht",
        currentLocation: "Huidige locatie", now: "Nu", shiftTime: "Klokken vooruit of terug zetten",
        copyTimes: "Tijden kopiëren om te delen", copied: "Gekopieerd",
        countDownTo: "Aftellen tot %@", stopCountdown: "Stop met aftellen", until: "%@ tot %@", today: "Vandaag",
        countdownHint: "Rechtsklik om af te tellen",
        countdownChangeHint: "Rechtsklik op een datum om het aftellen te wijzigen of te stoppen",
        cityLimit: "Maximaal %d steden",
        showInMenuBar: "Toon in de menubalk")

    public static let danish = AppStrings(
        calendar: "Kalender", previous: "Forrige", next: "Næste",
        launchAtLogin: "Åbn ved login", quit: "Slut DateBar",
        launchAtLoginFailed: "Kunne ikke ændre “Åbn ved login”",
        launchAtLoginQuestion: "Åbn DateBar ved login?",
        launchAtLoginQuestionDetail: "Du kan ændre det senere ved at højreklikke på kalenderen i menulinjen.",
        yes: "Ja", no: "Nej",
        worldClock: "Verdensur", editCities: "Rediger byer", addCity: "Tilføj en by", remove: "Fjern",
        rangeHint: "Klik på to datoer for at tælle", rangePending: "Klik nu på slutdatoen",
        days: PluralNoun(one: "dag", other: "dage"), nights: PluralNoun(one: "nat", other: "nætter"),
        weekdays: PluralNoun(one: "hverdag", other: "hverdage"),
        workDays: PluralNoun(one: "arbejdsdag", other: "arbejdsdage"),
        daytime: "Dag", nighttime: "Nat",
        currentLocation: "Nuværende placering", now: "Nu", shiftTime: "Stil urene frem eller tilbage",
        copyTimes: "Kopiér tiderne til deling", copied: "Kopieret",
        countDownTo: "Tæl ned til %@", stopCountdown: "Stop nedtælling", until: "%@ til %@", today: "I dag",
        countdownHint: "Højreklik for at tælle ned",
        countdownChangeHint: "Højreklik på en dato for at ændre eller stoppe nedtællingen",
        cityLimit: "Op til %d byer",
        showInMenuBar: "Vis i menulinjen")

    /// Supported languages by ISO 639-1 code. Adding a language is one entry here.
    public static let byLanguage: [String: AppStrings] = [
        "en": english, "de": german, "fr": french, "es": spanish, "nl": dutch, "da": danish,
    ]

    static let englishCode = "en"
    /// The two letters of a language code: "de" of "de-DE".
    static let languageCodeLength = 2

    /// Picks the first supported language from the user's preferred languages
    /// (such as "de-DE" or "fr-CA"), or English.
    public static func preferred(_ languages: [String]) -> AppStrings {
        byLanguage[preferredLanguage(languages)]!
    }

    /// The code of the language preferred() picks: "de" for ["de-DE"].
    public static func preferredLanguage(_ languages: [String]) -> String {
        languages.map { String($0.prefix(languageCodeLength)) }.first { byLanguage[$0] != nil } ?? englishCode
    }
}

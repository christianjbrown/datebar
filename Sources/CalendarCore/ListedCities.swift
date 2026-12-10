import Foundation

extension CityCatalogue {
    /// Well-known cities that no time zone is named after, or that are spelt differently in
    /// the time zone database ("Sao_Paulo", "Zurich"), each with the zone it keeps time by.
    static let listed: [City] = City.defaults + [
        // North America
        ("San Jose", "America/Los_Angeles"), ("San Diego", "America/Los_Angeles"),
        ("Seattle", "America/Los_Angeles"), ("Portland", "America/Los_Angeles"),
        ("Las Vegas", "America/Los_Angeles"), ("Sacramento", "America/Los_Angeles"),
        ("Salt Lake City", "America/Denver"), ("Austin", "America/Chicago"), ("Dallas", "America/Chicago"),
        ("Houston", "America/Chicago"), ("San Antonio", "America/Chicago"), ("Minneapolis", "America/Chicago"),
        ("New Orleans", "America/Chicago"), ("Nashville", "America/Chicago"), ("St. Louis", "America/Chicago"),
        ("Kansas City", "America/Chicago"), ("Atlanta", "America/New_York"), ("Miami", "America/New_York"),
        ("Boston", "America/New_York"), ("Washington, D.C.", "America/New_York"),
        ("Philadelphia", "America/New_York"), ("Pittsburgh", "America/New_York"),
        ("Orlando", "America/New_York"), ("Charlotte", "America/New_York"), ("Baltimore", "America/New_York"),
        ("Montreal", "America/Toronto"), ("Ottawa", "America/Toronto"), ("Quebec City", "America/Toronto"),
        ("Calgary", "America/Edmonton"), ("Guadalajara", "America/Mexico_City"), ("Cancún", "America/Cancun"),
        // South America
        ("Rio de Janeiro", "America/Sao_Paulo"), ("Brasília", "America/Sao_Paulo"),
        ("Bogotá", "America/Bogota"), ("Medellín", "America/Bogota"), ("Asunción", "America/Asuncion"),
        ("Córdoba", "America/Argentina/Cordoba"),
        // Europe
        ("Zürich", "Europe/Zurich"), ("Geneva", "Europe/Zurich"), ("Basel", "Europe/Zurich"),
        ("Munich", "Europe/Berlin"), ("Frankfurt", "Europe/Berlin"), ("Hamburg", "Europe/Berlin"),
        ("Cologne", "Europe/Berlin"), ("Düsseldorf", "Europe/Berlin"), ("Stuttgart", "Europe/Berlin"),
        ("Barcelona", "Europe/Madrid"), ("Valencia", "Europe/Madrid"), ("Seville", "Europe/Madrid"),
        ("Milan", "Europe/Rome"), ("Venice", "Europe/Rome"), ("Florence", "Europe/Rome"), ("Naples", "Europe/Rome"),
        ("Manchester", "Europe/London"), ("Birmingham", "Europe/London"), ("Edinburgh", "Europe/London"),
        ("Glasgow", "Europe/London"), ("Liverpool", "Europe/London"), ("Bristol", "Europe/London"),
        ("Cardiff", "Europe/London"), ("Cork", "Europe/Dublin"), ("Porto", "Europe/Lisbon"),
        ("Lyon", "Europe/Paris"), ("Marseille", "Europe/Paris"), ("Nice", "Europe/Paris"),
        ("Toulouse", "Europe/Paris"), ("Bordeaux", "Europe/Paris"), ("Rotterdam", "Europe/Amsterdam"),
        ("The Hague", "Europe/Amsterdam"), ("Utrecht", "Europe/Amsterdam"), ("Antwerp", "Europe/Brussels"),
        ("Ghent", "Europe/Brussels"), ("Gothenburg", "Europe/Stockholm"), ("Malmö", "Europe/Stockholm"),
        ("Aarhus", "Europe/Copenhagen"), ("Odense", "Europe/Copenhagen"), ("Bergen", "Europe/Oslo"),
        ("Kraków", "Europe/Warsaw"), ("Gdańsk", "Europe/Warsaw"), ("Wrocław", "Europe/Warsaw"),
        ("Salzburg", "Europe/Vienna"), ("Brno", "Europe/Prague"), ("St Petersburg", "Europe/Moscow"),
        ("Kyiv", "Europe/Kiev"), ("Reykjavík", "Atlantic/Reykjavik"), ("Tel Aviv", "Asia/Jerusalem"),
        // Asia
        ("New Delhi", "Asia/Kolkata"), ("Delhi", "Asia/Kolkata"), ("Mumbai", "Asia/Kolkata"),
        ("Bengaluru", "Asia/Kolkata"), ("Chennai", "Asia/Kolkata"), ("Hyderabad", "Asia/Kolkata"),
        ("Pune", "Asia/Kolkata"), ("Beijing", "Asia/Shanghai"), ("Shenzhen", "Asia/Shanghai"),
        ("Guangzhou", "Asia/Shanghai"), ("Chengdu", "Asia/Shanghai"), ("Hangzhou", "Asia/Shanghai"),
        ("Osaka", "Asia/Tokyo"), ("Kyoto", "Asia/Tokyo"), ("Yokohama", "Asia/Tokyo"), ("Busan", "Asia/Seoul"),
        ("Abu Dhabi", "Asia/Dubai"), ("Doha", "Asia/Qatar"), ("Jeddah", "Asia/Riyadh"),
        ("Hanoi", "Asia/Ho_Chi_Minh"), ("Ho Chi Minh City", "Asia/Ho_Chi_Minh"), ("Phuket", "Asia/Bangkok"),
        ("Bali", "Asia/Makassar"), ("Lahore", "Asia/Karachi"), ("Islamabad", "Asia/Karachi"),
        ("Cebu", "Asia/Manila"), ("Penang", "Asia/Kuala_Lumpur"),
        // Oceania
        ("Canberra", "Australia/Sydney"), ("Gold Coast", "Australia/Brisbane"),
        ("Wellington", "Pacific/Auckland"), ("Christchurch", "Pacific/Auckland"),
        ("Queenstown", "Pacific/Auckland"),
        // Africa
        ("Cape Town", "Africa/Johannesburg"), ("Durban", "Africa/Johannesburg"),
        ("Pretoria", "Africa/Johannesburg"), ("Marrakesh", "Africa/Casablanca"), ("Abuja", "Africa/Lagos"),
    ].map { City(name: $0.0, timeZoneIdentifier: $0.1) }
}

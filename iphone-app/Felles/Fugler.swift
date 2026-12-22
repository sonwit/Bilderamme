import Foundation

/// Én art på dagen som vises.
struct Fugl: Codable, Identifiable, Hashable {
    let latin: String
    let norsk: String
    /// Klokkeslettene den ble hørt denne dagen, i rekkefølge.
    let tider: [String]
    /// Forrige dag den ble hørt, eller nil hvis dette er første gang.
    let forrige: String?
    /// Opptaket der den er sikrest, så lenge serveren har lyden (21 dager).
    let lydfil: String?
    /// Alle dagene den er hørt, og første dag.
    let antallDager: Int
    let forste: String
    /// Hvor mange opptak den er hørt i, time for time gjennom døgnet.
    let timer: [Int]
    /// De siste opptakene, nyeste først.
    let siste: [Hort]
    var id: String { latin }
    var slug: String { latin.lowercased().replacingOccurrences(of: " ", with: "-") }
}

struct Hort: Codable, Hashable, Identifiable {
    let dato: String
    let tid: String
    let sikkerhet: Double
    let lydfil: String?
    var id: String { dato + tid + (lydfil ?? "") }
}

struct Fugledag: Codable {
    let dato: String
    let fugler: [Fugl]
    let hentet: Date
}

/// Det vi trenger av svaret fra /api/fugler.
struct Logg: Decodable {
    struct Opptak: Decodable {
        let f: String
        let d: String
        let t: String
        let lyd: Bool
        let a: [Treff]
    }

    /// [latinsk navn, sikkerhet, antall vinduer]
    struct Treff: Decodable {
        let latin: String
        let sikkerhet: Double
        init(from decoder: Decoder) throws {
            var c = try decoder.unkeyedContainer()
            latin = try c.decode(String.self)
            sikkerhet = try c.decode(Double.self)
        }
    }

    struct Art: Decodable { let norsk: String }

    let opptak: [Opptak]
    let arter: [String: Art]

    /// Samme grense som dagsoversikten på serveren kaller sikker (SIKKER i dag.py).
    static let sikker = 0.5

    /// Den valgte dagen, ellers siste dag med fugl: i dag, eller i går før
    /// morgenens første opptak.
    func dag(_ valgt: String? = nil, naa: Date = .now) -> Fugledag {
        var treff: [String: [(opptak: Opptak, sikkerhet: Double)]] = [:]
        for o in opptak {
            for a in o.a where a.sikkerhet >= Self.sikker {
                treff[a.latin, default: []].append((o, a.sikkerhet))
            }
        }
        let dato = valgt ?? treff.values.joined().map(\.opptak.d).max() ?? ""
        let fugler = treff.compactMap { latin, alle -> Fugl? in
            let idag = alle.filter { $0.opptak.d == dato }
            guard !idag.isEmpty else { return nil }
            let dager = Set(alle.map(\.opptak.d))
            var timer = Array(repeating: 0, count: 24)
            for a in alle { if let t = Int(a.opptak.t.prefix(2)), t < 24 { timer[t] += 1 } }
            return Fugl(
                latin: latin,
                norsk: arter[latin]?.norsk ?? latin,
                tider: Set(idag.map(\.opptak.t)).sorted(),
                forrige: alle.map(\.opptak.d).filter { $0 < dato }.max(),
                lydfil: idag.filter(\.opptak.lyd).max { $0.sikkerhet < $1.sikkerhet }?.opptak.f,
                antallDager: dager.count,
                forste: dager.min() ?? dato,
                timer: timer,
                siste: alle.sorted { ($0.opptak.d, $0.opptak.t) > ($1.opptak.d, $1.opptak.t) }.prefix(20).map {
                    Hort(dato: $0.opptak.d, tid: $0.opptak.t, sikkerhet: $0.sikkerhet,
                         lydfil: $0.opptak.lyd ? $0.opptak.f : nil)
                }
            )
        }
        // Den som ble hørt sist, står øverst.
        .sorted { ($1.tider.last!, $0.norsk) < ($0.tider.last!, $1.norsk) }
        return Fugledag(dato: dato, fugler: fugler, hentet: naa)
    }

    /// Én art, sett fra den siste dagen den ble hørt.
    func fugl(_ latin: String) -> Fugl? {
        let sist = opptak.filter { $0.a.contains { $0.latin == latin && $0.sikkerhet >= Self.sikker } }.map(\.d).max()
        return sist.flatMap { dag($0).fugler.first { $0.latin == latin } }
    }
}

enum Dato {
    private static func formaterer(_ mal: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nb_NO")
        f.dateFormat = mal
        return f
    }

    static func iso(_ d: Date) -> String { formaterer("yyyy-MM-dd").string(from: d) }

    static func fra(_ iso: String) -> Date? { formaterer("yyyy-MM-dd").date(from: iso) }

    /// «i dag», «i går» eller «19. des.»
    static func kort(_ iso: String, naa: Date = .now) -> String {
        guard let d = fra(iso) else { return iso }
        let kal = Calendar.current
        let dager = kal.dateComponents([.day], from: kal.startOfDay(for: d), to: kal.startOfDay(for: naa)).day
        switch dager {
        case 0: return "i dag"
        case 1: return "i går"
        default: return formaterer("d. MMM").string(from: d)
        }
    }

    /// «27. juli 2026»
    static func lang(_ iso: String) -> String { fra(iso).map(formaterer("d. MMMM yyyy").string(from:)) ?? iso }

    /// «2026-12» -> «Desember 2026», eller «des.»
    static func maaned(_ m: String, kort: Bool = false) -> String {
        guard let d = fra(m + "-01") else { return m }
        let s = formaterer(kort ? "MMM" : "LLLL yyyy").string(from: d)
        return kort ? s : s.prefix(1).uppercased() + s.dropFirst()
    }

    static func klokke(_ d: Date) -> String { formaterer("HH:mm").string(from: d) }
}

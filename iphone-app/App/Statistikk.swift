import Foundation

/// Tallene for én måned, regnet ut av loggen. Måneder skrives «2026-12».
struct Statistikk {
    struct Art: Identifiable {
        let latin: String
        let norsk: String
        /// Opptak den er hørt i, og hvor mange dager de er fordelt på.
        let opptak: Int
        let dager: Int
        let forste: String
        let sist: String
        var id: String { latin }
        var slug: String { latin.lowercased().replacingOccurrences(of: " ", with: "-") }
    }

    let arter: [Art]
    /// Opptak med minst én sikker fugl.
    let opptak: Int
    let nye: [Art]
    let travlest: (dato: String, arter: Int)?
    let timer: [Int]

    init(_ logg: Logg, maaned: String) {
        let sikre = Self.sikre(logg).filter { $0.opptak.d.hasPrefix(maaned) }
        arter = Self.arter(logg, sikre)
        opptak = sikre.count
        // Den første måneden er alt nytt, og da sier listen ingenting.
        if maaned == Self.maaneder(logg).first?.maaned {
            nye = []
        } else {
            let forst = Dictionary(uniqueKeysWithValues: Self.arter(logg, Self.sikre(logg)).map { ($0.latin, $0.forste) })
            nye = arter.filter { forst[$0.latin] == $0.forste }.sorted { $0.forste < $1.forste }
        }
        travlest = Dictionary(grouping: sikre, by: \.opptak.d)
            .map { (dato: $0.key, arter: Set($0.value.flatMap(\.latin)).count) }
            .max { ($0.arter, $0.dato) < ($1.arter, $1.dato) }
        var t = Array(repeating: 0, count: 24)
        for s in sikre { if let time = Int(s.opptak.t.prefix(2)), time < 24 { t[time] += 1 } }
        timer = t
    }

    private typealias Sikkert = (opptak: Logg.Opptak, latin: Set<String>)

    private static func sikre(_ logg: Logg) -> [Sikkert] {
        logg.opptak.compactMap { o in
            let latin = Set(o.a.filter { $0.sikkerhet >= Logg.sikker }.map(\.latin))
            return latin.isEmpty || o.d.isEmpty ? nil : (o, latin)
        }
    }

    private static func arter(_ logg: Logg, _ sikre: [Sikkert]) -> [Art] {
        var datoer: [String: [String]] = [:]
        for s in sikre { for l in s.latin { datoer[l, default: []].append(s.opptak.d) } }
        return datoer.map { latin, d in
            Art(latin: latin, norsk: logg.arter[latin]?.norsk ?? latin,
                opptak: d.count, dager: Set(d).count, forste: d.min()!, sist: d.max()!)
        }
        .sorted { ($1.opptak, $1.dager, $0.norsk) < ($0.opptak, $0.dager, $1.norsk) }
    }

    /// Antall arter i hver måned, eldste først.
    static func maaneder(_ logg: Logg) -> [(maaned: String, arter: Int)] {
        Dictionary(grouping: sikre(logg)) { String($0.opptak.d.prefix(7)) }
            .map { ($0.key, Set($0.value.flatMap(\.latin)).count) }
            .sorted { $0.0 < $1.0 }
    }

    /// Faste gjester som har vært stille i over en måned. Hørt minst fem
    /// dager, ellers blir listen full av arter som bare fløy forbi.
    static func borte(_ logg: Logg, naa: Date = .now) -> [Art] {
        let grense = Dato.iso(Calendar.current.date(byAdding: .day, value: -30, to: naa)!)
        return arter(logg, sikre(logg)).filter { $0.dager >= 5 && $0.sist < grense }.sorted { $0.sist > $1.sist }
    }
}

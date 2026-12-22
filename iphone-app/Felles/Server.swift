import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

enum Serverfeil: LocalizedError {
    case ikkeSattOpp, feilToken, status(Int)
    var errorDescription: String? {
        switch self {
        case .ikkeSattOpp: "Legg inn adressen til serveren."
        case .feilToken: "Serveren godtok ikke tokenet."
        case .status(let n): "Serveren svarte med feil \(n)."
        }
    }
}

enum Server {
    private static let dagfil = Oppsett.mappe.appending(path: "dag.json")
    private static let bilder = Oppsett.mappe.appending(path: "bilder")

    static func hent(_ sti: String, frist: TimeInterval = 15) async throws -> Data {
        guard let rot = Oppsett.adresse else { throw Serverfeil.ikkeSattOpp }
        var r = URLRequest(url: rot.appending(path: sti), timeoutInterval: frist)
        let token = Oppsett.token
        if !token.isEmpty { r.setValue(token, forHTTPHeaderField: "X-Token") }
        let (data, svar) = try await URLSession.shared.data(for: r)
        switch (svar as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200: return data
        case 401: throw Serverfeil.feilToken
        case let n: throw Serverfeil.status(n)
        }
    }

    /// Henter siste dag og bildene som mangler, og lagrer begge til widgeten.
    static func oppdater() async throws -> Fugledag { try await hentLogg().dag() }

    /// Hele loggen, så appen kan bla i dagene. Widgeten får siste dag.
    static func hentLogg() async throws -> Logg {
        let logg = try JSONDecoder().decode(Logg.self, from: await hent("api/fugler"))
        let dag = logg.dag()
        await hentBilder(dag.fugler)
        try JSONEncoder().encode(dag).write(to: dagfil, options: .atomic)
        return logg
    }

    static func hentBilder(_ fugler: [Fugl]) async {
        try? FileManager.default.createDirectory(at: bilder, withIntermediateDirectories: true)
        await withTaskGroup(of: Void.self) { g in
            for f in fugler where !FileManager.default.fileExists(atPath: bildefil(f).path) {
                g.addTask {
                    // Ikke alle arter har tegning. Da svarer serveren 404, og vi viser et merke.
                    guard let data = try? await hent("plansje/\(f.slug).png"),
                          let lite = forminsk(data) else { return }
                    try? lite.write(to: bildefil(f), options: .atomic)
                }
            }
        }
    }

    static func lagret() -> Fugledag? {
        (try? Data(contentsOf: dagfil)).flatMap { try? JSONDecoder().decode(Fugledag.self, from: $0) }
    }

    static func bilde(_ f: Fugl) -> UIImage? { UIImage(contentsOfFile: bildefil(f).path) }

    private static func bildefil(_ f: Fugl) -> URL { bilder.appending(path: f.slug + ".png") }

    /// En widget får bare rundt 30 MB minne, så bildene lagres små.
    private static func forminsk(_ data: Data) -> Data? {
        let valg: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 300,
        ]
        guard let kilde = CGImageSourceCreateWithData(data as CFData, nil),
              let lite = CGImageSourceCreateThumbnailAtIndex(kilde, 0, valg as CFDictionary) else { return nil }
        return UIImage(cgImage: lite).pngData()
    }
}

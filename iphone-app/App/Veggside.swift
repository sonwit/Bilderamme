import SwiftUI

/// Bildet på rammen: det nyeste i arkivet på serveren, eller det siste fra valgt dag.
struct Veggbilde: Codable {
    let name: String
    let subject: String
    let when: String

    private struct Arkiv: Decodable { let images: [Veggbilde] }

    var fil: URL { URL.cachesDirectory.appending(path: "vegg-" + name) }
    var dato: String { String(when.prefix(10)) }

    /// Det nyeste bildet fra forrige gang, så fanen ikke er tom uten nett.
    static func lagret() -> Veggbilde? {
        guard let data = UserDefaults.standard.data(forKey: "vegg"),
              let v = try? JSONDecoder().decode(Veggbilde.self, from: data),
              FileManager.default.fileExists(atPath: v.fil.path) else { return nil }
        return v
    }

    /// Hele arkivet, nyeste først.
    static func arkiv() async throws -> [Veggbilde] {
        try JSONDecoder().decode(Arkiv.self, from: await Server.hent("api/images")).images
    }

    /// Bildet er på flere MB, så det hentes bare én gang. iOS rydder i mappen ved behov.
    func last() async throws {
        if FileManager.default.fileExists(atPath: fil.path) { return }
        try await Server.hent("arkiv/\(name)", frist: 60).write(to: fil, options: .atomic)
    }
}

struct Veggside: View {
    let runde: Int
    @Binding var visOppsett: Bool
    @EnvironmentObject private var dagvalg: Dagvalg
    @State private var arkiv: [Veggbilde]?
    @State private var vegg = Veggbilde.lagret()
    @State private var feil: String?
    @State private var henter = false
    @State private var fullskjerm = prove("-fullskjerm")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Dagvelger()
                    if let feil { Text(feil).foregroundStyle(.red) }
                    if let vegg, let bilde = UIImage(contentsOfFile: vegg.fil.path) {
                        Button { fullskjerm = true } label: {
                            Image(uiImage: bilde).resizable().scaledToFit()
                                .clipShape(.rect(cornerRadius: 12))
                                .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(vegg.subject), vis i full skjerm")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(vegg.subject).font(.headline)
                            Text(tid(vegg.when)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding()
            }
            .overlay {
                if vegg == nil, feil == nil {
                    if henter { ProgressView() } else { ContentUnavailableView(dagvalg.valgt == nil ? "Ikke noe bilde ennå" : "Ikke noe bilde denne dagen", systemImage: "photo.artframe") }
                }
            }
            .navigationTitle("Veggen")
            .toolbar { Button("Server", systemImage: "gearshape") { visOppsett = true } }
            .refreshable { await hent() }
            .fullScreenCover(isPresented: $fullskjerm) {
                if let vegg { Fullskjerm(fil: vegg.fil, tittel: vegg.subject) }
            }
        }
        .task(id: runde) { if runde > 0 { await hent() } }
        .task(id: dagvalg.valgt) { await vis() }
    }

    /// «2026-12-22 09:37» -> «I dag 09:37»
    private func tid(_ s: String) -> String {
        let deler = s.split(separator: " ")
        guard deler.count == 2 else { return s }
        let dag = Dato.kort(String(deler[0]))
        return dag.prefix(1).uppercased() + dag.dropFirst() + " " + deler[1]
    }

    private func hent() async {
        do {
            let ny = try await Veggbilde.arkiv()
            arkiv = ny
            dagvalg.finnes(fra: ny.last?.dato)
            await vis()
            // Fugleloggen går lenger tilbake enn arkivet kan gjøre, og styrer
            // hvor langt det går an å bla.
            if dagvalg.logg == nil { _ = try? await dagvalg.hentLogg() }
        } catch where Task.isCancelled {
            return
        } catch {
            feil = error.localizedDescription
        }
    }

    private func vis() async {
        let valgt = dagvalg.valgt
        guard let arkiv else {
            if valgt != nil { vegg = nil }
            return
        }
        guard let ny = valgt.map({ d in arkiv.first { $0.dato == d } }) ?? arkiv.first else {
            vegg = nil
            feil = nil
            return
        }
        if vegg?.dato != ny.dato { vegg = nil }
        henter = true
        defer { henter = false }
        do {
            try await ny.last()
            // Brukeren kan ha bladd videre mens bildet ble hentet.
            guard valgt == dagvalg.valgt else { return }
            vegg = ny
            feil = nil
            if valgt == nil { UserDefaults.standard.set(try JSONEncoder().encode(ny), forKey: "vegg") }
        } catch where Task.isCancelled {
            return
        } catch {
            feil = error.localizedDescription
        }
    }
}

import SwiftUI

/// Bildet på rammen: det nyeste i arkivet på serveren.
struct Veggbilde: Codable {
    let name: String
    let subject: String
    let when: String

    private struct Arkiv: Decodable { let images: [Veggbilde] }

    private static let mappe = URL.cachesDirectory.appending(path: "vegg")
    var fil: URL { Self.mappe.appending(path: name) }

    static func lagret() -> Veggbilde? {
        guard let data = UserDefaults.standard.data(forKey: "vegg"),
              let v = try? JSONDecoder().decode(Veggbilde.self, from: data),
              FileManager.default.fileExists(atPath: v.fil.path) else { return nil }
        return v
    }

    static func hent() async throws -> Veggbilde? {
        let arkiv = try JSONDecoder().decode(Arkiv.self, from: await Server.hent("api/images"))
        guard let ny = arkiv.images.first else { return nil }
        // Bildet er på flere MB, så det hentes bare når det er et annet enn sist.
        if !FileManager.default.fileExists(atPath: ny.fil.path) {
            let data = try await Server.hent("arkiv/\(ny.name)", frist: 60)
            try? FileManager.default.removeItem(at: mappe)
            try FileManager.default.createDirectory(at: mappe, withIntermediateDirectories: true)
            try data.write(to: ny.fil, options: .atomic)
        }
        UserDefaults.standard.set(try JSONEncoder().encode(ny), forKey: "vegg")
        return ny
    }
}

struct Veggside: View {
    let runde: Int
    @Binding var visOppsett: Bool
    @State private var vegg = Veggbilde.lagret()
    @State private var feil: String?
    @State private var henter = false
    @State private var fullskjerm = prove("-fullskjerm")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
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
                    if henter { ProgressView() } else { ContentUnavailableView("Ikke noe bilde ennå", systemImage: "photo.artframe") }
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
    }

    /// «2026-12-22 09:37» -> «I dag 09:37»
    private func tid(_ s: String) -> String {
        let deler = s.split(separator: " ")
        guard deler.count == 2 else { return s }
        let dag = Dato.kort(String(deler[0]))
        return dag.prefix(1).uppercased() + dag.dropFirst() + " " + deler[1]
    }

    private func hent() async {
        henter = true
        defer { henter = false }
        do {
            vegg = try await Veggbilde.hent()
            feil = nil
        } catch where Task.isCancelled {
            return
        } catch {
            feil = error.localizedDescription
        }
    }
}

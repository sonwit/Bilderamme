import SwiftUI
import WidgetKit

@main
struct FuglerApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if CommandLine.arguments.contains("-widgeter") { Widgetprove() } else { Rot() }
            #else
            Rot()
            #endif
        }
    }
}

/// Startargumenter til skjermbilder i simulatoren. Alltid av i ferdige bygg.
func prove(_ argument: String) -> Bool {
    #if DEBUG
    CommandLine.arguments.contains(argument)
    #else
    false
    #endif
}

struct Rot: View {
    @Environment(\.scenePhase) private var fase
    @State private var fane = prove("-fugler") ? 1 : prove("-statistikk") ? 2 : 0
    @State private var visOppsett = Oppsett.adresse == nil
    /// Økes når fanene skal hente på nytt: appen åpnes, eller serveren er endret.
    @State private var runde = 0
    @StateObject private var dagvalg = Dagvalg()

    var body: some View {
        TabView(selection: $fane) {
            Tab("Veggen", systemImage: "photo.artframe", value: 0) {
                Veggside(runde: runde, visOppsett: $visOppsett)
            }
            Tab("Fugler", systemImage: "bird", value: 1) {
                Fugleside(runde: runde, visOppsett: $visOppsett)
            }
            Tab("Statistikk", systemImage: "chart.bar.xaxis", value: 2) {
                Statistikkside(runde: runde)
            }
        }
        .environmentObject(dagvalg)
        .tint(.green)
        .sheet(isPresented: $visOppsett) { runde += 1 } content: { Oppsettside() }
        .onChange(of: fase, initial: true) { forrige, ny in
            if prove("-lyd") { NSLog("PROVE fase: \(ny), spiller: \(Spiller.felles.fil ?? "nei")") }
            if ny == .active, !visOppsett { runde += 1 }
            // Bare når appen forlates. Startet fra widgeten er den i bakgrunnen
            // hele tiden, og da skal lyden få spille ferdig.
            if ny == .background, forrige != .background {
                Spiller.felles.pause()
                if prove("-lyd") { NSLog("PROVE pause: spiller \(Spiller.felles.spilles ? "fortsatt" : "ikke")") }
            }
        }
        .onChange(of: fane) { Spiller.felles.pause() }
        .onChange(of: dagvalg.valgt) { Spiller.felles.pause() }
    }
}

struct Fugleside: View {
    let runde: Int
    @Binding var visOppsett: Bool
    @ObservedObject private var spiller = Spiller.felles
    @EnvironmentObject private var dagvalg: Dagvalg
    @State private var dag = Server.lagret()
    @State private var feil: String?
    @State private var sti = prove("-detalj") ? Array((Server.lagret()?.fugler ?? []).prefix(1)) : []

    var body: some View {
        NavigationStack(path: $sti) {
            List {
                Section { Dagvelger().listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
                if let feil { Text(feil).foregroundStyle(.red) }
                ForEach(dag?.fugler ?? []) { f in
                    NavigationLink(value: f) { HStack(spacing: 14) {
                        Fuglebilde(slug: f.slug, side: 84)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(f.norsk).font(.headline)
                            Text(f.latin).font(.subheadline).italic().foregroundStyle(.secondary)
                            Text("Hørt \(f.tider.formatted(.list(type: .and).locale(Locale(identifier: "nb_NO"))))").font(.footnote)
                            Text(f.forrige.map { "Før det \(Dato.kort($0))" } ?? "Første gang i hagen")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Spillknapp(fugl: f, spiller: f.lydfil != nil && spiller.fil == f.lydfil, side: 44)
                    } }
                }
            }
            .overlay {
                if dag?.fugler.isEmpty ?? true, feil == nil {
                    ContentUnavailableView(dagvalg.valgt == nil ? "Ingen fugler ennå" : "Ingen fugler hørt denne dagen", systemImage: "bird")
                }
            }
            .navigationDestination(for: Fugl.self) { Detaljside(fugl: $0) }
            .navigationTitle(dag.flatMap { $0.dato.isEmpty ? nil : "Fugler \(Dato.kort($0.dato))" } ?? "Fugler")
            .toolbar { Button("Server", systemImage: "gearshape") { visOppsett = true } }
            .refreshable { await hent() }
        }
        .task(id: runde) { if runde > 0 { await hent() } }
        .task(id: dagvalg.valgt) { await vis() }
    }

    /// Viser den valgte dagen fra loggen vi alt har hentet.
    private func vis() async {
        let valgt = dagvalg.valgt
        guard let logg = dagvalg.logg else {
            // Uten logg har vi bare siste dag, og den skal ikke stå under feil dato.
            dag = valgt == nil ? Server.lagret() : nil
            return
        }
        let ny = logg.dag(valgt)
        await Server.hentBilder(ny.fugler.map(\.slug))
        // Brukeren kan ha bladd videre mens bildene ble hentet.
        if valgt == dagvalg.valgt { dag = ny }
    }

    private func hent() async {
        do {
            _ = try await dagvalg.hentLogg()
            await vis()
            feil = nil
            if prove("-lyd"), let fil = dag?.fugler.first?.lydfil { try await Spiller.felles.veksle(fil) }
        } catch where Task.isCancelled {
            return
        } catch {
            feil = error.localizedDescription
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}

struct Oppsettside: View {
    @Environment(\.dismiss) private var lukk
    @State private var adresse = Oppsett.lager.string(forKey: "adresse") ?? ""
    @State private var token = Oppsett.token

    var body: some View {
        NavigationStack {
            Form {
                Section("Adresse") {
                    TextField("192.168.1.10:8090", text: $adresse)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section {
                    SecureField("Token", text: $token)
                } header: { Text("Token") } footer: {
                    Text("FRAME_TOKEN fra frame_server.env på serveren. Lagres i nøkkelringen på telefonen.")
                }
            }
            .navigationTitle("Server")
            .toolbar {
                Button("Lagre") {
                    Oppsett.settAdresse(adresse)
                    Oppsett.token = token.trimmingCharacters(in: .whitespacesAndNewlines)
                    lukk()
                }
                .disabled(adresse.isEmpty)
            }
        }
    }
}

#if DEBUG
/// Widgetene i sann størrelse, til skjermbilder i simulatoren: start appen med -widgeter.
struct Widgetprove: View {
    @State private var dag: Fugledag?
    var body: some View {
        VStack(spacing: 14) {
            ForEach([WidgetFamily.systemSmall, .systemMedium, .systemLarge], id: \.self) { f in
                Widgetvisning(dag: dag, feil: nil, naa: .now, familie: f)
                    .padding(16)
                    .frame(width: f == .systemSmall ? 158 : 338, height: f == .systemLarge ? 354 : 158)
                    .background(.background, in: .rect(cornerRadius: 24))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.gray.opacity(0.35))
        .tint(.green)
        .task {
            let miljo = ProcessInfo.processInfo.environment
            if let a = miljo["FUGL_ADRESSE"] { Oppsett.settAdresse(a) }
            if let t = miljo["FUGL_TOKEN"] { Oppsett.token = t }
            do { dag = try await Server.oppdater() } catch { NSLog("PROVE feil: %@", "\(error)") }
            guard prove("-spill"), let fil = dag?.fugler.first?.lydfil else { return }
            do {
                _ = try await SpillFugl(fil: fil).perform()
                dag = Server.lagret()
                NSLog("PROVE spiller: %@", String(describing: Spiller.spillesNaa()))
                try await Task.sleep(for: .seconds(6))
                NSLog("PROVE etter slutt: %@", String(describing: Spiller.felles.fil))
            } catch { NSLog("PROVE feil: %@", "\(error)") }
        }
    }
}
#endif

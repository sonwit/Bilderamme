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

struct Rot: View {
    @Environment(\.scenePhase) private var fase
    @State private var fane = CommandLine.arguments.contains("-fugler") ? 1 : 0
    @State private var visOppsett = Oppsett.adresse == nil
    /// Økes når fanene skal hente på nytt: appen åpnes, eller serveren er endret.
    @State private var runde = 0

    var body: some View {
        TabView(selection: $fane) {
            Tab("Veggen", systemImage: "photo.artframe", value: 0) {
                Veggside(runde: runde, visOppsett: $visOppsett)
            }
            Tab("Fugler", systemImage: "bird", value: 1) {
                Fugleside(runde: runde, visOppsett: $visOppsett)
            }
        }
        .tint(.green)
        .sheet(isPresented: $visOppsett) { runde += 1 } content: { Oppsettside() }
        .onChange(of: fase, initial: true) { if fase == .active, !visOppsett { runde += 1 } }
    }
}

struct Fugleside: View {
    let runde: Int
    @Binding var visOppsett: Bool
    @ObservedObject private var spiller = Spiller.felles
    @State private var dag = Server.lagret()
    @State private var feil: String?

    var body: some View {
        NavigationStack {
            List {
                if let feil { Text(feil).foregroundStyle(.red) }
                ForEach(dag?.fugler ?? []) { f in
                    HStack(spacing: 14) {
                        Fuglebilde(fugl: f, side: 84)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(f.norsk).font(.headline)
                            Text(f.latin).font(.subheadline).italic().foregroundStyle(.secondary)
                            Text("Hørt \(f.tider.formatted(.list(type: .and).locale(Locale(identifier: "nb_NO"))))").font(.footnote)
                            Text(f.forrige.map { "Før det \(Dato.kort($0))" } ?? "Første gang i hagen")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Spillknapp(fugl: f, spiller: f.lydfil != nil && spiller.fil == f.lydfil, side: 44)
                    }
                }
            }
            .overlay {
                if dag?.fugler.isEmpty ?? true, feil == nil {
                    ContentUnavailableView("Ingen fugler ennå", systemImage: "bird")
                }
            }
            .navigationTitle(dag.map { "Fugler \(Dato.kort($0.dato))" } ?? "Fugler")
            .toolbar { Button("Server", systemImage: "gearshape") { visOppsett = true } }
            .refreshable { await hent() }
        }
        .task(id: runde) { if runde > 0 { await hent() } }
    }

    private func hent() async {
        do {
            dag = try await Server.oppdater()
            feil = nil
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
            guard CommandLine.arguments.contains("-spill"), let fil = dag?.fugler.first?.lydfil else { return }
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

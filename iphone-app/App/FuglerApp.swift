import SwiftUI
import WidgetKit

@main
struct FuglerApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if CommandLine.arguments.contains("-widgeter") { Widgetprove() } else { Hovedside() }
            #else
            Hovedside()
            #endif
        }
    }
}

struct Hovedside: View {
    @Environment(\.scenePhase) private var fase
    @ObservedObject private var spiller = Spiller.felles
    @State private var dag = Server.lagret()
    @State private var feil: String?
    @State private var visOppsett = Oppsett.adresse == nil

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
            .sheet(isPresented: $visOppsett) { Task { await hent() } } content: { Oppsettside() }
        }
        .tint(.green)
        .onChange(of: fase, initial: true) { if fase == .active, !visOppsett { Task { await hent() } } }
    }

    private func hent() async {
        do {
            dag = try await Server.oppdater()
            feil = nil
        } catch is CancellationError {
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

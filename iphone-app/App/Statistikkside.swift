import Charts
import SwiftUI

struct Statistikkside: View {
    let runde: Int
    @EnvironmentObject private var dagvalg: Dagvalg
    @State private var maaned = String(Dato.iso(.now).prefix(7))
    @State private var feil: String?
    /// Økes når nye småbilder er hentet, så radene tegnes på nytt.
    @State private var bilderunde = 0

    var body: some View {
        NavigationStack {
            ScrollViewReader { rull in List {
                if let feil { Text(feil).foregroundStyle(.red) }
                if let logg = dagvalg.logg { innhold(logg) }
            }
            .task(id: bilderunde) { if prove("-bunn") { rull.scrollTo("bunn", anchor: .bottom) } } }
            .overlay { if dagvalg.logg == nil, feil == nil { ProgressView() } }
            .navigationTitle("Statistikk")
            .navigationDestination(for: String.self) { latin in
                if let f = dagvalg.logg?.fugl(latin) { Detaljside(fugl: f) }
            }
            .refreshable { await hent() }
        }
        .task(id: runde) { if runde > 0 { await hent() } }
    }

    @ViewBuilder
    private func innhold(_ logg: Logg) -> some View {
        let s = Statistikk(logg, maaned: maaned)
        let alle = Statistikk.maaneder(logg)
        let borte = Statistikk.borte(logg)
        Section { maanedsvelger(alle.first?.maaned ?? maaned).listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
        if s.arter.isEmpty {
            Text("Ingen fugler hørt denne måneden").foregroundStyle(.secondary)
        } else {
            Section {
                LabeledContent("Arter", value: "\(s.arter.count)")
                LabeledContent("Opptak med fugl", value: "\(s.opptak)")
                if let t = s.travlest {
                    LabeledContent("Flest arter på én dag", value: "\(t.arter), \(Dato.kort(t.dato))")
                }
            }
            if !s.nye.isEmpty {
                Section("Nye i hagen") {
                    ForEach(s.nye) { a in rad(a, "Første gang \(Dato.kort(a.forste))") }
                }
            }
            Section("Oftest hørt") {
                ForEach(s.arter) { a in
                    rad(a, "\(a.opptak) opptak på \(a.dager) \(a.dager == 1 ? "dag" : "dager")",
                        andel: Double(a.opptak) / Double(s.arter[0].opptak))
                }
            }
            Section("Når på døgnet") { Dogngraf(timer: s.timer) }
        }
        Section("Arter per måned") {
            Chart(alle, id: \.maaned) { m in
                BarMark(x: .value("Måned", Dato.maaned(m.maaned, kort: true)), y: .value("Arter", m.arter))
                    .cornerRadius(4)
                    .opacity(m.maaned == maaned ? 1 : 0.4)
                    .annotation { Text("\(m.arter)").font(.caption2).foregroundStyle(.secondary) }
            }
            .chartYAxis(.hidden)
            .frame(height: 150)
            .id("bunn")
            .padding(.vertical, 6)
        }
        if !borte.isEmpty {
            Section("Ikke hørt på over en måned") {
                ForEach(borte) { a in rad(a, "Sist \(Dato.kort(a.sist))") }
            }
        }
    }

    private func rad(_ a: Statistikk.Art, _ tekst: String, andel: Double? = nil) -> some View {
        NavigationLink(value: a.latin) {
            HStack(spacing: 12) {
                Fuglebilde(slug: a.slug, side: 44).id("\(a.slug)-\(bilderunde)")
                VStack(alignment: .leading, spacing: 3) {
                    Text(a.norsk)
                    if let andel {
                        GeometryReader { g in
                            Capsule().fill(.tint).frame(width: max(4, g.size.width * andel))
                        }
                        .frame(height: 5)
                    }
                    Text(tekst).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func maanedsvelger(_ forste: String) -> some View {
        HStack(spacing: 8) {
            Pilknapp(ikon: "chevron.left", navn: "Forrige måned") { flytt(-1) }.disabled(maaned <= forste)
            Text(Dato.maaned(maaned)).font(.headline).frame(maxWidth: .infinity, minHeight: 44)
            Pilknapp(ikon: "chevron.right", navn: "Neste måned") { flytt(1) }.disabled(maaned >= Dato.iso(.now).prefix(7))
        }
    }

    private func flytt(_ n: Int) {
        guard let d = Dato.fra(maaned + "-01"), let ny = Calendar.current.date(byAdding: .month, value: n, to: d) else { return }
        maaned = String(Dato.iso(ny).prefix(7))
    }

    private func hent() async {
        do {
            let logg = try await dagvalg.hentLogg()
            feil = nil
            await Server.hentBilder(logg.arter.keys.map { $0.lowercased().replacingOccurrences(of: " ", with: "-") })
            bilderunde += 1
        } catch where Task.isCancelled {
            return
        } catch {
            feil = error.localizedDescription
        }
    }
}

struct Pilknapp: View {
    let ikon: String
    let navn: String
    let trykk: () -> Void

    var body: some View {
        Button(action: trykk) {
            Image(systemName: ikon).font(.headline).frame(width: 44, height: 44)
                .background(.tint.opacity(0.14), in: .circle)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(navn)
    }
}

/// Opptak time for time gjennom døgnet.
struct Dogngraf: View {
    let timer: [Int]

    var body: some View {
        Chart(Array(timer.enumerated()), id: \.offset) { time, antall in
            BarMark(x: .value("Time", Double(time) + 0.5), y: .value("Opptak", antall), width: 9)
                .cornerRadius(2)
        }
        .chartXScale(domain: 0...24)
        .chartXAxis {
            AxisMarks(values: [0, 6, 12, 18, 24]) { v in
                AxisGridLine()
                AxisValueLabel { if let t = v.as(Int.self) { Text(String(format: "%02d", t)) } }
            }
        }
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
        .frame(height: 130)
        .padding(.vertical, 6)
    }
}

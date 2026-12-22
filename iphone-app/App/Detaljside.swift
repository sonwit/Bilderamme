import Charts
import SwiftUI

/// Alt hagen vet om én art.
struct Detaljside: View {
    let fugl: Fugl
    @ObservedObject private var spiller = Spiller.felles
    @State private var bilde: UIImage?

    var body: some View {
        List {
            Section {
                VStack(spacing: 6) {
                    // Den lille versjonen vises til den store er hentet.
                    if let b = bilde ?? Server.bilde(fugl) {
                        Image(uiImage: b).resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: 280)
                            .padding(12)
                            .background(.white, in: .rect(cornerRadius: 20))
                            .accessibilityLabel("Tegning av \(fugl.norsk)")
                    } else {
                        Image(systemName: "bird.fill").font(.system(size: 90)).foregroundStyle(.gray).frame(height: 160)
                        Text("Arten har ingen tegning ennå").font(.footnote).foregroundStyle(.secondary)
                    }
                    Text(fugl.latin).italic().foregroundStyle(.secondary).padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            Section("I hagen") {
                LabeledContent("Hørt sist", value: fugl.siste.first.map { "\(Dato.kort($0.dato)) \($0.tid)" } ?? "")
                LabeledContent("Første gang", value: Dato.lang(fugl.forste))
                LabeledContent("Hørt på", value: fugl.antallDager == 1 ? "1 dag" : "\(fugl.antallDager) dager")
            }
            Section("Når på døgnet") {
                Chart(Array(fugl.timer.enumerated()), id: \.offset) { time, antall in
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
            Section {
                ForEach(fugl.siste) { h in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(Dato.kort(h.dato)) \(h.tid)")
                            Text("\(Int((h.sikkerhet * 100).rounded())) % sikker").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if let fil = h.lydfil {
                            Lydknapp(fil: fil, navn: "opptaket \(Dato.kort(h.dato)) \(h.tid)", spiller: spiller.fil == fil)
                        }
                    }
                }
            } header: { Text("Siste opptak") } footer: { Text("Lyden finnes i 21 dager.") }
            if let lenke {
                Section { Link("Les om arten på Wikipedia", destination: lenke) }
            }
        }
        .defaultScrollAnchor(prove("-bunn") ? .bottom : .top)
        .navigationTitle(fugl.norsk)
        .navigationBarTitleDisplayMode(.inline)
        .task { bilde = await stortBilde() }
    }

    /// Søket går rett til artikkelen når det latinske navnet finnes der.
    private var lenke: URL? {
        URL(string: "https://no.wikipedia.org/w/index.php")?
            .appending(queryItems: [URLQueryItem(name: "search", value: fugl.latin)])
    }

    private func stortBilde() async -> UIImage? {
        let lokal = URL.cachesDirectory.appending(path: "stor-\(fugl.slug).png")
        if let b = UIImage(contentsOfFile: lokal.path) { return b }
        guard let data = try? await Server.hent("plansje/\(fugl.slug).png") else { return nil }
        try? data.write(to: lokal, options: .atomic)
        return UIImage(data: data)
    }
}

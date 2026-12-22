import SwiftUI

/// Dagen begge fanene viser. nil betyr det nyeste, som også er det
/// widgeten viser: i dag, eller i går før morgenens første bilde og fugl.
@MainActor
final class Dagvalg: ObservableObject {
    @Published var valgt: String?
    /// Første dag det finnes noe å vise for.
    @Published private(set) var forste: String
    /// Hele fugleloggen, felles for listen og statistikken.
    @Published private(set) var logg: Logg?

    init() {
        forste = UserDefaults.standard.string(forKey: "forsteDag") ?? Dato.iso(.now)
        #if DEBUG
        valgt = UserDefaults.standard.string(forKey: "dato")
        #endif
    }

    func hentLogg() async throws -> Logg {
        let ny = try await Server.hentLogg()
        logg = ny
        finnes(fra: ny.opptak.map(\.d).filter { !$0.isEmpty }.min())
        return ny
    }

    func finnes(fra dato: String?) {
        guard let dato, Dato.fra(dato) != nil, dato < forste else { return }
        forste = dato
        UserDefaults.standard.set(dato, forKey: "forsteDag")
    }

    var dag: Date { valgt.flatMap(Dato.fra) ?? .now }

    func velg(_ d: Date) {
        let iso = Dato.iso(d)
        valgt = iso >= Dato.iso(.now) ? nil : iso
    }

    func flytt(_ dager: Int) {
        if let d = Calendar.current.date(byAdding: .day, value: dager, to: dag) { velg(d) }
    }
}

/// «‹ 19. des. ›». Trykk på datoen åpner kalenderen.
struct Dagvelger: View {
    @EnvironmentObject private var dagvalg: Dagvalg
    @State private var visKalender = false

    var body: some View {
        HStack(spacing: 8) {
            pil("chevron.left", "Forrige dag", -1).disabled(Dato.iso(dagvalg.dag) <= dagvalg.forste)
            Button { visKalender = true } label: {
                Label(tekst, systemImage: "calendar")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(.tint.opacity(0.14), in: .capsule)
            }
            .accessibilityHint("Åpner kalenderen")
            pil("chevron.right", "Neste dag", 1).disabled(dagvalg.valgt == nil)
        }
        .buttonStyle(.borderless)
        .sheet(isPresented: $visKalender) { kalender }
    }

    private var tekst: String {
        let s = Dato.kort(Dato.iso(dagvalg.dag))
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    private func pil(_ ikon: String, _ navn: String, _ dager: Int) -> some View {
        Pilknapp(ikon: ikon, navn: navn) { dagvalg.flytt(dager) }
    }

    private var kalender: some View {
        NavigationStack {
            DatePicker(
                "Dag",
                selection: Binding { dagvalg.dag } set: { dagvalg.velg($0); visKalender = false },
                in: (Dato.fra(dagvalg.forste) ?? .now)...Date.now,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .environment(\.locale, Locale(identifier: "nb_NO"))
            .padding(.horizontal)
            .frame(maxHeight: .infinity, alignment: .top)
            .navigationTitle("Velg dag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Lukk") { visKalender = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("I dag") { dagvalg.valgt = nil; visKalender = false }
                }
            }
        }
        .presentationDetents([.height(480)])
    }
}

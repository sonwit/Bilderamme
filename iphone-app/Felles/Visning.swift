import SwiftUI
import WidgetKit

struct Fuglebilde: View {
    let slug: String
    let side: CGFloat

    var body: some View {
        Group {
            if let b = Server.bilde(slug) {
                Image(uiImage: b).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit().padding(side * 0.06)
            } else {
                Image(systemName: "bird.fill").font(.system(size: side * 0.42)).foregroundStyle(.gray)
            }
        }
        .frame(width: side, height: side)
        // Tegningene har hvit bunn, så flisen er hvit også i mørk modus.
        .background(.white, in: .rect(cornerRadius: side * 0.22))
        .accessibilityHidden(true)
    }
}

struct Spillknapp: View {
    let fugl: Fugl
    let spiller: Bool
    var side: CGFloat = 36

    var body: some View {
        if let fil = fugl.lydfil {
            Lydknapp(fil: fil, navn: fugl.norsk, spiller: spiller, side: side)
        }
    }
}

struct Lydknapp: View {
    let fil: String
    let navn: String
    let spiller: Bool
    var side: CGFloat = 36

    var body: some View {
        Button(intent: SpillFugl(fil: fil)) {
            Image(systemName: spiller ? "pause.fill" : "play.fill")
                .font(.system(size: side * 0.4))
                .frame(width: side, height: side)
                .background(.tint.opacity(0.18), in: .circle)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
        .accessibilityLabel(spiller ? "Pause \(navn)" : "Spill av \(navn)")
    }
}

struct Fuglerad: View {
    let fugl: Fugl
    let naa: Date
    let spiller: Bool
    var side: CGFloat = 44

    var body: some View {
        HStack(spacing: 10) {
            Fuglebilde(slug: fugl.slug, side: side)
            VStack(alignment: .leading, spacing: 1) {
                Text(fugl.norsk).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(fugl.naar(naa)).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            Spillknapp(fugl: fugl, spiller: spiller)
        }
    }
}

extension Fugl {
    /// «08:58, før det 19. des.»
    func naar(_ naa: Date) -> String {
        "\(tider.last!), " + (forrige.map { "før det \(Dato.kort($0, naa: naa))" } ?? "første gang")
    }
}

struct Widgetvisning: View {
    let dag: Fugledag?
    let feil: String?
    let naa: Date
    let familie: WidgetFamily

    private var spilles: String? { Spiller.spillesNaa(naa)?.fil }

    var body: some View {
        if let dag, !dag.fugler.isEmpty {
            if familie == .systemSmall { liten(dag) } else { liste(dag) }
        } else {
            VStack(spacing: 8) {
                Image(systemName: "bird").font(.title).foregroundStyle(.tint)
                Text(feil ?? "Ingen fugler ennå").font(.footnote).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func liten(_ dag: Fugledag) -> some View {
        let f = dag.fugler[0]
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) {
                Fuglebilde(slug: f.slug, side: 70)
                Spacer()
                Spillknapp(fugl: f, spiller: spilles == f.lydfil)
            }
            Spacer(minLength: 0)
            Text(f.norsk).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            Text("\(Dato.kort(dag.dato, naa: naa)) \(f.tider.last!)").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func liste(_ dag: Fugledag) -> some View {
        let plass = familie == .systemMedium ? 2 : 5
        let vises = dag.fugler.prefix(plass)
        let rest = dag.fugler.count - vises.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Fugler \(Dato.kort(dag.dato, naa: naa))").font(.headline).foregroundStyle(Color.primary)
                Spacer()
                // Gammelt innhold skal ikke se ferskt ut når serveren ikke svarer.
                if naa.timeIntervalSince(dag.hentet) > 3 * 3600 {
                    Text("hentet \(Dato.kort(Dato.iso(dag.hentet), naa: naa)) \(Dato.klokke(dag.hentet))")
                } else if rest > 0 {
                    Text("+\(rest) til")
                }
            }
            .font(.caption).foregroundStyle(Color.secondary)
            ForEach(vises) { f in
                Spacer(minLength: 4)
                Fuglerad(fugl: f, naa: naa, spiller: spilles == f.lydfil)
            }
            if vises.count < plass { Spacer(minLength: 0).layoutPriority(1) }
        }
    }
}

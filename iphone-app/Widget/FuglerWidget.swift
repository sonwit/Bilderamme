import SwiftUI
import WidgetKit

struct Oppforing: TimelineEntry {
    let date: Date
    let dag: Fugledag?
    var feil: String?
}

struct Kilde: TimelineProvider {
    func placeholder(in context: Context) -> Oppforing { Oppforing(date: .now, dag: Server.lagret()) }

    func getSnapshot(in context: Context, completion: @escaping (Oppforing) -> Void) {
        completion(Oppforing(date: .now, dag: Server.lagret()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Oppforing>) -> Void) {
        Task {
            let naa = Date.now
            var dag = Server.lagret()
            var feil: String?
            // Et trykk på spill av laster widgeten på nytt; da holder det vi nettopp hentet.
            if dag == nil || naa.timeIntervalSince(dag!.hentet) > 5 * 60 {
                do { dag = try await Server.oppdater() }
                catch Serverfeil.ikkeSattOpp { feil = "Åpne appen og legg inn serveren" }
                catch { feil = "Får ikke kontakt med serveren" }
            }
            // Ved midnatt blir «i dag» til «i går», og når lyden er ferdig, blir stopp til spill.
            let midnatt = Calendar.current.startOfDay(for: naa.addingTimeInterval(86400))
            let tider = [naa, midnatt, Spiller.spillesNaa(naa)?.slutt].compactMap { $0 }.sorted()
            completion(Timeline(
                entries: tider.map { Oppforing(date: $0, dag: dag, feil: feil) },
                policy: .after(naa.addingTimeInterval(30 * 60))
            ))
        }
    }
}

@main
struct FuglerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "fugler", provider: Kilde()) { o in
            Tilpasset(oppforing: o)
                .tint(.green)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Dagens fugler")
        .description("Fuglene som er hørt i hagen, med lyden av dem.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct Tilpasset: View {
    @Environment(\.widgetFamily) private var familie
    let oppforing: Oppforing
    var body: some View {
        Widgetvisning(dag: oppforing.dag, feil: oppforing.feil, naa: oppforing.date, familie: familie)
    }
}

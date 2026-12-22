import AppIntents
import AVFoundation
import WidgetKit

/// Spiller av opptaket en fugl ble hørt i. Fra widgeten starter iOS appen i
/// bakgrunnen og kjører dette der, så lyden ikke stopper når widgeten er ferdig.
struct SpillFugl: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Spill av fuglen"
    static let isDiscoverable = false

    @Parameter(title: "Opptak") var fil: String

    init() {}
    init(fil: String) { self.fil = fil }

    func perform() async throws -> some IntentResult {
        try await Spiller.felles.veksle(fil)
        return .result()
    }
}

@MainActor
final class Spiller: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let felles = Spiller()

    @Published private(set) var fil: String?
    private var avspiller: AVAudioPlayer?

    /// Hva som spilles akkurat nå, lest av widgeten. Sluttiden er med så
    /// knappen ikke blir hengende på stopp om appen blir avsluttet midt i.
    nonisolated static func spillesNaa(_ naa: Date = .now) -> (fil: String, slutt: Date)? {
        guard let fil = Oppsett.lager.string(forKey: "spiller"),
              let slutt = Oppsett.lager.object(forKey: "spillerSlutt") as? Date, slutt > naa else { return nil }
        return (fil, slutt)
    }

    func veksle(_ ny: String) async throws {
        let varDenne = fil == ny
        stopp()
        if varDenne { return }
        let data = try await Self.lyd(ny)
        let okt = AVAudioSession.sharedInstance()
        try okt.setCategory(.playback)
        try okt.setActive(true)
        let a = try AVAudioPlayer(data: data)
        a.delegate = self
        a.play()
        avspiller = a
        fil = ny
        Oppsett.lager.set(ny, forKey: "spiller")
        Oppsett.lager.set(Date.now.addingTimeInterval(a.duration), forKey: "spillerSlutt")
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func stopp() {
        avspiller?.stop()
        avspiller = nil
        fil = nil
        Oppsett.lager.removeObject(forKey: "spiller")
        // Gir lyden tilbake til musikk eller podkast som ble satt på pause.
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func lyd(_ fil: String) async throws -> Data {
        let lokal = URL.cachesDirectory.appending(path: fil + ".wav")
        if let data = try? Data(contentsOf: lokal) { return data }
        let data = try await Server.hent("lyd/\(fil).wav", frist: 25)
        try? data.write(to: lokal, options: .atomic)
        return data
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in if avspiller === player { stopp() } }
    }
}

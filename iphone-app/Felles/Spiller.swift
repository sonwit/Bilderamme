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
    /// Opptaket avspilleren har lastet, også når den står på pause.
    private var lastet: String?
    /// Det siste som ble bedt om. Nedlastingen tar tid, og brukeren kan ha gått videre imens.
    private var onsket: String?

    override private init() {
        super.init()
        // En telefonsamtale stopper lyden; da skal knappen også vise det.
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { n in
            guard n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor in Spiller.felles.pause() }
        }
    }

    /// Hva som spilles akkurat nå, lest av widgeten. Sluttiden er med så
    /// knappen ikke blir hengende på pause om appen blir avsluttet midt i.
    nonisolated static func spillesNaa(_ naa: Date = .now) -> (fil: String, slutt: Date)? {
        guard let fil = Oppsett.lager.string(forKey: "spiller"),
              let slutt = Oppsett.lager.object(forKey: "spillerSlutt") as? Date, slutt > naa else { return nil }
        return (fil, slutt)
    }

    func veksle(_ ny: String) async throws {
        if fil == ny { return pause() }
        pause()
        onsket = ny
        let a: AVAudioPlayer
        if lastet == ny, let avspiller {
            a = avspiller
        } else {
            a = try AVAudioPlayer(data: await Self.lyd(ny))
            a.delegate = self
            guard onsket == ny else { return }
        }
        let okt = AVAudioSession.sharedInstance()
        try okt.setCategory(.playback)
        try okt.setActive(true)
        a.play()
        avspiller = a
        lastet = ny
        fil = ny
        Oppsett.lager.set(ny, forKey: "spiller")
        Oppsett.lager.set(Date.now.addingTimeInterval(a.duration - a.currentTime), forKey: "spillerSlutt")
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Om det faktisk kommer lyd, ikke bare om knappen sier det.
    var spilles: Bool { avspiller?.isPlaying ?? false }

    /// Neste trykk på samme opptak fortsetter der det slapp.
    func pause() {
        onsket = nil
        guard fil != nil else { return }
        avspiller?.pause()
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
        Task { @MainActor in if avspiller === player { pause() } }
    }
}

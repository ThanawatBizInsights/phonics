import AVFoundation
import Foundation
import Observation

/// Plays a book's bundled sing-along recording (offline) following `SongPlayback`'s rules.
/// AppModel connects it to the speech channel and the background music so they never overlap.
@MainActor
@Observable
final class SongPlayer: NSObject {
    private(set) var state = SongPlayback()
    /// The song currently loaded (its audio ID).
    private(set) var audioID: String?
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0

    /// Stop any spoken clip (set by AppModel).
    @ObservationIgnored var stopSpeech: (() -> Void)?
    /// Pause (true) or resume (false) the background music loop (set by AppModel).
    @ObservationIgnored var holdMusic: ((Bool) -> Void)?

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private let bundle: Bundle

    init(bundle: Bundle = .main) {
        self.bundle = bundle
        super.init()
    }

    var isPlaying: Bool { state.isPlaying }
    var progress: Double { duration > 0 ? min(1, currentTime / duration) : 0 }

    func url(for id: String) -> URL? {
        for ext in ["m4a", "wav", "caf", "mp3"] {
            if let url = bundle.url(forResource: id, withExtension: ext) { return url }
        }
        return nil
    }

    func isAvailable(_ id: String?) -> Bool { id.flatMap(url(for:)) != nil }

    /// Loads a song paused at 0:00 (any other song stops). Called when a sing-along page appears.
    func load(_ id: String?) {
        stop()
        audioID = id
        guard let id, let url = url(for: id), let player = try? AVAudioPlayer(contentsOf: url) else {
            player = nil; duration = 0; return
        }
        player.delegate = self
        player.prepareToPlay()
        self.player = player
        duration = player.duration
    }

    func play() { apply(state.play()) }
    func pause() { apply(state.pause(at: player?.currentTime ?? 0)) }
    func restart() { apply(state.restart()) }
    func togglePlay() { isPlaying ? pause() : play() }

    /// Leaving the page or book, or the app going to the background: stop and go back to 0:00.
    func stop() { apply(state.stop()) }

    /// Called by the speech channel just before a spoken clip starts.
    func speechWillStart() { apply(state.speechWillStart()) }

    private func apply(_ commands: [SongPlayback.Command]) {
        for command in commands {
            switch command {
            case .stopSpeech:
                stopSpeech?()
            case .holdMusic(let on):
                holdMusic?(on)
            case .startAudio(let time):
                guard let player else { _ = state.finished(); continue }
                player.currentTime = time
                player.play()
                startTicker()
            case .pauseAudio:
                player?.pause()
                stopTicker()
            case .stopAudio:
                player?.stop()
                player?.currentTime = 0
                stopTicker()
            }
        }
        currentTime = player?.currentTime ?? 0
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.currentTime = self.player?.currentTime ?? 0
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    private func stopTicker() {
        ticker?.cancel()
        ticker = nil
    }

    fileprivate func didFinish() {
        stopTicker()
        player?.currentTime = 0
        apply(state.finished())
    }
}

extension SongPlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in
            guard let current = self.player, ObjectIdentifier(current) == id else { return }
            self.didFinish()
        }
    }
}

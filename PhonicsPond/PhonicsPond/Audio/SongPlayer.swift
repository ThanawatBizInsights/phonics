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
    /// Whether a sung word should be shown (playing, or paused on it). Never when stopped or finished.
    var showsWord: Bool { state.showsWord }
    /// The live playback position, read from the audio player itself: the source of truth for the
    /// word highlight (the 250 ms `currentTime` is only for the clock).
    var position: TimeInterval { player?.currentTime ?? 0 }
    /// Bumped on Restart, so the lyrics can scroll back to the first verse.
    private(set) var restartCount = 0
    /// Bumped on every seek, so the lyrics can bring the new line into view at once.
    private(set) var seekCount = 0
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
    func restart() { restartCount += 1; apply(state.restart()) }
    /// Jump to `time` (seconds), clamped to the recording.
    func seek(to time: TimeInterval) {
        guard player != nil else { return }
        seekCount += 1
        apply(state.seek(to: min(max(0, time), max(0, duration - 0.05))))
    }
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
            case .seekAudio(let time):
                player?.currentTime = time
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

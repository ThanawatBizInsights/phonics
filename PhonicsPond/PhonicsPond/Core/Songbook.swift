import Foundation

// MARK: - Content (songbook.json, written by tools/build_songbook.py)

enum SongStatus: String, Codable {
    /// Recording bundled; Play, Pause and Restart work offline.
    case ready
    /// Lyrics or recording still being made: shown as "New song coming soon".
    case preparing
}

struct SongSection: Codable, Equatable {
    let label: String
    /// The exact sung lines.
    let lines: [String]
}

struct Song: Codable, Equatable, Identifiable {
    let id: String
    /// The book's level, or nil for a bonus song outside the numbered progression.
    let book: Int?
    let title: String
    let status: SongStatus
    let audio: String?
    let picture: String
    let sections: [SongSection]
    /// Word timing file for this recording (`<audio>.timing.json`), or nil: lyrics scroll by hand.
    let timing: String?
    let credit: String?

    var lines: [String] { sections.flatMap(\.lines) }
    var isBonus: Bool { book == nil }
    var isReady: Bool { status == .ready && audio != nil }
}

struct Songbook: Codable, Equatable {
    let version: Int
    let songs: [Song]

    func song(id: String) -> Song? { songs.first { $0.id == id } }
    func song(forBook level: Int) -> Song? { songs.first { $0.book == level } }
    var bonusSongs: [Song] { songs.filter(\.isBonus) }

    static func load(from bundle: Bundle = .main) throws -> Songbook {
        guard let url = bundle.url(forResource: "songbook", withExtension: "json") else {
            throw ContentError.missingFile("songbook.json")
        }
        return try JSONDecoder().decode(Songbook.self, from: Data(contentsOf: url))
    }
}

// MARK: - Playback rules (pure; SongPlayer applies the commands)

/// The sing-along player's rules, kept free of AVFoundation so they can be tested anywhere.
///
/// - A song page always starts stopped at 0:00 (the child presses Play).
/// - Play stops any spoken clip first and holds the background music; the two never overlap.
/// - A spoken clip (a word, its sounds, a prompt) stops the song.
/// - Turning the page, leaving the book or the app going to the background stops the song and
///   returns it to 0:00.
/// - Words are highlighted only while playing or paused (never when stopped or finished).
struct SongPlayback: Equatable {
    enum Phase: Equatable { case stopped, playing, paused }

    enum Command: Equatable {
        case stopSpeech
        case holdMusic(Bool)
        case startAudio(at: TimeInterval)
        case seekAudio(to: TimeInterval)
        case pauseAudio
        case stopAudio
    }

    private(set) var phase: Phase = .stopped
    private(set) var position: TimeInterval = 0

    var isPlaying: Bool { phase == .playing }
    /// Whether the current word is shown: while playing, and frozen while paused.
    var showsWord: Bool { phase != .stopped }

    mutating func play() -> [Command] {
        guard phase != .playing else { return [] }
        phase = .playing
        return [.stopSpeech, .holdMusic(true), .startAudio(at: position)]
    }

    mutating func pause(at time: TimeInterval) -> [Command] {
        guard phase == .playing else { return [] }
        phase = .paused
        position = max(0, time)
        return [.pauseAudio, .holdMusic(false)]
    }

    /// Jump to `time`. Playing keeps playing from there; paused or stopped becomes paused there, so
    /// the word at that point shows and Play continues from it.
    mutating func seek(to time: TimeInterval) -> [Command] {
        position = max(0, time)
        if phase == .stopped { phase = .paused }
        return [.seekAudio(to: position)]
    }

    /// Back to the beginning and sing from there.
    mutating func restart() -> [Command] {
        position = 0
        phase = .playing
        return [.stopSpeech, .holdMusic(true), .startAudio(at: 0)]
    }

    /// Leaving the page or the book, the app going inactive, or a new page opening.
    mutating func stop() -> [Command] {
        let wasActive = phase != .stopped || position != 0
        phase = .stopped
        position = 0
        return wasActive ? [.stopAudio, .holdMusic(false)] : []
    }

    /// A spoken clip is about to play: the song gives way.
    mutating func speechWillStart() -> [Command] {
        guard phase != .stopped else { return [] }
        return stop()
    }

    /// The recording reached its end.
    mutating func finished() -> [Command] {
        phase = .stopped
        position = 0
        return [.holdMusic(false)]
    }
}

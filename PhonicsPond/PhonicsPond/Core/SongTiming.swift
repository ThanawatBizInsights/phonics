import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

// MARK: - Word timing for one recording (Resources/Content/song_timing/<audio>.timing.json)

/// One sung word occurrence. `id` is "s<section>.l<line>.w<word>" in the displayed lyrics, so repeated
/// words ("Goodnight" three times) each have their own cue.
struct WordCue: Codable, Equatable, Identifiable {
    let id: String
    /// The displayed token, punctuation included (e.g. "“Are").
    let text: String
    let start: TimeInterval
    let end: TimeInterval

    /// "s0.l1" for "s0.l1.w3".
    var lineID: String { String(id[..<(id.range(of: ".w", options: .backwards)?.lowerBound ?? id.endIndex)]) }
}

/// Per-word cues for one specific recording, written by `tools/align_song.py`.
///
/// Highlighting only uses a timing whose `audioSHA256` matches the bundled file, so a new take saved
/// under the same name never reuses the old cues. Between cues (intro, breaths, instrumental breaks,
/// outro) no word is active.
struct SongTiming: Codable, Equatable {
    enum Status: String, Codable {
        /// Checked by ear.
        case verified
        /// Aligned to the vocals and cross-checked automatically; not yet reviewed by ear.
        case machineChecked
        /// Not trustworthy yet: lyrics are shown without highlighting.
        case pending
    }

    let version: Int
    let song: String
    let audio: String
    let audioSHA256: String
    let audioDuration: TimeInterval
    let status: Status
    let checkedBy: String?
    let words: [WordCue]

    var highlights: Bool { status != .pending }

    // MARK: Lyrics tokens (must match tools/align_song.py `tokens`)

    static func tokens(of line: String) -> [String] {
        line.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    static func wordID(section: Int, line: Int, word: Int) -> String { "s\(section).l\(line).w\(word)" }
    static func lineID(section: Int, line: Int) -> String { "s\(section).l\(line)" }

    /// Every displayed token of `song`, in order, with its ID.
    static func lyricTokens(of song: Song) -> [(id: String, text: String)] {
        var out: [(String, String)] = []
        for (s, section) in song.sections.enumerated() {
            for (l, line) in section.lines.enumerated() {
                for (w, token) in tokens(of: line).enumerated() {
                    out.append((wordID(section: s, line: l, word: w), token))
                }
            }
        }
        return out
    }

    // MARK: Lookup (the audio player's position is the source of truth)

    /// Index of the cue sung at `time` (start ≤ time < end), or nil in a gap.
    func cueIndex(at time: TimeInterval) -> Int? {
        var lo = 0, hi = words.count - 1
        while lo <= hi {
            let mid = (lo + hi) / 2
            if time < words[mid].start { hi = mid - 1 }
            else if time >= words[mid].end { lo = mid + 1 }
            else { return mid }
        }
        return nil
    }

    func cue(at time: TimeInterval) -> WordCue? { cueIndex(at: time).map { words[$0] } }

    /// The line to keep in view: the line being sung, or during a gap the last line that started.
    /// Nil before the first word.
    func scrollLine(at time: TimeInterval) -> String? {
        var lo = 0, hi = words.count - 1, found: Int?
        while lo <= hi {
            let mid = (lo + hi) / 2
            if words[mid].start <= time { found = mid; lo = mid + 1 } else { hi = mid - 1 }
        }
        return found.map { words[$0].lineID }
    }

    // MARK: Checks

    /// Reasons this timing can't be used with `song` (empty when it fits).
    func problems(for song: Song, duration: TimeInterval? = nil) -> [String] {
        var out: [String] = []
        if self.song != song.id { out.append("timing is for \(self.song), not \(song.id)") }
        if audio != song.audio { out.append("timing is for recording \(audio), not \(song.audio ?? "none")") }
        let expected = Self.lyricTokens(of: song)
        if words.map(\.id) != expected.map(\.id) {
            out.append("word IDs don't cover every displayed word in order (\(words.count) cues, \(expected.count) words)")
        } else {
            for (cue, token) in zip(words, expected) where cue.text != token.text {
                out.append("\(cue.id) is “\(cue.text)” but the lyrics show “\(token.text)”")
            }
        }
        var previousEnd: TimeInterval = 0
        for cue in words {
            if !(cue.start < cue.end) { out.append("\(cue.id) ends before it starts") }
            if cue.start < previousEnd - 0.0001 { out.append("\(cue.id) overlaps the word before it") }
            previousEnd = cue.end
        }
        let limit = duration ?? audioDuration
        if let last = words.last, last.end > limit + 0.05 { out.append("cues run past the end of the recording") }
        return out
    }

    // MARK: Loading

    enum LoadResult: Equatable {
        /// Highlighting is on.
        case ready(SongTiming)
        /// No timing for this song yet (lyrics are scrolled by hand).
        case none
        /// A timing exists but isn't used (pending, or it doesn't match the bundled recording).
        case notUsed(String)
    }

    /// Finds `song`'s timing and checks it against the bundled recording.
    static func load(for song: Song, bundle: Bundle = .main,
                     audioURL: (String) -> URL?) -> LoadResult {
        guard song.isReady, let file = song.timing, let audio = song.audio else { return .none }
        let name = (file as NSString).deletingPathExtension
        guard let url = bundle.url(forResource: name, withExtension: "json")
                ?? bundle.url(forResource: name, withExtension: "json", subdirectory: "song_timing"),
              let data = try? Data(contentsOf: url),
              let timing = try? JSONDecoder().decode(SongTiming.self, from: data) else {
            return .notUsed("timing file \(file) is missing or unreadable")
        }
        guard let recording = audioURL(audio), let bytes = try? Data(contentsOf: recording) else {
            return .notUsed("recording \(audio) is not bundled")
        }
        guard sha256Hex(bytes) == timing.audioSHA256 else {
            return .notUsed("the recording changed since it was timed: retime it with tools/align_song.py")
        }
        if let problem = timing.problems(for: song).first { return .notUsed(problem) }
        guard timing.highlights else { return .notUsed("word timing is pending review") }
        return .ready(timing)
    }

    static func sha256Hex(_ data: Data) -> String {
        #if canImport(CryptoKit)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        #else
        return PortableSHA256.hex(data)
        #endif
    }
}

#if !canImport(CryptoKit)
/// SHA-256 for platforms without CryptoKit (the Linux test harness).
enum PortableSHA256 {
    private static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2]

    static func hex(_ data: Data) -> String {
        var h: [UInt32] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
        var msg = [UInt8](data)
        let bitLength = UInt64(msg.count) * 8
        msg.append(0x80)
        while msg.count % 64 != 56 { msg.append(0) }
        for i in (0..<8).reversed() { msg.append(UInt8(truncatingIfNeeded: bitLength >> (UInt64(i) * 8))) }
        func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }
        var w = [UInt32](repeating: 0, count: 64)
        for chunk in stride(from: 0, to: msg.count, by: 64) {
            for i in 0..<16 {
                let j = chunk + i * 4
                w[i] = UInt32(msg[j]) << 24 | UInt32(msg[j + 1]) << 16 | UInt32(msg[j + 2]) << 8 | UInt32(msg[j + 3])
            }
            for i in 16..<64 {
                let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
                let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
                w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
            }
            var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7]
            for i in 0..<64 {
                let t1 = hh &+ (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) &+ ((e & f) ^ (~e & g)) &+ k[i] &+ w[i]
                let t2 = (rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) &+ ((a & b) ^ (a & c) ^ (b & c))
                hh = g; g = f; f = e; e = d &+ t1; d = c; c = b; b = a; a = t1 &+ t2
            }
            h[0] &+= a; h[1] &+= b; h[2] &+= c; h[3] &+= d; h[4] &+= e; h[5] &+= f; h[6] &+= g; h[7] &+= hh
        }
        return h.map { String(format: "%08x", $0) }.joined()
    }
}
#endif

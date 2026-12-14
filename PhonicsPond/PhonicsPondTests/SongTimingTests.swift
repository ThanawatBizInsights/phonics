import XCTest
@testable import PhonicsPond

/// v1.4: word-by-word highlighting. The audio player's position picks the cue; gaps have no word.
final class SongTimingTests: XCTestCase {
    private var songbook: Songbook!
    private var song: Song!
    private var timing: SongTiming!

    override func setUpWithError() throws {
        songbook = try Songbook.load()
        song = try XCTUnwrap(songbook.song(forBook: 1))
        let url = try XCTUnwrap(Bundle.main.url(forResource: "song_l1_golden_drop.timing", withExtension: "json")
            ?? Bundle.main.url(forResource: "song_l1_golden_drop.timing", withExtension: "json", subdirectory: "song_timing"))
        timing = try JSONDecoder().decode(SongTiming.self, from: Data(contentsOf: url))
    }

    // MARK: Book 1 data

    func testBookOneTimingCoversEveryDisplayedWordOfThatRecording() {
        XCTAssertEqual(timing.song, "song.l1")
        XCTAssertEqual(timing.audio, "song_l1_golden_drop")
        XCTAssertEqual(timing.audioSHA256.count, 64)
        XCTAssertEqual(timing.status, .machineChecked, "aligned to the vocals; awaiting an ear check")
        XCTAssertTrue(timing.highlights)
        XCTAssertEqual(timing.words.count, 90)
        XCTAssertEqual(timing.problems(for: song), [])
        XCTAssertEqual(timing.words.map(\.text), SongTiming.lyricTokens(of: song).map(\.text),
                       "the displayed lyrics, punctuation included, are untouched")
    }

    func testTokensSplitOnSpacesAndKeepPunctuation() {
        XCTAssertEqual(SongTiming.tokens(of: "“Are you crying?” whispered Pat. “Tell me.”"),
                       ["“Are", "you", "crying?”", "whispered", "Pat.", "“Tell", "me.”"])
        XCTAssertEqual(SongTiming.wordID(section: 2, line: 1, word: 0), "s2.l1.w0")
        XCTAssertEqual(WordCue(id: "s2.l1.w0", text: "x", start: 0, end: 1).lineID, "s2.l1")
        XCTAssertEqual(WordCue(id: "s10.l12.w3", text: "x", start: 0, end: 1).lineID, "s10.l12")
    }

    func testFirstVerseFollowsTheSinging() {
        XCTAssertEqual(timing.cue(at: 1.0)?.text, "Pat")
        XCTAssertEqual(timing.cue(at: 1.0)?.id, "s0.l0.w0")
        XCTAssertEqual(timing.cue(at: 1.8)?.text, "sat")
        XCTAssertEqual(timing.cue(at: 2.5)?.text, "by")
        XCTAssertEqual(timing.cue(at: 21.2)?.text, "“Are")
    }

    func testRepeatedWordsHighlightTheRightOccurrence() {
        let goodnights = timing.words.filter { $0.text.lowercased().contains("goodnight") }
        XCTAssertEqual(goodnights.count, 5)
        XCTAssertEqual(Set(goodnights.map(\.id)).count, 5, "each occurrence has its own ID")
        XCTAssertEqual(timing.cue(at: 68.0)?.id, "s2.l0.w0")
        XCTAssertEqual(timing.cue(at: 71.5)?.id, "s2.l0.w2")
        XCTAssertEqual(timing.cue(at: 75.0)?.id, "s2.l1.w0")
        XCTAssertEqual(timing.cue(at: 119.0)?.id, "s3.l1.w4")
        XCTAssertEqual(timing.cue(at: 121.0)?.id, "s3.l1.w5")
        // "Pat" the name and "pat." the tap are different words at different places.
        XCTAssertEqual(timing.cue(at: 95.0)?.id, "s2.l3.w6")
    }

    func testHeldNoteKeepsItsWordUntilTheSingerFinishes() {
        // The third chorus "Goodnight," is held for more than two seconds.
        for t in stride(from: 74.4, through: 76.6, by: 0.2) {
            XCTAssertEqual(timing.cue(at: t)?.id, "s2.l1.w0", "at \(t)")
        }
        XCTAssertNil(timing.cue(at: 76.9), "then a breath")
    }

    func testIntroGapsAndOutroHaveNoWord() {
        XCTAssertNil(timing.cue(at: 0), "intro")
        XCTAssertNil(timing.cue(at: 0.5))
        XCTAssertNil(timing.cue(at: 30), "between verse 1 and verse 2")
        XCTAssertNil(timing.cue(at: 65), "instrumental before the chorus")
        XCTAssertNil(timing.cue(at: 100), "instrumental before the quiet ending")
        XCTAssertNil(timing.cue(at: 130), "outro")
    }

    func testScrollLineStaysOnTheLastSungLineThroughAGap() {
        XCTAssertNil(timing.scrollLine(at: 0.2), "nothing to scroll to before the first word")
        XCTAssertEqual(timing.scrollLine(at: 1.0), "s0.l0")
        XCTAssertEqual(timing.scrollLine(at: 30), "s0.l3", "the gap keeps the last line in view")
        XCTAssertEqual(timing.scrollLine(at: 100), "s2.l3")
        XCTAssertEqual(timing.scrollLine(at: 108), "s3.l0")
    }

    // MARK: Tied to the recording

    func testTimingIsUsedOnlyWithTheRecordingItWasMadeFor() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pp-timing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let real = try XCTUnwrap(Bundle.main.url(forResource: "song_l1_golden_drop", withExtension: "m4a"))

        XCTAssertEqual(SongTiming.load(for: song, audioURL: { _ in real }), .ready(timing))

        let otherTake = dir.appendingPathComponent("song_l1_golden_drop.m4a")
        try Data("a different take".utf8).write(to: otherTake)
        guard case .notUsed(let why) = SongTiming.load(for: song, audioURL: { _ in otherTake }) else {
            return XCTFail("a different recording must not reuse the old cues")
        }
        XCTAssertTrue(why.contains("changed"), why)

        guard case .notUsed = SongTiming.load(for: song, audioURL: { _ in nil }) else {
            return XCTFail("no recording, no highlight")
        }
        XCTAssertEqual(SongTiming.load(for: try XCTUnwrap(songbook.song(forBook: 2)), audioURL: { _ in real }), .none,
                       "books without a recording show readable lyrics only")
    }

    func testSHA256MatchesTheStandard() {
        XCTAssertEqual(SongTiming.sha256Hex(Data("abc".utf8)),
                       "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        XCTAssertEqual(SongTiming.sha256Hex(Data()),
                       "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    }

    func testProblemsCatchBrokenTimings() {
        let words = timing.words
        func with(_ w: [WordCue], status: SongTiming.Status = .machineChecked) -> SongTiming {
            SongTiming(version: 1, song: "song.l1", audio: "song_l1_golden_drop", audioSHA256: timing.audioSHA256,
                       audioDuration: timing.audioDuration, status: status, checkedBy: nil, words: w)
        }
        XCTAssertFalse(with(Array(words.dropLast())).problems(for: song).isEmpty, "a missing word")
        var swapped = words; swapped.swapAt(0, 1)
        XCTAssertFalse(with(swapped).problems(for: song).isEmpty, "out of order")
        var overlapping = words
        overlapping[1] = WordCue(id: words[1].id, text: words[1].text, start: words[0].start + 0.1, end: words[1].end)
        XCTAssertFalse(with(overlapping).problems(for: song).isEmpty, "overlapping cues")
        var retexted = words
        retexted[0] = WordCue(id: words[0].id, text: "Cat", start: words[0].start, end: words[0].end)
        XCTAssertFalse(with(retexted).problems(for: song).isEmpty, "the lyrics on screen win")
        XCTAssertFalse(with(words, status: .pending).highlights, "pending timing never highlights")
    }

    // MARK: Playback rules for the highlight

    func testSeekWhilePlayingKeepsPlaying() {
        var p = SongPlayback()
        _ = p.play()
        XCTAssertEqual(p.seek(to: 70), [.seekAudio(to: 70)])
        XCTAssertTrue(p.isPlaying)
        XCTAssertEqual(p.position, 70)
    }

    func testSeekWhileStoppedOrPausedShowsThatWord() {
        var p = SongPlayback()
        XCTAssertFalse(p.showsWord, "a fresh page shows no word")
        XCTAssertEqual(p.seek(to: 75), [.seekAudio(to: 75)])
        XCTAssertEqual(p.phase, .paused)
        XCTAssertTrue(p.showsWord)
        XCTAssertEqual(p.play(), [.stopSpeech, .holdMusic(true), .startAudio(at: 75)], "Play continues from there")
        _ = p.pause(at: 80)
        _ = p.seek(to: 10)
        XCTAssertEqual(p.phase, .paused)
        XCTAssertEqual(p.position, 10)
    }

    func testPauseFreezesRestartClearsFinishClears() {
        var p = SongPlayback()
        _ = p.play()
        _ = p.pause(at: 75)
        XCTAssertTrue(p.showsWord, "paused: the word stays highlighted")
        _ = p.restart()
        XCTAssertEqual(p.position, 0)
        XCTAssertNil(timing.cue(at: p.position), "restart: nothing highlighted until the first word")
        _ = p.finished()
        XCTAssertFalse(p.showsWord, "finished: no word")
        _ = p.play()
        _ = p.stop()
        XCTAssertFalse(p.showsWord, "leaving the page: no word")
    }
}

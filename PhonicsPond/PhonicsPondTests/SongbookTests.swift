import XCTest
@testable import PhonicsPond

/// v1.3: every book opens on a sing-along, then "Learn the words" cards, then the story.
final class SongbookTests: XCTestCase {
    private var library: StoryLibrary!
    private var songbook: Songbook!

    override func setUpWithError() throws {
        library = try StoryLibrary.load()
        songbook = try Songbook.load()
    }

    // MARK: Songbook content

    func testBookOneSongHasTheExactLyrics() throws {
        let song = try XCTUnwrap(songbook.song(forBook: 1))
        XCTAssertEqual(song.title, "Pat and the Golden Drop")
        XCTAssertEqual(song.status, .ready)
        XCTAssertEqual(song.audio, "song_l1_golden_drop")
        XCTAssertEqual(song.sections.map(\.label), ["Verse 1", "Verse 2", "Chorus", "Quiet ending"])
        let expected = """
        Pat sat by the pond one night.
        The moon was round and softly bright.
        A golden drop hung on a tree.
        \u{201C}Are you crying?\u{201D} whispered Pat. \u{201C}Tell me.\u{201D}
        Mama came and looked up too.
        \u{201C}That little drop is sap,\u{201D} she said.
        \u{201C}It flows inside the tree.\u{201D} Pat smiled,
        Then took her flipper, off to bed.
        Goodnight, pond. Goodnight, tree.
        Goodnight, little drop of sap.
        Mama tucked the blanket in
        And gave Pat\u{2019}s head a gentle pat.
        The pond went still. The stars shone bright.
        Pat closed his eyes. \u{201C}Goodnight, goodnight.\u{201D}
        """
        XCTAssertEqual(song.lines.joined(separator: "\n"), expected, "lyrics are shown exactly as sung")
        XCTAssertNil(song.timings, "no ear-checked timings yet, so nothing is highlighted")
        XCTAssertFalse(song.hasLineTimings)
    }

    func testEveryBookHasOneSongAndOnlyBookOneIsReady() {
        for level in 1...12 {
            XCTAssertEqual(songbook.songs.filter { $0.book == level }.count, 1, "book \(level)")
        }
        XCTAssertEqual(songbook.songs.filter(\.isReady).map(\.id), ["song.l1"])
        for level in 2...12 {
            let song = songbook.song(forBook: level)
            XCTAssertEqual(song?.status, .preparing, "book \(level) shows New song coming soon")
            XCTAssertNil(song?.audio)
        }
    }

    func testLanternsIsABonusSongOutsideTheLevels() throws {
        let bonus = try XCTUnwrap(songbook.bonusSongs.first)
        XCTAssertEqual(bonus.title, "Where the Lanterns Lead")
        XCTAssertNil(bonus.book)
        XCTAssertEqual(bonus.status, .preparing)
        XCTAssertFalse(bonus.isReady)
        XCTAssertNil(library.books.first { $0.title == bonus.title }, "not a numbered book")
        // Nothing in progress refers to it, so it can never award trophies or unlock a level.
        XCTAssertEqual(ProgressData().completedLevels, [])
    }

    // MARK: Book flow

    func testEveryBookOpensOnItsOwnSingAlong() {
        for book in library.books {
            let first = book.pages.first
            XCTAssertEqual(first?.mode, .singAlong, book.id)
            XCTAssertEqual(first?.song, "song.l\(book.level)", book.id)
            XCTAssertEqual(StoryLibrary.openingPage(requested: nil, pageCount: book.pages.count), 0)
        }
    }

    func testBookOneIsSongThenWordCardsThenTheStory() throws {
        let book = try XCTUnwrap(library.book(level: 1))
        XCTAssertEqual(book.pages.map(\.id), ["l1.song", "l1.w.sap", "l1.w.sat", "l1.w.pat",
                                              "l1.p1", "l1.p2", "l1.p3", "l1.p4", "l1.p5"])
        XCTAssertEqual(book.pages.map(\.mode), [.singAlong, .wordCard, .wordCard, .wordCard,
                                                .tryReading, .tryReading, .readTogether, .readTogether, .readTogether])
        XCTAssertTrue(book.pages.allSatisfy(\.required))
        XCTAssertFalse(book.pages[0].hasNarration, "no Read to me on the sing-along")
    }

    func testWordCardsSapFirstWithMeaningsAndExamples() throws {
        let cards = try XCTUnwrap(library.book(level: 1)).pages.compactMap(\.card)
        XCTAssertEqual(cards.map(\.word), ["sap", "sat", "pat"])
        XCTAssertEqual(cards.map(\.meaning), ["Liquid that moves through a plant or tree.",
                                              "Rested on a seat or on the ground.",
                                              "A gentle tap with your hand."])
        XCTAssertEqual(cards.map(\.example), ["Pat saw a drop of sap.", "Pat sat by the pond.", "Mama gave Pat a gentle pat."])
        XCTAssertEqual(cards.map(\.wordAudio), ["word_sap", "word_sat", "word_pat"])
        XCTAssertEqual(cards[0].picture, "sap_golden_drop")
        XCTAssertEqual(cards[0].soundsAudio, "blend_s_a_p")
        XCTAssertEqual(cards[0].soundsLine, "/s/ /æ/ /p/ → sap")
        XCTAssertNil(cards[1].soundsLine)
    }

    // MARK: Rewards (existing rules)

    func testLearnTheWordsAwardsOnceAndTheBigTrophyComesAfterTheStory() throws {
        let book = try XCTUnwrap(library.book(level: 1))
        var data = ProgressData()
        XCTAssertEqual(data.finishPage(book.pages[0], in: book, library: library).pageTrophy, "l1.song")
        XCTAssertTrue(data.finishPage(book.pages[0], in: book, library: library).isEmpty, "singing again awards nothing")
        for page in book.pages.dropFirst().dropLast() {
            XCTAssertNil(data.finishPage(page, in: book, library: library).levelTrophy, page.id)
        }
        let last = data.finishPage(book.pages.last!, in: book, library: library)
        XCTAssertEqual(last.pageTrophy, "l1.p5")
        XCTAssertEqual(last.levelTrophy, 1, "the big trophy comes after the last story page")
    }

    func testTrophiesEarnedBeforeTheSongArrivedAreKept() throws {
        let book = try XCTUnwrap(library.book(level: 1))
        // A child who finished the old five-page book: page trophies l1.p1–p5 and the big trophy.
        var old = BookProgress()
        old.completedPages = ["l1.p1", "l1.p2", "l1.p3", "l1.p4", "l1.p5"]
        old.pageTrophies = old.completedPages
        old.levelTrophy = true
        var data = ProgressData()
        data.books[book.id] = old
        XCTAssertEqual(data.completedLevels, [1], "a finished Level 1 stays finished")
        XCTAssertTrue(data.isUnlocked(book, in: library))
        // The new pages earn their own small trophies; the big trophy is not awarded twice.
        let song = data.finishPage(book.pages[0], in: book, library: library)
        XCTAssertEqual(song.pageTrophy, "l1.song")
        XCTAssertNil(song.levelTrophy)
        XCTAssertTrue(data.book(book.id).pageTrophies.isSuperset(of: old.pageTrophies))
    }

    // MARK: Playback rules (song and speech never overlap)

    func testSongOpensStoppedAtTheStart() {
        let playback = SongPlayback()
        XCTAssertEqual(playback.phase, .stopped)
        XCTAssertEqual(playback.position, 0)
        XCTAssertFalse(playback.isPlaying)
    }

    func testPlayStopsSpeechAndHoldsTheMusicLoop() {
        var playback = SongPlayback()
        XCTAssertEqual(playback.play(), [.stopSpeech, .holdMusic(true), .startAudio(at: 0)])
        XCTAssertTrue(playback.isPlaying)
        XCTAssertEqual(playback.play(), [], "a second tap does nothing")
    }

    func testPauseKeepsThePlaceAndPlayResumesThere() {
        var playback = SongPlayback()
        _ = playback.play()
        XCTAssertEqual(playback.pause(at: 42.5), [.pauseAudio, .holdMusic(false)])
        XCTAssertEqual(playback.phase, .paused)
        XCTAssertEqual(playback.play(), [.stopSpeech, .holdMusic(true), .startAudio(at: 42.5)])
    }

    func testRestartSingsFromTheBeginning() {
        var playback = SongPlayback()
        _ = playback.play()
        _ = playback.pause(at: 80)
        XCTAssertEqual(playback.restart(), [.stopSpeech, .holdMusic(true), .startAudio(at: 0)])
        XCTAssertEqual(playback.position, 0)
        XCTAssertTrue(playback.isPlaying)
    }

    func testASpokenWordStopsTheSong() {
        var playback = SongPlayback()
        _ = playback.play()
        XCTAssertEqual(playback.speechWillStart(), [.stopAudio, .holdMusic(false)])
        XCTAssertEqual(playback.phase, .stopped)
        XCTAssertEqual(playback.position, 0)
        XCTAssertEqual(playback.speechWillStart(), [], "speech with no song playing changes nothing")

        _ = playback.play()
        _ = playback.pause(at: 12)
        XCTAssertEqual(playback.speechWillStart(), [.stopAudio, .holdMusic(false)], "a paused song is released too")
        XCTAssertEqual(playback.position, 0)
    }

    func testLeavingThePageGoesBackToZeroPaused() {
        var playback = SongPlayback()
        _ = playback.play()
        _ = playback.pause(at: 30)
        XCTAssertEqual(playback.stop(), [.stopAudio, .holdMusic(false)])
        XCTAssertEqual(playback.phase, .stopped)
        XCTAssertEqual(playback.position, 0)
        XCTAssertEqual(playback.stop(), [], "stopping twice is harmless")
    }

    func testReachingTheEndReleasesTheMusic() {
        var playback = SongPlayback()
        _ = playback.play()
        XCTAssertEqual(playback.finished(), [.holdMusic(false)])
        XCTAssertEqual(playback.phase, .stopped)
    }

    func testLinesHighlightOnlyWithCheckedTimings() {
        func song(_ timings: [Double]?) -> Song {
            Song(id: "t", book: 1, title: "T", status: .ready, audio: "a", picture: "p",
                 sections: [SongSection(label: "V", lines: ["one", "two", "three"])], timings: timings, credit: nil)
        }
        XCTAssertNil(song(nil).lineIndex(at: 5))
        XCTAssertNil(song([1, 2]).lineIndex(at: 5), "a timing per line is required")
        XCTAssertNil(song([1, 3, 2]).lineIndex(at: 5), "timings must run forward")
        let timed = song([1, 4, 9])
        XCTAssertNil(timed.lineIndex(at: 0.5))
        XCTAssertEqual(timed.lineIndex(at: 1), 0)
        XCTAssertEqual(timed.lineIndex(at: 5), 1)
        XCTAssertEqual(timed.lineIndex(at: 60), 2)
    }
}

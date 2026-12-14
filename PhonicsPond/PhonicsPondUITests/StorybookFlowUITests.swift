import XCTest

/// End-to-end flows on an iPad simulator (landscape).
/// v1.3: Book 1 is Page 1 the sing-along, Pages 2–4 the word cards (sap, sat, pat), Pages 5–9 the story.
/// Narration and phoneme recordings are on hold: every flow must complete without them.
final class StorybookFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication()
    }

    private func launch(reset: Bool = true, extra: [String] = []) {
        app.launchArguments = (reset ? ["-uiTestReset"] : []) + extra
        app.launch()
    }

    private func el(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    private func tapWhenReady(_ id: String, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line) {
        let e = el(id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) exists", file: file, line: line)
        e.tap()
    }

    private func pageChip() -> String { el("story.pageChip").label }

    /// Book 1: sing-along + 3 word cards + 5 story pages.
    private let pages = 9
    private let firstStoryPage = 5

    /// Finishes the open page ("Learn the words" on the sing-along, "Next page" elsewhere).
    private func finishOpenPage(file: StaticString = #filePath, line: UInt = #line) {
        let learn = el("song.learnWords")
        tapWhenReady(learn.waitForExistence(timeout: 2) ? "song.learnWords" : "story.next", file: file, line: line)
    }

    /// Finishes the open page and accepts its small trophy.
    private func advance(file: StaticString = #filePath, line: UInt = #line) {
        finishOpenPage(file: file, line: line)
        tapWhenReady("trophy.nextPage", file: file, line: line)
    }

    /// Opens Level 1 from Home and moves past the song and the word cards to the first story page.
    private func openToStory() {
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        for _ in 1..<firstStoryPage { advance() }
        XCTAssertEqual(pageChip(), "Level 1 · Page \(firstStoryPage) of \(pages)")
    }

    /// Opens Level 1 from Home and reads every page, accepting each small trophy.
    private func readLevelOne() {
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        for n in 1..<pages {
            XCTAssertTrue(el("story.pageChip").waitForExistence(timeout: 5))
            XCTAssertEqual(pageChip(), "Level 1 · Page \(n) of \(pages)")
            advance()
        }
        XCTAssertEqual(pageChip(), "Level 1 · Page \(pages) of \(pages)")
        tapWhenReady("story.finish")
    }

    private func openGrownUps() {
        let lock = app.buttons["Grown-ups"]
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        lock.press(forDuration: 3.4)
        XCTAssertTrue(app.navigationBars["Grown-ups"].waitForExistence(timeout: 3))
    }

    // MARK: Home

    func testHomeOpensAllThreeDestinations() {
        launch()
        tapWhenReady("home.storybook")
        XCTAssertTrue(el("cover.l1").waitForExistence(timeout: 5), "Storybook shelf")
        app.buttons["Home"].tap()

        tapWhenReady("home.phonics")
        XCTAssertTrue(el("tile.s").waitForExistence(timeout: 5), "Phonics sound tabs")
        XCTAssertTrue(app.staticTexts["Listen and repeat"].exists)
        app.buttons["Home"].tap()

        tapWhenReady("home.stickers")
        XCTAssertTrue(el("stickers.empty").waitForExistence(timeout: 5), "nothing finished yet")
        XCTAssertTrue(el("stickers.trophies").exists)
    }

    func testShelfShowsTwelveCoversOnTwoScreens() {
        launch()
        tapWhenReady("home.storybook")
        for level in 1...6 { XCTAssertTrue(el("cover.l\(level)").waitForExistence(timeout: 5), "cover \(level)") }
        XCTAssertTrue(el("cover.l1").isEnabled, "Level 1 opens on first launch")
        XCTAssertFalse(el("cover.l2").isEnabled, "later levels stay locked")
        XCTAssertTrue(el("cover.l2").label.contains("coming soon"))
        XCTAssertTrue(el("cover.l2").label.contains("new song coming soon"), "Books 2–12 wait for their songs")
        XCTAssertFalse(el("cover.l1").label.contains("new song coming soon"), "Book 1's song is ready")
        app.buttons["Next shelf"].tap()
        for level in 7...12 { XCTAssertTrue(el("cover.l\(level)").waitForExistence(timeout: 5), "cover \(level)") }
        app.buttons["Previous shelf"].tap()
        XCTAssertTrue(el("cover.l1").waitForExistence(timeout: 5))
    }

    // MARK: Story

    func testUnfinishedBookReopensAtPageOne() {
        launch()
        tapWhenReady("home.storybook")
        XCTAssertTrue(el("cover.l1").label.hasSuffix("Open book"))
        tapWhenReady("cover.l1")
        XCTAssertTrue(el("song.title").waitForExistence(timeout: 5), "Page 1 is the sing-along")
        advance()
        XCTAssertEqual(el("card.word").label, "word sap")
        advance()
        XCTAssertEqual(el("card.word").label, "word sat")
        XCTAssertEqual(pageChip(), "Level 1 · Page 3 of \(pages)")

        // Leave the book and open it again: Page 1, the sing-along.
        tapWhenReady("story.back")
        tapWhenReady("cover.l1")
        XCTAssertEqual(pageChip(), "Level 1 · Page 1 of \(pages)")
        XCTAssertTrue(el("song.title").exists)

        // After a relaunch too; earned trophies are kept.
        app.terminate()
        launch(reset: false)
        XCTAssertTrue(app.buttons["home.storybook"].label.contains("2 of \(pages) trophies"))
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        XCTAssertEqual(pageChip(), "Level 1 · Page 1 of \(pages)")
        tapWhenReady("song.learnWords")   // already earned: turns the page, no trophy
        XCTAssertFalse(el("trophy.nextPage").waitForExistence(timeout: 1.5), "a reread awards nothing")
        XCTAssertEqual(pageChip(), "Level 1 · Page 2 of \(pages)")
    }

    func testBriefBackgroundKeepsTheOpenPage() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        for _ in 0..<2 { advance() }
        XCTAssertEqual(pageChip(), "Level 1 · Page 3 of \(pages)")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(el("story.pageChip").waitForExistence(timeout: 5))
        XCTAssertEqual(pageChip(), "Level 1 · Page 3 of \(pages)", "a short trip to the background keeps the page")
    }

    func testFinishStoryAwardsSmallThenBigTrophyOnce() {
        launch()
        readLevelOne()
        tapWhenReady("trophy.seeBig")
        XCTAssertTrue(app.staticTexts["Level 1 complete!"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Next level, coming soon"].exists, "Level 2 is still being written")
        XCTAssertFalse(app.buttons["Next level, coming soon"].isEnabled)
        tapWhenReady("trophy.bookshelf")
        XCTAssertTrue(el("cover.l1").label.contains("finished"))
        XCTAssertTrue(el("cover.l1").label.hasSuffix("Read again"))

        // Read again: starts at Page 1; no page earns a second trophy; the big trophy shows again.
        tapWhenReady("cover.l1")
        XCTAssertEqual(pageChip(), "Level 1 · Page 1 of \(pages)", "a finished book opens at Page 1")
        for n in 2...pages {
            finishOpenPage()
            XCTAssertFalse(el("trophy.nextPage").exists, "no second small trophy")
            XCTAssertEqual(pageChip(), "Level 1 · Page \(n) of \(pages)")
        }
        tapWhenReady("story.finish")
        XCTAssertFalse(el("trophy.seeBig").waitForExistence(timeout: 1.5), "no second small trophy")
        XCTAssertTrue(app.staticTexts["Level 1 trophy"].waitForExistence(timeout: 3))
        tapWhenReady("trophy.bookshelf")
        app.buttons["Home"].tap()
        tapWhenReady("home.stickers")
        tapWhenReady("stickers.trophies")
        XCTAssertEqual(el("trophies.l1").label, "Level 1: \(pages) of \(pages) page trophies, big trophy earned")

        // Still there after a relaunch.
        app.terminate()
        launch(reset: false)
        tapWhenReady("home.stickers")
        XCTAssertFalse(el("stickers.empty").waitForExistence(timeout: 1.5), "sticker practice stays open")
        tapWhenReady("stickers.trophies")
        XCTAssertEqual(el("trophies.l1").label, "Level 1: \(pages) of \(pages) page trophies, big trophy earned")
    }

    func testStoryWorksWithoutRecordings() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        advance()
        XCTAssertTrue(app.buttons["Hear sap"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Hear sap"].isEnabled, "the new word clip is bundled")
        XCTAssertTrue(app.buttons["Hear the sounds. Audio coming later"].exists, "/s/ /æ/ /p/ needs a human recording")
        XCTAssertFalse(app.buttons["Hear the sounds. Audio coming later"].isEnabled)
        for _ in 0..<3 { advance() }
        let readToMe = app.buttons["Read to me. Audio coming later"]
        XCTAssertTrue(readToMe.waitForExistence(timeout: 5), "narration is on hold")
        XCTAssertFalse(readToMe.isEnabled)
        XCTAssertTrue(app.buttons["Hear sounds. Audio coming later"].exists, "blend recording is on hold")
        XCTAssertTrue(app.buttons["word sat"].isEnabled, "the existing word clip still plays")
        tapWhenReady("story.next")
        XCTAssertTrue(el("trophy.nextPage").waitForExistence(timeout: 3), "pages complete without audio")
    }

    func testRapidTapsNeverDoubleAward() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        let learn = el("song.learnWords")
        XCTAssertTrue(learn.waitForExistence(timeout: 5))
        learn.tap(); learn.tap(); learn.tap()
        tapWhenReady("trophy.nextPage")
        XCTAssertEqual(pageChip(), "Level 1 · Page 2 of \(pages)", "one page per finish")
        let next = el("story.next")
        next.tap(); next.tap(); next.tap()
        tapWhenReady("trophy.nextPage")
        XCTAssertEqual(pageChip(), "Level 1 · Page 3 of \(pages)", "one card per finish")
    }

    // MARK: Sing along (v1.3)

    func testBookOpensOnThePausedSingAlong() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        XCTAssertTrue(el("song.title").waitForExistence(timeout: 5))
        XCTAssertEqual(el("song.title").label, "Pat and the Golden Drop")
        XCTAssertEqual(pageChip(), "Level 1 · Page 1 of \(pages)")
        XCTAssertEqual(el("song.playPause").label, "Play", "never starts by itself")
        XCTAssertTrue(el("song.time").label.hasPrefix("0 seconds of"), el("song.time").label)
        XCTAssertFalse(app.buttons["Read to me"].exists, "no Read to me on the sing-along")

        // The exact lyrics, in large text, scrolled by hand.
        let lyrics = el("song.lyrics")
        XCTAssertTrue(lyrics.exists)
        XCTAssertTrue(app.staticTexts["Pat sat by the pond one night."].exists)
        lyrics.swipeUp()
        XCTAssertTrue(app.staticTexts["Pat closed his eyes. \u{201C}Goodnight, goodnight.\u{201D}"].waitForExistence(timeout: 3))
    }

    func testPlayPauseAndRestart() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        tapWhenReady("song.playPause")
        XCTAssertEqual(el("song.playPause").label, "Pause")
        XCTAssertTrue(el("song.time").waitForLabel(notPrefix: "0 seconds", timeout: 6), "the song plays offline")
        tapWhenReady("song.playPause")
        XCTAssertEqual(el("song.playPause").label, "Play")
        let pausedAt = el("song.time").label
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(el("song.time").label, pausedAt, "Pause keeps the place")
        tapWhenReady("song.restart")
        XCTAssertEqual(el("song.playPause").label, "Pause", "Restart sings from the beginning")
        XCTAssertTrue(el("song.time").label.hasPrefix("0 seconds") || el("song.time").label.hasPrefix("1 seconds"))
    }

    func testLeavingTheSongStopsItAndReopeningStartsAtZero() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        tapWhenReady("song.playPause")
        XCTAssertTrue(el("song.time").waitForLabel(notPrefix: "0 seconds", timeout: 6))
        tapWhenReady("story.back")
        tapWhenReady("cover.l1")
        XCTAssertEqual(el("song.playPause").label, "Play", "reopens paused")
        XCTAssertTrue(el("song.time").label.hasPrefix("0 seconds of"), "back at the start")

        // The app going to the background stops the song too.
        tapWhenReady("song.playPause")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(el("song.playPause").waitForExistence(timeout: 5))
        XCTAssertEqual(el("song.playPause").label, "Play")
        XCTAssertTrue(el("song.time").label.hasPrefix("0 seconds of"))
    }

    func testLearnTheWordsStopsTheSongAndOpensTheSapCard() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        tapWhenReady("song.playPause")
        tapWhenReady("song.learnWords")
        XCTAssertEqual(el("trophy.nextPage").label, "Learn the words")
        tapWhenReady("trophy.nextPage")
        XCTAssertFalse(el("song.playPause").exists, "the song page is gone and its song stopped")
        XCTAssertEqual(el("card.word").label, "word sap")
        XCTAssertEqual(el("card.meaning").label, "Liquid that moves through a plant or tree.")
        XCTAssertEqual(el("card.example").label, "Example: Pat saw a drop of sap.")
        XCTAssertEqual(el("card.count").label, "Word 1 of 3")
        XCTAssertTrue(el("card.soundsLine").exists)
        XCTAssertTrue(app.buttons["Hear sap"].isEnabled)
        app.buttons["Hear sap"].tap()

        advance()
        XCTAssertEqual(el("card.word").label, "word sat")
        XCTAssertEqual(el("card.example").label, "Example: Pat sat by the pond.")
        advance()
        XCTAssertEqual(el("card.word").label, "word pat")
        XCTAssertEqual(el("card.example").label, "Example: Mama gave Pat a gentle pat.")
        advance()
        XCTAssertTrue(el("story.line").waitForExistence(timeout: 5), "then the story")
        XCTAssertEqual(el("story.line").label, "Pat sat.")
    }

    // MARK: Word-by-word highlight (v1.4)

    private let songLength: Double = 135

    /// Taps the progress bar at `seconds` into Book 1's song.
    private func seek(to seconds: Double) {
        let bar = el("song.progress")
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        bar.coordinate(withNormalizedOffset: CGVector(dx: seconds / songLength, dy: 0.5)).tap()
    }

    private func lineValue(_ line: String) -> String { (el("song.line.\(line)").value as? String) ?? "" }

    func testHighlightFollowsTheSingingAndFreezesOnPause() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        XCTAssertTrue(el("song.line.s0.l0").waitForExistence(timeout: 5))
        XCTAssertEqual(lineValue("s0.l0"), "", "paused at 0:00: nothing highlighted")
        tapWhenReady("song.playPause")
        let first = NSPredicate(format: "value BEGINSWITH 'singing'")
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: first, object: el("song.line.s0.l0"))], timeout: 4),
                       .completed, "“Pat sat by the pond one night” lights up word by word")
        tapWhenReady("song.playPause")
        let frozen = lineValue("s0.l0")
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(lineValue("s0.l0"), frozen, "Pause freezes the highlight on the current word")
        tapWhenReady("song.playPause")   // resume from the real position
        XCTAssertEqual(el("song.playPause").label, "Pause")
    }

    func testSeekShowsTheRightWordAndLineAtOnce() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        seek(to: 75)   // the held third "Goodnight," of the chorus
        XCTAssertEqual(lineValue("s2.l1"), "singing Goodnight,")
        XCTAssertTrue(el("song.line.s2.l1").isHittable, "the lyrics scrolled to the chorus")
        XCTAssertEqual(el("song.playPause").label, "Play", "seeking doesn't start the song")
        // Held note: still the same word a moment later while singing.
        tapWhenReady("song.playPause")
        Thread.sleep(forTimeInterval: 1.0)
        XCTAssertEqual(lineValue("s2.l1"), "singing Goodnight,", "a held note keeps its word")
        tapWhenReady("song.playPause")
        // Instrumental break: no word anywhere nearby.
        seek(to: 101)
        XCTAssertEqual(lineValue("s2.l3"), "")
        XCTAssertEqual(lineValue("s3.l0"), "")
    }

    func testRestartClearsTheHighlightAndScrollsBackToVerseOne() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        seek(to: 110)
        XCTAssertTrue(lineValue("s3.l0").hasPrefix("singing"))
        tapWhenReady("song.restart")
        XCTAssertTrue(el("song.line.s0.l0").isHittable, "back at the first verse")
        XCTAssertEqual(lineValue("s3.l0"), "")
        XCTAssertEqual(el("song.playPause").label, "Pause")
    }

    func testOpeningTheWordCardsStopsTheSongAndItsHighlight() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        tapWhenReady("song.playPause")
        Thread.sleep(forTimeInterval: 2)
        tapWhenReady("song.learnWords")
        tapWhenReady("trophy.nextPage")
        XCTAssertEqual(el("card.word").label, "word sap")
        XCTAssertFalse(el("song.lyrics").exists)
        tapWhenReady("story.back")
        tapWhenReady("cover.l1")
        XCTAssertEqual(el("song.playPause").label, "Play", "reopens paused")
        XCTAssertTrue(el("song.time").label.hasPrefix("0 seconds of"))
        XCTAssertEqual(lineValue("s0.l0"), "")
    }

    func testBonusSingAlongIsComingSoonOutsideTheLevels() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("shelf.bonusSong")
        XCTAssertTrue(el("song.title").waitForExistence(timeout: 5))
        XCTAssertEqual(el("song.title").label, "Where the Lanterns Lead")
        XCTAssertTrue(el("song.comingSoon").exists)
        XCTAssertFalse(el("song.playPause").exists, "nothing to play yet")
        XCTAssertFalse(el("story.pageChip").exists, "not a numbered book")
        tapWhenReady("bonus.back")
        XCTAssertTrue(el("cover.l1").waitForExistence(timeout: 5))
        XCTAssertFalse(el("cover.l2").isEnabled, "the bonus never unlocks a level")
    }

    // MARK: Stickers

    func testStickerPracticeAfterLevelOneWithFilter() {
        launch()
        readLevelOne()
        tapWhenReady("trophy.seeBig")
        tapWhenReady("trophy.bookshelf")
        app.buttons["Home"].tap()
        tapWhenReady("home.stickers")
        XCTAssertFalse(el("stickers.empty").waitForExistence(timeout: 1.5))

        tapWhenReady("stickers.randomWord")
        let card = el("stickers.card")
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        let words = ["sat", "tap", "pat", "at", "sap"]
        XCTAssertTrue(words.contains(card.label), card.label)
        var seen: Set<String> = [card.label]
        for _ in 1..<words.count {
            tapWhenReady("stickers.another")
            seen.insert(el("stickers.card").label)
        }
        XCTAssertEqual(seen.count, words.count, "no repeats until all five words are drawn")

        tapWhenReady("stickers.randomSound")
        XCTAssertTrue(["s", "a", "t", "p"].contains(el("stickers.card").label))

        tapWhenReady("stickers.filter")
        app.buttons["Level 1"].firstMatch.tap()
        XCTAssertEqual(el("stickers.filter").label, "Practise from: Level 1")
        tapWhenReady("stickers.randomWord")
        XCTAssertTrue(el("stickers.card").waitForExistence(timeout: 3))
    }

    // MARK: Grown-ups and settings

    func testGrownUpAreaNeedsThreeSecondHold() {
        launch()
        let lock = app.buttons["Grown-ups"]
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        lock.tap()
        XCTAssertFalse(app.navigationBars["Grown-ups"].waitForExistence(timeout: 1.5), "a quick tap does nothing")
        lock.press(forDuration: 3.4)
        XCTAssertTrue(app.navigationBars["Grown-ups"].waitForExistence(timeout: 3))
    }

    func testMusicToggleIsSavedAcrossLaunches() {
        launch()
        openGrownUps()
        app.staticTexts["Settings"].firstMatch.tap()
        let toggle = app.switches["settings.music"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 3))
        XCTAssertEqual(toggle.value as? String, "1", "music is on by default")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")

        app.terminate()
        launch(reset: false)
        openGrownUps()
        app.staticTexts["Settings"].firstMatch.tap()
        XCTAssertEqual(app.switches["settings.music"].value as? String, "0", "Music Off is remembered")
    }

    // MARK: Phonics

    func testPhonicsListenAndRepeatWithoutMouthShapes() {
        launch()
        tapWhenReady("home.phonics")
        for (g, ipa) in [("s", "/s/"), ("a", "/æ/"), ("t", "/t/"), ("p", "/p/")] {
            XCTAssertTrue(el("tile.\(g)").waitForExistence(timeout: 5), g)
            XCTAssertTrue(el("tile.\(g)").label.hasPrefix("sound \(ipa)"), el("tile.\(g)").label)
        }
        tapWhenReady("tile.p")
        XCTAssertTrue(el("tile.p").isSelected)
        XCTAssertEqual(el("phonics.sound").label, "sound /p/")
        XCTAssertTrue(app.staticTexts["Listen and repeat"].exists)
        XCTAssertTrue(app.staticTexts["Try these words"].exists)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hear sound'")).count, 1, "one Hear sound control")
        XCTAssertTrue(app.buttons["Hear pat"].exists)
        XCTAssertTrue(app.buttons["Hear tap"].exists)
        let mouth = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'mouth'"))
        XCTAssertEqual(mouth.count, 0, "no mouth pictures or mouth instructions")
        let video = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'video'"))
        XCTAssertEqual(video.count, 0, "no video controls in this release")

        // Example rows: picture, word and speaker share one centre line.
        let row = el("phonics.example.pat")
        let speaker = app.buttons["Hear pat"]
        XCTAssertEqual(row.frame.midY, speaker.frame.midY, accuracy: 2)
    }

    // MARK: Alignment and larger text

    private func assertSameCentre(_ ids: [XCUIElement], file: StaticString = #filePath, line: UInt = #line) {
        let centres = ids.map(\.frame.midY)
        guard let first = centres.first else { return }
        for c in centres { XCTAssertEqual(c, first, accuracy: 2, "controls share one centre line", file: file, line: line) }
    }

    func testStoryControlsShareOneRow() {
        launch()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        advance()
        // Word cards: Previous page, "Word 1 of 3" and Next page on one row.
        XCTAssertTrue(el("card.count").waitForExistence(timeout: 5))
        XCTAssertEqual(el("card.count").label, "Word 1 of 3")
        assertSameCentre([el("story.previous"), el("card.count"), el("story.next")])
        assertSameCentre([app.buttons["Hear sap"], app.buttons["Hear the sounds. Audio coming later"]])
        let cardPreviousX = el("story.previous").frame.minX, cardNextX = el("story.next").frame.maxX
        for _ in 0..<3 { advance() }
        XCTAssertTrue(el("story.next").waitForExistence(timeout: 5))
        assertSameCentre([el("story.previous"), app.buttons["word sat"], el("story.next")])
        XCTAssertEqual(el("story.previous").frame.height, el("story.next").frame.height, accuracy: 1)
        let previousX = el("story.previous").frame.minX, nextX = el("story.next").frame.maxX
        XCTAssertEqual(previousX, cardPreviousX, accuracy: 2, "same edges as on the cards")
        XCTAssertEqual(nextX, cardNextX, accuracy: 2)
        for _ in firstStoryPage..<pages { advance() }
        // Last page: "Finish story" in the same place as "Next page", on the same row as the chips.
        let finish = el("story.finish")
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        XCTAssertEqual(finish.label, "Finish story")
        XCTAssertEqual(finish.frame.maxX, nextX, accuracy: 2)
        XCTAssertEqual(el("story.previous").frame.minX, previousX, accuracy: 2)
        assertSameCentre([el("story.previous"), app.buttons["word sat"], finish])
    }

    func testStickerRowsAreAligned() {
        launch()
        readLevelOne()
        tapWhenReady("trophy.seeBig")
        tapWhenReady("trophy.bookshelf")
        app.buttons["Home"].tap()
        tapWhenReady("home.stickers")
        tapWhenReady("stickers.randomWord")
        assertSameCentre([el("stickers.randomWord"), el("stickers.randomSound"), el("stickers.filter")])
        XCTAssertEqual(el("stickers.randomWord").frame.height, el("stickers.filter").frame.height, accuracy: 1)
    }

    func testLabelsFitAtLargerTextSizes() {
        launch(extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        let window = app.windows.firstMatch.frame
        tapWhenReady("home.phonics")
        let hear = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hear sound'")).firstMatch
        XCTAssertTrue(hear.waitForExistence(timeout: 5))
        XCTAssertTrue(window.contains(hear.frame))
        app.buttons["Home"].tap()
        tapWhenReady("home.storybook")
        tapWhenReady("cover.l1")
        let learn = el("song.learnWords")
        XCTAssertTrue(learn.waitForExistence(timeout: 5))
        XCTAssertTrue(window.contains(learn.frame), "Learn the words is not clipped")
        XCTAssertTrue(window.contains(el("song.playPause").frame))
        XCTAssertTrue(window.contains(el("song.restart").frame))
        for _ in 1..<pages { advance() }
        let finish = el("story.finish")
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        XCTAssertTrue(finish.isHittable)
        XCTAssertTrue(window.contains(finish.frame), "Finish story is not clipped")
        XCTAssertTrue(window.contains(el("story.previous").frame))
    }

    // MARK: Motion

    func testStoryCharactersWobbleUnlessReduceMotion() {
        launch()
        openToStory()
        let pat = app.buttons["Pat sitting on a log"].firstMatch
        XCTAssertTrue(pat.waitForExistence(timeout: 5))
        XCTAssertEqual(pat.value as? String, "gently moving")
        pat.tap()   // a brief wobble; the page does not change
        XCTAssertEqual(pageChip(), "Level 1 · Page \(firstStoryPage) of \(pages)")
    }

    func testReduceMotionKeepsCharactersStill() {
        launch(extra: ["-reduceMotion"])
        openToStory()
        let pat = app.buttons["Pat sitting on a log"].firstMatch
        XCTAssertTrue(pat.waitForExistence(timeout: 5))
        XCTAssertEqual(pat.value as? String, "still")
    }
}

private extension XCUIElement {
    /// Waits until the label no longer starts with `prefix` (e.g. the song clock leaving 0 seconds).
    func waitForLabel(notPrefix prefix: String, timeout: TimeInterval) -> Bool {
        let gone = NSPredicate(format: "NOT (label BEGINSWITH %@)", prefix)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: gone, object: self)], timeout: timeout) == .completed
    }
}

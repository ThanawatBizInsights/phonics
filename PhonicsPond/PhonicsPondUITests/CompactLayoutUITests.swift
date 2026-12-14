import UIKit
import XCTest

/// The compact (iPhone) layout. On an iPhone simulator it is the normal layout; on an iPad simulator
/// `-compactLayout` forces it, so both destinations exercise it.
/// Checks: every main control is on screen, hittable, not overlapping its neighbours, and at least
/// 44 pt tall on a phone; the sing-along highlight and "Learn the words" still work.
final class CompactLayoutUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication()
        app.launchArguments = ["-uiTestReset", "-compactLayout"]
        app.launch()
    }

    private func el(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    private var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    /// On screen, hittable, inside the window and (on a phone) at least 44 pt tall.
    private func assertUsable(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let e = el(id)
        XCTAssertTrue(e.waitForExistence(timeout: 5), "\(id) exists", file: file, line: line)
        XCTAssertTrue(e.isHittable, "\(id) is hittable", file: file, line: line)
        let window = app.windows.firstMatch.frame
        XCTAssertTrue(window.insetBy(dx: -1, dy: -1).contains(e.frame), "\(id) \(e.frame) inside \(window)", file: file, line: line)
        if isPhone {
            XCTAssertGreaterThanOrEqual(e.frame.height, 44, "\(id) touch target", file: file, line: line)
        }
    }

    private func assertApart(_ a: String, _ b: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(el(a).frame.intersects(el(b).frame), "\(a) and \(b) overlap", file: file, line: line)
    }

    func testHomeAndShelfFit() {
        for id in ["home.storybook", "home.phonics", "home.stickers"] { assertUsable(id) }
        el("home.storybook").tap()
        for id in ["cover.l1", "cover.l2", "cover.l3", "cover.l4", "cover.l5", "cover.l6"] {
            XCTAssertTrue(el(id).waitForExistence(timeout: 5), id)
            let window = app.windows.firstMatch.frame
            XCTAssertTrue(window.contains(el(id).frame), "\(id) inside the window")
        }
        assertApart("cover.l1", "cover.l4")
        assertUsable("shelf.bonusSong")
    }

    func testSingAlongKeepsItsLayoutAndHighlight() {
        el("home.storybook").tap()
        el("cover.l1").tap()
        for id in ["story.back", "story.pageChip", "song.playPause", "song.restart", "song.progress",
                   "song.lyrics", "song.learnWords"] {
            assertUsable(id)
        }
        // Picture and title on the left, controls and lyrics on the right, Learn the words below.
        XCTAssertLessThan(el("song.title").frame.maxX, el("song.playPause").frame.minX)
        XCTAssertLessThan(el("song.playPause").frame.maxY, el("song.lyrics").frame.minY + 1)
        XCTAssertGreaterThan(el("song.learnWords").frame.minY, el("song.lyrics").frame.maxY - 1)

        // The highlight still follows the recording (seek into the held "Goodnight," at 75 s).
        let bar = el("song.progress")
        bar.coordinate(withNormalizedOffset: CGVector(dx: 75.0 / 135.0, dy: 0.5)).tap()
        let held = el("song.line.s2.l1")
        XCTAssertTrue(held.waitForExistence(timeout: 3))
        XCTAssertEqual(held.value as? String, "singing Goodnight,")

        el("song.learnWords").tap()
        el("trophy.nextPage").tap()
        for id in ["card.word", "card.hearWord", "story.previous", "story.next"] { assertUsable(id) }
        assertApart("card.hearWord", "story.next")
    }

    func testStoryPageControlsFit() {
        el("home.storybook").tap()
        el("cover.l1").tap()
        el("song.learnWords").tap()
        el("trophy.nextPage").tap()
        for _ in 0..<3 {
            el("story.next").tap()
            if el("trophy.nextPage").waitForExistence(timeout: 2) { el("trophy.nextPage").tap() }
        }
        XCTAssertEqual(el("story.pageChip").label, "Level 1 · Page 5 of 9")
        for id in ["story.line", "story.previous", "story.next"] { assertUsable(id) }
        assertApart("story.line", "story.next")
    }

    func testPhonicsAndStickersFit() {
        el("home.phonics").tap()
        for id in ["phonics.level", "phonics.sound"] { assertUsable(id) }
        let window = app.windows.firstMatch.frame
        let examples = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'phonics.example.'"))
        for i in 0..<examples.count {
            XCTAssertTrue(window.contains(examples.element(boundBy: i).frame), "example \(i) inside the window")
        }
        app.buttons["Home"].firstMatch.tap()
        el("home.stickers").tap()
        assertUsable("stickers.trophies")
        XCTAssertTrue(el("stickers.empty").waitForExistence(timeout: 5))
        XCTAssertTrue(window.contains(el("stickers.empty").frame))
    }
}

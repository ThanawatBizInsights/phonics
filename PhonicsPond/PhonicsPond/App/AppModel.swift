import Foundation
import Observation

/// App-wide state: content, saved progress, audio and the current screen.
@MainActor
@Observable
final class AppModel {
    enum Route: Equatable {
        case home
        case shelf
        case story(bookID: String, page: Int)
        case phonics(level: Int)
        case sound(level: Int, tileID: String)
        case stickers
        case trophies
        /// A bonus sing-along outside the numbered levels.
        case bonusSong(id: String)
        // Retired from navigation in v1.1 (kept so the old Level 1 lesson code still builds).
        case lesson(page: Int, resume: Bool)
        case stickerBook
    }

    var route: Route = .home
    var showParentArea = false
    /// Changes every time a lesson is opened, so a fresh lesson view is built.
    private(set) var lessonSession = 0

    let level = 1
    let curriculum: Curriculum
    let plan: LessonPlan
    let store: ProgressStore
    let audio: AudioPlayer
    let music: MusicPlayer
    /// The sing-along song on a book's first page (never plays over speech or the music loop).
    let song: SongPlayer
    let songbook: Songbook
    let library: StoryLibrary
    let phonicsCatalog: PhonicsCatalog
    /// Content problems found at launch (shown in the grown-up area; should be empty).
    let contentIssues: [EligibilityIssue]
    private let bundle: Bundle

    init(store: ProgressStore = ProgressStore(), bundle: Bundle = .main) {
        do {
            curriculum = try Curriculum.load(from: bundle)
            plan = try LessonPlan.load(level: 1, bundle: bundle)
            library = try StoryLibrary.load(from: bundle)
            phonicsCatalog = try PhonicsCatalog.load(from: bundle)
            songbook = try Songbook.load(from: bundle)
        } catch {
            fatalError("Phonics Pond content failed to load: \(error)")
        }
        self.store = store
        self.bundle = bundle
        #if DEBUG
        // UI tests start from a clean device state.
        if ProcessInfo.processInfo.arguments.contains("-uiTestReset") { store.reset() }
        #endif
        audio = AudioPlayer(bundle: bundle)
        music = MusicPlayer(enabled: store.data.settings.musicOn, bundle: bundle)
        song = SongPlayer(bundle: bundle)
        contentIssues = EligibilityValidator.validate(curriculum) + EligibilityValidator.validate(plan, against: curriculum)
        #if DEBUG
        for issue in contentIssues { print("[content] \(issue)") }
        #endif
        audio.effectsEnabled = store.data.settings.chime
        // Background music ducks while teaching audio plays (ready for the voice recordings).
        let music = self.music
        audio.onSpeechChange = { speaking in music.duck(speaking) }
        // The song and spoken clips never overlap: Play stops speech; any spoken clip stops the song.
        // While the song plays, the background loop pauses.
        let audio = self.audio, song = self.song
        song.stopSpeech = { audio.stop() }
        song.holdMusic = { on in music.hold(on) }
        audio.onWillPlay = { song.speechWillStart() }
    }

    var levelDefinition: LevelDefinition? { curriculum.level(level) }
    var levelLetters: [String] { levelDefinition?.graphemes.map(\.grapheme) ?? [] }
    var pageCount: Int { plan.pages.count }
    var todayPage: Int { store.data.todayPage(level: level, pageCount: pageCount) }
    var hasPageInProgress: Bool { store.data.pageInProgress(level: level, pageCount: pageCount) != nil }

    /// Home's one big button.
    func openToday() {
        openPage(todayPage)
    }

    func openPage(_ page: Int) {
        stopAllAudio()
        audio.needsReplayCue = false   // a deliberate tap, not a return from an interruption
        lessonSession += 1
        route = .lesson(page: page, resume: store.data.isResuming(level: level, page: page))
    }

    func goHome() {
        stopAllAudio()
        audio.needsReplayCue = false
        route = .home
    }

    func openStickerBook() {
        stopAllAudio()
        route = .stickerBook
    }

    func openParentArea() {
        stopAllAudio()
        showParentArea = true
    }

    // MARK: Storybook, Phonics, Stickers (v1.1)

    func openShelf() {
        stopAllAudio()
        route = .shelf
    }

    /// Opens a book. Books always start at Page 1, whether new, unfinished or finished,
    /// from the shelf, Home, Grown-ups or the level trophy. Trophies and unlocks are untouched.
    /// (A short trip to the background keeps the open page: the story view stays alive.)
    func openStory(_ bookID: String, page: Int? = nil) {
        guard let book = library.book(id: bookID), store.data.isUnlocked(book, in: library) else { return }
        stopAllAudio()
        let target = StoryLibrary.openingPage(requested: page, pageCount: book.pages.count)
        store.update { $0.setStoryPosition(bookID: bookID, page: target) }   // remembers the last book for Home
        route = .story(bookID: bookID, page: target)
    }

    /// "Level 1 · 3 of 5 trophies" (or "Level 1 · finished") for the Home card, once a book has been opened.
    var storyProgressLine: String? {
        guard let id = store.data.lastBook, let book = library.book(id: id) else { return nil }
        let p = store.data.book(id)
        if p.levelTrophy { return "Level \(book.level) · finished" }
        return "Level \(book.level) · \(p.pageTrophies.count) of \(book.pages.count) trophies"
    }

    func openPhonics(level: Int? = nil) {
        stopAllAudio()
        route = .phonics(level: level ?? unlockedLevels.last ?? 1)
    }

    func openSound(level: Int, tileID: String) {
        stopAllAudio()
        route = .sound(level: level, tileID: tileID)
    }

    func openStickers() {
        stopAllAudio()
        route = .stickers
    }

    func openTrophies() {
        stopAllAudio()
        route = .trophies
    }

    /// Levels a child can open in Phonics and Storybook.
    var unlockedLevels: [Int] {
        library.books.filter { store.data.isUnlocked($0, in: library) }.map(\.level).sorted()
    }

    /// Leaving a screen: the song (back to 0:00) and any spoken clip stop.
    func stopAllAudio() {
        song.stop()
        audio.stop()
    }

    func openBonusSong(_ id: String) {
        guard songbook.song(id: id)?.isBonus == true else { return }
        stopAllAudio()
        route = .bonusSong(id: id)
    }

    /// The song for a sing-along page, if any.
    func song(for page: StoryPage) -> Song? { page.song.flatMap { songbook.song(id: $0) } }

    @ObservationIgnored private var timingCache: [String: SongTiming.LoadResult] = [:]

    /// The song's word timing, checked once per launch against the bundled recording (SHA-256).
    func timing(for song: Song) -> SongTiming.LoadResult {
        if let cached = timingCache[song.id] { return cached }
        let result = SongTiming.load(for: song, bundle: bundle, audioURL: { id in self.song.url(for: id) })
        timingCache[song.id] = result
        return result
    }

    func setMusic(_ on: Bool) {
        store.update { $0.settings.musicOn = on }
        music.setEnabled(on)
    }

    /// Music sits lower under reading and phonics screens.
    func musicLevel(for route: Route) -> MusicPlayer.Level {
        switch route {
        case .story, .phonics, .sound, .lesson, .bonusSong: return .reading
        default: return .home
        }
    }

    // MARK: Content lookups

    func word(_ text: String) -> WordEntry? { curriculum.word(text, through: level) }

    func phonemeID(_ letter: String) -> String {
        curriculum.grapheme(letter, through: level)?.audio ?? "phoneme_\(letter)"
    }

    func wordID(_ text: String) -> String { word(text)?.audio ?? "word_\(text)" }

    /// The letter's taught sound (never its alphabet name). `highlight` lights the tapped tile while it plays.
    func playPhoneme(_ letter: String, highlight: String? = nil, then completion: (() -> Void)? = nil) {
        audio.play(phonemeID(letter), highlight: highlight, then: completion)
    }

    /// The natural whole-word recording.
    func playWord(_ text: String, highlight: String? = nil, then completion: (() -> Void)? = nil) {
        audio.play(wordID(text), highlight: highlight, then: completion)
    }

    /// "Hear the sounds": the recorded blending model (e.g. blend_s_a_t) when there is one,
    /// otherwise each taught sound in turn, lighting the matching letter (`highlightPrefix` + index).
    func playSounds(of word: String, highlightPrefix: String, then completion: (() -> Void)? = nil) {
        let model = AudioID.blend(word)
        if audio.isAvailable(model) {
            audio.play(model, highlight: highlightPrefix + "all", then: completion)
        } else {
            playLetters(Array(word.map { String($0) }.enumerated()), prefix: highlightPrefix, then: completion)
        }
    }

    private func playLetters(_ letters: [(offset: Int, element: String)], prefix: String, then completion: (() -> Void)?) {
        guard let first = letters.first else { completion?(); return }
        playPhoneme(first.element, highlight: prefix + String(first.offset)) { [weak self] in
            guard let self else { return }
            let rest = Array(letters.dropFirst())
            let expected = self.audio.currentToken
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 350_000_000)
                // A newer tap, a stop, or leaving the screen has taken over: end the sequence.
                guard self.audio.currentToken == expected else { return }
                self.playLetters(rest, prefix: prefix, then: completion)
            }
        }
    }

    func setChime(_ on: Bool) {
        store.update { $0.settings.chime = on }
        audio.effectsEnabled = on
    }

    /// Every Level 1 clip the build can play, in recording-batch order.
    var level1AudioIDs: [String] {
        AudioCatalog.ids(plan: plan, curriculum: curriculum)
            + AudioCatalog.storyIDs(library.book(level: 1), songbook: songbook, excluding: AudioCatalog.ids(plan: plan, curriculum: curriculum))
            + [MusicPlayer.trackID]
    }
}

/// Lists the clips used by a lesson plan (phonemes, words, blends, prompts, effects).
enum AudioCatalog {
    /// A book's own clips: story narration, word-card words and sounds, then its song.
    static func storyIDs(_ book: StoryBook?, songbook: Songbook, excluding known: [String] = []) -> [String] {
        guard let book else { return [] }
        var ids: [String] = []
        func add(_ id: String?) { if let id, !id.isEmpty, !ids.contains(id), !known.contains(id) { ids.append(id) } }
        for page in book.pages where page.hasNarration { add(page.narration) }
        for page in book.pages { add(page.card?.wordAudio); add(page.card?.soundsAudio) }
        add(songbook.song(forBook: book.level)?.audio)
        return ids
    }

    static func ids(plan: LessonPlan, curriculum: Curriculum) -> [String] {
        var phonemes: [String] = []
        var words: [String] = []
        var blends: [String] = []
        func add(_ id: String, to list: inout [String]) { if !list.contains(id) { list.append(id) } }

        for grapheme in curriculum.level(plan.level)?.graphemes ?? [] {
            if let audio = grapheme.audio { add(audio, to: &phonemes) }
        }
        for page in plan.pages {
            for stage in page.stages {
                switch stage.activity {
                case .pictureTap(let list), .readWords(let list):
                    for w in list { add(curriculum.word(w, through: plan.level)?.audio ?? "word_\(w)", to: &words) }
                case .oralBlend(let list):
                    for w in list {
                        add(curriculum.word(w, through: plan.level)?.audio ?? "word_\(w)", to: &words)
                        add(AudioID.blend(w), to: &blends)
                    }
                case .wordBuilder(_, let build, let change):
                    for w in [build, change] {
                        add(curriculum.word(w, through: plan.level)?.audio ?? "word_\(w)", to: &words)
                        add(AudioID.blend(w), to: &blends)
                    }
                case .lastSound(let rounds, _):
                    for w in rounds { add(curriculum.word(w, through: plan.level)?.audio ?? "word_\(w)", to: &words) }
                default:
                    break
                }
            }
        }
        return phonemes + words + blends + Prompt.allCases.map(\.rawValue) + Effect.allCases.map(\.rawValue)
    }
}

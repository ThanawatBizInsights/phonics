import SwiftUI
import UIKit

// MARK: - Sing-along (first page of every book, and bonus songs)

/// The illustrated sing-along: picture and title on the left; Play/Pause, Restart and the progress bar
/// right above the exact sung lyrics on the right. It always appears stopped at 0:00.
///
/// With word timing for the bundled recording (`SongTiming`), the word being sung gets a soft golden
/// background, read from the audio player's own position; the lyrics panel (only) scrolls gently to keep
/// the line in view. Every word keeps the same padding whether highlighted or not, so nothing reflows.
/// Without timing the lyrics are shown in full and scrolled by hand.
struct SingAlongPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(\.u) private var u
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.reducedStoryMotion) private var reducedMotion
    let song: Song
    var width: CGFloat = 1150
    var height: CGFloat = 600
    /// iPhone: a smaller picture, so the right side keeps room for the controls and a few lyric lines.
    private var compact: Bool { CanvasSize.isCompact }

    private var player: SongPlayer { app.song }
    private var playable: Bool { song.isReady && player.isAvailable(song.audio) }
    private var timing: SongTiming? {
        guard playable, case .ready(let timing) = app.timing(for: song) else { return nil }
        return timing
    }

    var body: some View {
        HStack(alignment: .top, spacing: u(compact ? 22 : 26)) {
            VStack(spacing: u(compact ? 8 : 14)) {
                SongPicture(name: song.picture, size: u(compact ? 260 : 430))
                Text(song.title)
                    .font(Typeface.child(u(compact ? 26 : 30)))
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("song.title")
            }
            .frame(width: u(compact ? 270 : 440))

            VStack(alignment: .leading, spacing: u(compact ? 8 : 14)) {
                if playable { controls } else { comingSoon }
                lyrics
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(u(compact ? 20 : 26))
        .frame(width: u(width), height: u(height))
        .creamPanel(radius: 40)
        .onAppear { app.song.load(playable ? song.audio : nil) }   // always paused at 0:00
        .onDisappear { app.song.stop() }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: u(compact ? 4 : 10)) {
            HStack(alignment: .center, spacing: u(14)) {
                PillButton(title: player.isPlaying ? "Pause" : "Play",
                           symbol: player.isPlaying ? "pause.fill" : "play.fill", width: 200) {
                    player.togglePlay()
                }
                .accessibilityIdentifier("song.playPause")
                PillButton(title: "Restart", symbol: "arrow.counterclockwise", width: 240, style: .lavender) {
                    player.restart()
                }
                .accessibilityIdentifier("song.restart")
                Spacer(minLength: 0)
                Text("\(Self.clock(player.currentTime)) / \(Self.clock(player.duration))")
                    .font(.system(size: u(20), weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(Palette.inkSoft)
                    .accessibilityLabel("\(Self.spoken(player.currentTime)) of \(Self.spoken(player.duration))")
                    .accessibilityIdentifier("song.time")
            }
            .alignedRow()
            progressBar
        }
    }

    /// Drag or tap to move through the song; VoiceOver adjusts it in 5-second steps.
    private var progressBar: some View {
        GeometryReader { geo in
            let knob = u(26)
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.lavender).frame(height: u(12))
                Capsule().fill(Palette.blue).frame(width: max(u(12), geo.size.width * player.progress), height: u(12))
                Circle().fill(Palette.blue)
                    .overlay(Circle().stroke(Color.white, lineWidth: u(3)))
                    .frame(width: knob, height: knob)
                    .offset(x: (geo.size.width - knob) * player.progress)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let fraction = min(1, max(0, drag.location.x / max(1, geo.size.width)))
                player.seek(to: fraction * player.duration)
            })
        }
        .frame(height: u(34))
        .accessibilityElement()
        .accessibilityLabel("Song position")
        .accessibilityValue("\(Self.spoken(player.currentTime)) of \(Self.spoken(player.duration))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: player.seek(to: player.position + 5)
            case .decrement: player.seek(to: player.position - 5)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("song.progress")
    }

    private var comingSoon: some View {
        PillLabel(title: "New song coming soon", symbol: "music.note", width: nil, style: .cream,
                  available: false, pending: true)
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("New song coming soon")
            .accessibilityIdentifier("song.comingSoon")
    }

    private static let topID = "lyrics.top"

    private var lyrics: some View {
        let timing = self.timing
        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: true) {
                // Redrawn up to 30 times a second while playing; frozen (paused schedule) while paused.
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !player.isPlaying)) { _ in
                    // Reading these makes a seek or stop redraw the lyrics even while paused.
                    let _ = (player.currentTime, player.seekCount, player.showsWord)
                    let now = player.position
                    let active = player.showsWord ? timing?.cue(at: now) : nil
                    let line = player.showsWord ? timing?.scrollLine(at: now) : nil
                    lyricsText(active: active)
                        .onChange(of: line) { _, newLine in
                            guard let newLine else { return }
                            withAnimation(reducedMotion ? nil : .easeInOut(duration: 0.6)) {
                                proxy.scrollTo(newLine, anchor: UnitPoint(x: 0, y: 0.2))
                            }
                        }
                }
            }
            .onChange(of: player.restartCount) { _, _ in
                withAnimation(reducedMotion ? nil : .easeInOut(duration: 0.6)) {
                    proxy.scrollTo(Self.topID, anchor: .top)
                }
            }
        }
        .accessibilityIdentifier("song.lyrics")
    }

    private func lyricsText(active: WordCue?) -> some View {
        let size = u(34) * ControlMetrics.textScale(dynamicType)
        return VStack(alignment: .leading, spacing: u(compact ? 12 : 18)) {
            Color.clear.frame(height: 0).id(Self.topID)
            if song.sections.isEmpty {
                Text("This book’s new song is still being made. You can still learn the words and read the story.")
                    .font(Typeface.child(u(30)))
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(song.sections.enumerated()), id: \.offset) { sectionIndex, section in
                VStack(alignment: .leading, spacing: u(6)) {
                    Text(section.label)
                        .font(.system(size: u(17), weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.inkSoft)
                        .padding(.horizontal, u(12)).padding(.vertical, u(3))
                        .background(Capsule().fill(Palette.lavender))
                    ForEach(Array(section.lines.enumerated()), id: \.offset) { lineIndex, line in
                        lyricLine(line, section: sectionIndex, line: lineIndex, active: active, size: size)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, u(6))
    }

    private func lyricLine(_ text: String, section: Int, line: Int, active: WordCue?, size: CGFloat) -> some View {
        let lineID = SongTiming.lineID(section: section, line: line)
        let singing = active?.lineID == lineID ? active : nil
        return WordFlowLayout(spacing: u(2), lineSpacing: u(4)) {
            ForEach(Array(SongTiming.tokens(of: text).enumerated()), id: \.offset) { wordIndex, token in
                LyricWord(text: token, size: size,
                          active: singing?.id == SongTiming.wordID(section: section, line: line, word: wordIndex))
            }
        }
        .id(lineID)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityValue(singing.map { "singing \($0.text)" } ?? "")
        .accessibilityIdentifier("song.line.\(lineID)")
    }

    static func clock(_ t: TimeInterval) -> String {
        let s = max(0, Int(t.rounded(.down)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    static func spoken(_ t: TimeInterval) -> String {
        let s = max(0, Int(t.rounded(.down)))
        return s >= 60 ? "\(s / 60) minutes \(s % 60) seconds" : "\(s) seconds"
    }
}

/// A full-bleed illustration in a rounded frame (song scenes and word-card pictures).
struct SongPicture: View {
    @Environment(\.u) private var u
    let name: String
    let size: CGFloat

    var body: some View {
        Group {
            if UIImage(named: name) != nil {
                Image(name).resizable().scaledToFill()
            } else {
                Image(systemName: "photo").font(.system(size: size * 0.3)).foregroundStyle(Palette.inkSoft)
            }
        }
        .frame(width: size, height: size)
        .background(Palette.lavender)
        .clipShape(RoundedRectangle(cornerRadius: u(32), style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Learn the words

/// One vocabulary card: picture, the word, a simple meaning, a short example,
/// and buttons to hear the word (and, when recorded, its sounds one by one).
struct WordCardPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(\.u) private var u
    @Environment(\.dynamicTypeSize) private var dynamicType
    let card: WordCard
    var width: CGFloat = 1150
    var height: CGFloat = 600
    /// iPhone: smaller picture and word, one row of buttons at the standard row height.
    private var compact: Bool { CanvasSize.isCompact }

    private var wordKey: String { "card.\(card.word)" }

    var body: some View {
        HStack(alignment: .center, spacing: u(compact ? 30 : 40)) {
            SongPicture(name: card.picture, size: u(compact ? 300 : 400))
            VStack(alignment: .leading, spacing: u(compact ? 8 : 16)) {
                Text(card.word)
                    .font(.custom("Andika-Bold", fixedSize: u(compact ? 76 : 104)))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, u(16))
                    .background(RoundedRectangle(cornerRadius: u(16))
                        .fill(app.audio.isHighlighted(wordKey) ? Palette.butter : Color.clear))
                    .accessibilityLabel("word \(card.word)")
                    .accessibilityIdentifier("card.word")
                Text(card.meaning)
                    .font(.custom("Andika-Regular", fixedSize: u(compact ? 26 : 30) * ControlMetrics.textScale(dynamicType)))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("card.meaning")
                Text("“\(card.example)”")
                    .font(.custom("Andika-Bold", fixedSize: u(compact ? 28 : 32) * ControlMetrics.textScale(dynamicType)))
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Example: \(card.example)")
                    .accessibilityIdentifier("card.example")
                HStack(alignment: .center, spacing: u(16)) {
                    AudioButton(audioID: card.wordAudio, title: "Hear \(card.word)", height: compact ? ControlMetrics.row : ControlMetrics.large,
                                width: 250, highlightKey: wordKey)
                        .accessibilityIdentifier("card.hearWord")
                    if let sounds = card.soundsAudio {
                        AudioButton(audioID: sounds, title: "Hear the sounds", icon: "icon_speaker", fallback: "waveform",
                                    height: compact ? ControlMetrics.row : ControlMetrics.large, width: 370, style: .lavender)
                            .accessibilityIdentifier("card.hearSounds")
                    }
                }
                .alignedRow()
                if let line = card.soundsLine {
                    Text(line)
                        .font(.custom("Andika-Bold", fixedSize: u(compact ? 26 : 30) * ControlMetrics.textScale(dynamicType)))
                        .foregroundStyle(Palette.ink)
                        .accessibilityLabel("Sounds: \(card.sounds?.joined(separator: ", ") ?? ""), then \(card.word)")
                        .accessibilityIdentifier("card.soundsLine")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(u(compact ? 24 : 36))
        .frame(width: u(width), height: u(height))
        .creamPanel(radius: 40)
    }
}

// MARK: - Bonus sing-along (outside the numbered levels)

struct BonusSongView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.u) private var u
    let songID: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            KitRoundButton(icon: "icon_back", fallback: "chevron.left", label: "Back to books", size: ControlMetrics.row) {
                app.openShelf()
            }
            .position(x: u(70), y: u(CanvasSize.topBarY))
            .accessibilityIdentifier("bonus.back")
            Text("Bonus sing-along")
                .font(Typeface.child(u(30)))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, u(28))
                .frame(height: u(ControlMetrics.row))
                .background(Capsule().fill(Palette.cream))
                .position(x: u(597), y: u(CanvasSize.topBarY))
                .accessibilityAddTraits(.isHeader)
            if let song = app.songbook.song(id: songID) {
                SingAlongPanel(song: song, height: CanvasSize.pick(660, compact: 490))
                    .position(x: u(597), y: u(CanvasSize.pick(460, compact: 343)))
            }
        }
        .frame(width: u(CanvasSize.width), height: u(CanvasSize.height))
    }
}

// MARK: - Word-by-word lyrics

/// One sung word. Its padding never changes, only the background, so the highlight can't make the
/// line jump or reflow.
struct LyricWord: View {
    @Environment(\.u) private var u
    let text: String
    let size: CGFloat
    let active: Bool

    var body: some View {
        Text(text)
            .font(.custom("Andika-Bold", fixedSize: size))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, u(5))
            .padding(.vertical, u(2))
            .background(
                RoundedRectangle(cornerRadius: u(10), style: .continuous)
                    .fill(active ? Palette.butter : Color.clear)
                    .overlay(RoundedRectangle(cornerRadius: u(10), style: .continuous)
                        .strokeBorder(active ? Palette.butterDeep : Color.clear, lineWidth: u(2)))
            )
    }
}

/// Lays words out left to right and wraps like text. Sizes come from the words themselves, which
/// don't change when highlighted, so the layout is stable while the song plays.
struct WordFlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let width = proposal.width ?? rows.map(\.width).max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(width: bounds.width, subviews: subviews) {
            for (index, x) in row.items {
                subviews[index].place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + row.y),
                                      proposal: .unspecified)
            }
        }
    }

    private struct Row { var items: [(Int, CGFloat)] = []; var y: CGFloat = 0; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        var x: CGFloat = 0
        for (index, view) in subviews.enumerated() {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                let last = rows[rows.count - 1]
                rows.append(Row(y: last.y + last.height + lineSpacing))
                x = 0
            }
            rows[rows.count - 1].items.append((index, x))
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
            rows[rows.count - 1].width = x + size.width
            x += size.width + spacing
        }
        return rows
    }
}

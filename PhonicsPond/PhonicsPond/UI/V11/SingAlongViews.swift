import SwiftUI
import UIKit

// MARK: - Sing-along (first page of every book, and bonus songs)

/// The illustrated sing-along: picture and title on the left; Play/Pause and Restart right above the
/// exact sung lyrics on the right. It always appears stopped at 0:00. The lyrics scroll by hand; a
/// line is highlighted only when the song has checked line timings (`Song.hasLineTimings`).
struct SingAlongPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(\.u) private var u
    @Environment(\.dynamicTypeSize) private var dynamicType
    let song: Song
    var width: CGFloat = 1150
    var height: CGFloat = 600

    private var player: SongPlayer { app.song }
    private var playable: Bool { song.isReady && player.isAvailable(song.audio) }

    var body: some View {
        HStack(alignment: .top, spacing: u(26)) {
            VStack(spacing: u(14)) {
                SongPicture(name: song.picture, size: u(430))
                Text(song.title)
                    .font(Typeface.child(u(30)))
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("song.title")
            }
            .frame(width: u(440))

            VStack(alignment: .leading, spacing: u(14)) {
                if playable { controls } else { comingSoon }
                lyrics
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(u(26))
        .frame(width: u(width), height: u(height))
        .creamPanel(radius: 40)
        .onAppear { app.song.load(playable ? song.audio : nil) }   // always paused at 0:00
        .onDisappear { app.song.stop() }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: u(10)) {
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
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.lavender)
                    Capsule().fill(Palette.blue).frame(width: geo.size.width * player.progress)
                }
            }
            .frame(height: u(10))
            .accessibilityHidden(true)
        }
    }

    private var comingSoon: some View {
        PillLabel(title: "New song coming soon", symbol: "music.note", width: nil, style: .cream,
                  available: false, pending: true)
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("New song coming soon")
            .accessibilityIdentifier("song.comingSoon")
    }

    private var lyrics: some View {
        let current = song.lineIndex(at: player.currentTime)
        let firstLine = song.sections.indices.map { i in song.sections[..<i].reduce(0) { $0 + $1.lines.count } }
        return ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: u(18)) {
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
                            Text(line)
                                .font(.custom("Andika-Bold", fixedSize: u(34) * ControlMetrics.textScale(dynamicType)))
                                .foregroundStyle(Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, u(8))
                                .background(RoundedRectangle(cornerRadius: u(10))
                                    .fill(current == firstLine[sectionIndex] + lineIndex ? Palette.butter : Color.clear))
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, u(6))
        }
        .accessibilityIdentifier("song.lyrics")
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

    private var wordKey: String { "card.\(card.word)" }

    var body: some View {
        HStack(alignment: .center, spacing: u(40)) {
            SongPicture(name: card.picture, size: u(400))
            VStack(alignment: .leading, spacing: u(16)) {
                Text(card.word)
                    .font(.custom("Andika-Bold", fixedSize: u(104)))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, u(16))
                    .background(RoundedRectangle(cornerRadius: u(16))
                        .fill(app.audio.isHighlighted(wordKey) ? Palette.butter : Color.clear))
                    .accessibilityLabel("word \(card.word)")
                    .accessibilityIdentifier("card.word")
                Text(card.meaning)
                    .font(.custom("Andika-Regular", fixedSize: u(30) * ControlMetrics.textScale(dynamicType)))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("card.meaning")
                Text("“\(card.example)”")
                    .font(.custom("Andika-Bold", fixedSize: u(32) * ControlMetrics.textScale(dynamicType)))
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Example: \(card.example)")
                    .accessibilityIdentifier("card.example")
                HStack(alignment: .center, spacing: u(16)) {
                    AudioButton(audioID: card.wordAudio, title: "Hear \(card.word)", height: ControlMetrics.large,
                                width: 250, highlightKey: wordKey)
                        .accessibilityIdentifier("card.hearWord")
                    if let sounds = card.soundsAudio {
                        AudioButton(audioID: sounds, title: "Hear the sounds", icon: "icon_speaker", fallback: "waveform",
                                    height: ControlMetrics.large, width: 370, style: .lavender)
                            .accessibilityIdentifier("card.hearSounds")
                    }
                }
                .alignedRow()
                if let line = card.soundsLine {
                    Text(line)
                        .font(.custom("Andika-Bold", fixedSize: u(30) * ControlMetrics.textScale(dynamicType)))
                        .foregroundStyle(Palette.ink)
                        .accessibilityLabel("Sounds: \(card.sounds?.joined(separator: ", ") ?? ""), then \(card.word)")
                        .accessibilityIdentifier("card.soundsLine")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(u(36))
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
            .position(x: u(70), y: u(64))
            .accessibilityIdentifier("bonus.back")
            Text("Bonus sing-along")
                .font(Typeface.child(u(30)))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, u(28))
                .frame(height: u(ControlMetrics.row))
                .background(Capsule().fill(Palette.cream))
                .position(x: u(597), y: u(64))
                .accessibilityAddTraits(.isHeader)
            if let song = app.songbook.song(id: songID) {
                SingAlongPanel(song: song, height: 660)
                    .position(x: u(597), y: u(460))
            }
        }
        .frame(width: u(CanvasSize.width), height: u(CanvasSize.height))
    }
}

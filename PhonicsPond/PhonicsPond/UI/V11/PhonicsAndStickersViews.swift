import SwiftUI
import UIKit

// MARK: - Phonics: "Listen and repeat"

/// One screen per level: IPA sound tabs, "Listen and repeat" with one Hear sound control,
/// and "Try these words" (picture, word, speaker). No mouth pictures or mouth instructions
/// (pronunciation video is a later update; the mouth_* art stays in the asset catalog).
struct PhonicsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.u) private var u
    @Environment(\.dynamicTypeSize) private var dynamicType
    let level: Int
    let tileID: String?

    @State private var selectedID: String?
    /// iPhone: shorter tabs and panels; the sound and Pat sit side by side.
    private var compact: Bool { CanvasSize.isCompact }

    private var tiles: [SoundTile] { app.phonicsCatalog.tiles(level: level) }
    private var tile: SoundTile? {
        let id = selectedID ?? tileID
        return tiles.first { $0.id == id } ?? tiles.first
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            KitRoundButton(icon: "icon_home", fallback: "house.fill", label: "Home", size: ControlMetrics.row) { app.goHome() }
                .position(x: u(70), y: u(CanvasSize.topBarY))
            Text("Phonics")
                .font(Typeface.child(u(compact ? 50 : 60))).foregroundStyle(Palette.ink)
                .position(x: u(597), y: u(CanvasSize.topBarY))
                .accessibilityAddTraits(.isHeader)
            levelMenu
                .position(x: u(1060), y: u(CanvasSize.topBarY))

            tabs
                .frame(width: u(1060))
                .position(x: u(597), y: u(compact ? 142 : 178))

            if let tile {
                HStack(alignment: .top, spacing: u(28)) {
                    listenPanel(tile)
                    wordsPanel(tile)
                }
                .frame(height: u(panelHeight), alignment: .top)
                .position(x: u(597), y: u(compact ? 392 : 530))
            }
        }
        .frame(width: u(CanvasSize.width), height: u(CanvasSize.height))
        .onDisappear { app.audio.leaveScreen() }
    }

    private var panelHeight: CGFloat { compact ? 396 : 560 }

    // MARK: Header

    private var levelMenu: some View {
        Menu {
            ForEach(app.unlockedLevels, id: \.self) { l in
                Button("Level \(l)") { app.openPhonics(level: l) }
            }
        } label: {
            PillLabel(title: "Level \(level)", trailingSymbol: "chevron.down", height: compact ? ControlMetrics.row : 64, style: .cream)
                .fixedSize()
        }
        .accessibilityLabel("Level \(level). Choose a level")
        .accessibilityIdentifier("phonics.level")
    }

    // MARK: Sound tabs (IPA)

    /// "/æ/". Where two spellings share a sound at this level (c and k), or there is no single
    /// phoneme (blends), the spelling is shown too.
    private func ipa(_ t: SoundTile) -> String { t.phoneme.isEmpty ? t.grapheme : "/\(t.phoneme)/" }
    private func needsSpelling(_ t: SoundTile) -> Bool {
        t.phoneme.isEmpty || tiles.filter { $0.phoneme == t.phoneme }.count > 1
    }

    private var tabs: some View {
        let scrolls = tiles.count > 6
        let width = scrolls ? 160 : (1060 - CGFloat(max(tiles.count - 1, 0)) * 16) / CGFloat(max(tiles.count, 1))
        let row = HStack(spacing: u(16)) {
            ForEach(tiles) { t in tab(t, width: width) }
        }
        return Group {
            if scrolls {
                ScrollView(.horizontal, showsIndicators: false) { row.padding(.vertical, u(8)) }
            } else {
                row
            }
        }
    }

    private func tab(_ t: SoundTile, width: CGFloat) -> some View {
        let selected = t.id == tile?.id
        return Button {
            app.audio.stop()
            selectedID = t.id
        } label: {
            VStack(spacing: 0) {
                Text(ipa(t))
                    .font(.custom("Andika-Bold", fixedSize: u(compact ? 44 : 54)))
                    .lineLimit(1).minimumScaleFactor(0.5)
                if needsSpelling(t) {
                    Text(t.grapheme).font(Typeface.child(u(20))).opacity(0.8)
                }
            }
            .foregroundStyle(selected ? Color.white : Palette.ink)
            .frame(width: u(width), height: u(compact ? 80 : 92))
            .background(RoundedRectangle(cornerRadius: u(30), style: .continuous)
                .fill(selected ? Palette.blue : Palette.lavender)
                .shadow(color: selected ? Palette.blueDeep : Palette.lavenderDeep, radius: 0, y: u(5)))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("sound \(ipa(t))\(t.label.isEmpty ? "" : ", \(t.label)")")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("tile.\(t.grapheme)")
    }

    // MARK: Listen and repeat

    private func listenPanel(_ t: SoundTile) -> some View {
        VStack(spacing: u(compact ? 10 : 12)) {
            Text("Listen and repeat")
                .font(Typeface.child(u(compact ? 30 : 36))).foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            if compact {
                // iPhone: the sound beside Pat and its picture.
                HStack(alignment: .center, spacing: u(16)) {
                    soundBox(t, width: 250, height: 120, size: 92)
                    pictures(t, height: 100)
                }
            } else {
                soundBox(t, width: 360, height: 150, size: 120)
                pictures(t, height: 130)
            }

            AudioButton(audioID: t.audio, title: "Hear sound", height: compact ? ControlMetrics.row : ControlMetrics.large,
                        width: 440, highlightKey: "sound.\(t.id)")
            Text("Your turn!")
                .font(Typeface.control(u(26), dynamicType)).foregroundStyle(Palette.ink)
        }
        .padding(u(compact ? 18 : 24))
        .frame(width: u(520), height: u(panelHeight), alignment: .top)
        .creamPanel(radius: 40)
    }

    private func soundBox(_ t: SoundTile, width: CGFloat, height: CGFloat, size: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text(ipa(t))
                .font(.custom("Andika-Bold", fixedSize: u(size)))
                .lineLimit(1).minimumScaleFactor(0.4)
            if needsSpelling(t) {
                Text("spelled \(t.grapheme)").font(Typeface.child(u(24))).foregroundStyle(Palette.inkSoft)
            }
        }
        .foregroundStyle(Palette.ink)
        .frame(width: u(width), height: u(height))
        .background(RoundedRectangle(cornerRadius: u(34), style: .continuous).fill(Palette.lavender))
        .playingHighlight(app.audio.isHighlighted("sound.\(t.id)"), radius: u(34))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("sound \(ipa(t))")
        .accessibilityIdentifier("phonics.sound")
    }

    private func pictures(_ t: SoundTile, height: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: u(compact ? 8 : 24)) {
            KitIcon(name: ArtworkNames.patWavingCutout, fallback: "person.fill", size: u(height))
                .accessibilityHidden(true)
            if UIImage(named: t.actionAsset) != nil {
                Image(t.actionAsset).resizable().scaledToFit()
                    .frame(width: u(height * 1.23), height: u(height))
                    .accessibilityLabel("picture for \(t.grapheme)")
            }
        }
        .frame(height: u(height))
    }

    // MARK: Try these words

    private func wordsPanel(_ t: SoundTile) -> some View {
        VStack(spacing: u(compact ? 10 : 16)) {
            Text("Try these words")
                .font(Typeface.child(u(compact ? 30 : 36))).foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            // Three fixed columns: picture · word · speaker, the same in every row.
            VStack(spacing: u(compact ? 8 : 14)) {
                ForEach(t.examples, id: \.self) { word in
                    HStack(alignment: .center, spacing: u(20)) {
                        picture(word)
                        Text(word)
                            .font(.custom("Andika-Bold", fixedSize: u(compact ? 56 : 72) * min(ControlMetrics.textScale(dynamicType), 1.15)))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .frame(width: u(220), alignment: .leading)
                            .accessibilityLabel("word \(word)")
                        SpeakerButton(audioID: app.wordID(word), label: "Hear \(word)", highlightKey: "ex.\(word)")
                    }
                    .padding(.horizontal, u(16))
                    .frame(width: u(512), height: u(compact ? 94 : 140), alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: u(30), style: .continuous).fill(Palette.butter.opacity(0.25)))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("phonics.example.\(word)")
                }
            }
        }
        .padding(u(compact ? 18 : 24))
        .frame(width: u(560), height: u(panelHeight), alignment: .top)
        .creamPanel(radius: 40)
    }

    @ViewBuilder
    private func picture(_ word: String) -> some View {
        let name = app.curriculum.word(word, through: level)?.picture
        ZStack {
            Circle().fill(Palette.cream)
            if let name, UIImage(named: name) != nil {
                Image(name).resizable().scaledToFit().padding(u(8))
            }
        }
        .frame(width: u(compact ? 80 : 116), height: u(compact ? 80 : 116))
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

// MARK: - Stickers: random practice from completed levels

struct StickersView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.u) private var u
    @State private var filter: Int?
    @State private var card: StickerItem?
    @State private var lastKind: StickerItemKind = .word
    @State private var showPicture = false
    /// iPhone: the sticker sits beside its buttons instead of above them.
    private var compact: Bool { CanvasSize.isCompact }

    private var completed: Set<Int> { app.store.data.completedLevels }

    var body: some View {
        ZStack(alignment: .topLeading) {
            KitRoundButton(icon: "icon_home", fallback: "house.fill", label: "Home", size: ControlMetrics.row) { app.goHome() }
                .position(x: u(70), y: u(CanvasSize.topBarY))
            Text("Stickers")
                .font(Typeface.child(u(40))).foregroundStyle(Palette.ink)
                .padding(.horizontal, u(30))
                .frame(height: u(ControlMetrics.row))
                .background(Capsule().fill(Palette.cream))
                .position(x: u(597), y: u(CanvasSize.topBarY))
                .accessibilityAddTraits(.isHeader)
            PillButton(title: "My trophies", symbol: "trophy.fill", style: .cream) { app.openTrophies() }
                .fixedSize()
                .position(x: u(1030), y: u(CanvasSize.topBarY))
                .accessibilityIdentifier("stickers.trophies")

            if completed.isEmpty {
                VStack(spacing: u(compact ? 14 : 22)) {
                    KitIcon(name: "sticker_album", fallback: "book.closed", size: u(compact ? 140 : 220))
                    Text("Finish Level 1 to start sticker practice.")
                        .font(Typeface.child(u(38))).foregroundStyle(Palette.ink).multilineTextAlignment(.center)
                        .accessibilityIdentifier("stickers.empty")
                    PillButton(title: "Open Storybook", symbol: "book.fill", height: ControlMetrics.large) { app.openShelf() }
                        .fixedSize()
                }
                .padding(u(compact ? 26 : 40)).creamPanel(radius: 44)
                .position(x: u(597), y: u(compact ? 340 : 450))
            } else {
                controls.position(x: u(597), y: u(compact ? 146 : 170))
                cardArea.position(x: u(597), y: u(compact ? 384 : 520))
            }
        }
        .frame(width: u(CanvasSize.width), height: u(CanvasSize.height))
        .onDisappear { app.audio.leaveScreen() }
    }

    private var controls: some View {
        HStack(alignment: .center, spacing: u(22)) {
            PillButton(title: "Random word", symbol: "shuffle", width: 300) { draw(.word) }
                .accessibilityIdentifier("stickers.randomWord")
            PillButton(title: "Random sound", symbol: "shuffle", width: 300, style: .lavender) { draw(.sound) }
                .accessibilityIdentifier("stickers.randomSound")
            Menu {
                Button("All finished levels") { filter = nil; card = nil }
                ForEach(completed.sorted(), id: \.self) { l in
                    Button("Level \(l)") { filter = l; card = nil }
                }
            } label: {
                PillLabel(title: filter.map { "Level \($0)" } ?? "All levels", trailingSymbol: "chevron.down",
                          width: 230, style: .cream)
            }
            .accessibilityLabel("Practise from: \(filter.map { "Level \($0)" } ?? "all finished levels")")
            .accessibilityIdentifier("stickers.filter")
        }
        .alignedRow()
    }

    @ViewBuilder
    private var cardArea: some View {
        if let card {
            Group {
                if compact {
                    HStack(alignment: .center, spacing: u(30)) {
                        sticker(card, size: 210)
                        cardButtons(card)
                    }
                    .padding(u(24)).frame(width: u(940))
                } else {
                    VStack(spacing: u(20)) {
                        sticker(card, size: 300)
                        cardButtons(card)
                    }
                    .padding(u(36)).frame(width: u(700))
                }
            }
            .creamPanel(radius: 44)
        } else {
            VStack(spacing: u(16)) {
                KitIcon(name: "sticker_album", fallback: "book.closed", size: u(compact ? 150 : 200))
                Text("Pick Random word or Random sound.").font(Typeface.child(u(30))).foregroundStyle(Palette.inkSoft)
            }
        }
    }

    private func sticker(_ card: StickerItem, size: CGFloat) -> some View {
        ZStack {
            KitIcon(name: "sticker_blank_star", fallback: "star", size: u(size)).opacity(0.35)
            Text(card.value)
                .font(Typeface.letter(u((card.kind == .word ? 130 : 170) * size / 300)))
                .foregroundStyle(Palette.ink)
                .accessibilityIdentifier("stickers.card")
        }
    }

    private func cardButtons(_ card: StickerItem) -> some View {
        VStack(spacing: u(compact ? 14 : 20)) {
            if card.kind == .word {
                Text("Try it! Then check.").font(Typeface.child(u(26))).foregroundStyle(Palette.inkSoft)
                HStack(alignment: .center, spacing: u(20)) {
                    AudioButton(audioID: app.wordID(card.value), title: "Hear word", width: 280, highlightKey: "sticker.word")
                    if let picture = app.word(card.value)?.picture, UIImage(named: picture) != nil {
                        if showPicture {
                            Image(picture).resizable().scaledToFit().frame(width: u(150), height: u(120))
                                .accessibilityLabel("picture for \(card.value)")
                        } else {
                            PillButton(title: "Show picture", symbol: "photo", width: 280, style: .cream) { showPicture = true }
                        }
                    }
                }
                .alignedRow()
            } else {
                AudioButton(audioID: soundAudio(card), title: "Hear sound", width: 280, highlightKey: "sticker.sound")
                    .fixedSize()
            }
            PillButton(title: "Another", symbol: "arrow.clockwise", width: 280) { draw(card.kind, avoid: card) }
                .fixedSize()
                .accessibilityIdentifier("stickers.another")
        }
    }

    private func soundAudio(_ item: StickerItem) -> String {
        app.phonicsCatalog.tiles(level: item.level).first { $0.grapheme == item.value }?.audio ?? "phoneme_\(item.value)"
    }

    private func draw(_ kind: StickerItemKind, avoid: StickerItem? = nil) {
        app.audio.stop()
        let pool = StickerPool.eligible(kind: kind, completed: completed, filter: filter,
                                        library: app.library, phonics: app.phonicsCatalog)
        let key = StickerPool.poolKey(kind: kind, filter: filter)
        var drawn: StickerItem?
        app.store.update { drawn = $0.drawSticker(from: pool, key: key, avoid: avoid) }
        lastKind = kind
        showPicture = false
        card = drawn
    }
}

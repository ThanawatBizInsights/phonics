import SwiftUI

/// Scales the canvas (1194 × 834 on iPad, 1194 × 600 on iPhone) to the screen and routes between screens.
/// The retired Level 1 lesson screens (reachable only from Grown-ups) keep the iPad canvas and are
/// letterboxed on iPhone.
struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    /// System Reduce Motion, or `-reduceMotion` for UI tests.
    private var reduced: Bool {
        systemReduceMotion || ProcessInfo.processInfo.arguments.contains("-reduceMotion")
    }

    var body: some View {
        GeometryReader { geo in
            let canvasHeight = usesRegularCanvas ? CanvasSize.regularHeight : CanvasSize.height
            let k = min(geo.size.width / CanvasSize.width, geo.size.height / canvasHeight)
            ZStack {
                PondBackground()
                screen
                    .frame(width: CanvasSize.width * k, height: canvasHeight * k)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                VStack {
                    Spacer()
                    HStack {
                        PendingAudioBanner()
                        Spacer()
                    }
                }
                .padding(12)
            }
            .environment(\.u, Unit(k: k))
            .environment(\.reducedStoryMotion, reduced)
        }
        .fullScreenCover(isPresented: Binding(get: { app.showParentArea }, set: { app.showParentArea = $0 })) {
            ParentAreaView()
                .environment(app)
                .environment(\.reducedStoryMotion, reduced)
        }
        .onChange(of: scenePhase) { _, phase in
            // Leaving the foreground (or the app switcher) stops audio. Nothing auto-plays on return.
            if phase != .active {
                app.song.stop()          // the sing-along goes back to 0:00, paused
                app.audio.interrupt()
                app.music.pause()
            } else {
                // Background music resumes only if the saved setting is on.
                app.music.start()
            }
        }
        .onChange(of: app.route) { _, route in
            app.music.setLevel(app.musicLevel(for: route))
        }
        .onAppear {
            app.music.setLevel(app.musicLevel(for: app.route))
            app.music.start()
        }
    }

    private var usesRegularCanvas: Bool {
        switch app.route {
        case .lesson, .stickerBook: return true
        default: return false
        }
    }

    @ViewBuilder
    private var screen: some View {
        switch app.route {
        case .home:
            HomeView()
        case .shelf:
            StorybookShelfView()
        case .story(let bookID, let page):
            StoryPageView(bookID: bookID, startPage: page)
                .id("story-\(bookID)-\(page)")
        case .phonics(let level):
            PhonicsView(level: level, tileID: nil)
                .id("phonics-\(level)")
        case .sound(let level, let tileID):
            PhonicsView(level: level, tileID: tileID)
                .id("phonics-\(level)-\(tileID)")
        case .stickers:
            StickersView()
        case .trophies:
            TrophyShelfView()
        case .lesson(let page, let resume):
            LessonView(page: page, resume: resume)
                .id("lesson-\(app.lessonSession)")
        case .stickerBook:
            StickerBookView()
        case .bonusSong(let id):
            BonusSongView(songID: id)
                .id("bonus-\(id)")
        }
    }
}

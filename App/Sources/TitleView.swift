import MigrantCore
import SwiftUI

struct TitleView: View {
    let session: GameSession
    @State private var showSettings = false
    @State private var confirmNewGame = false

    var body: some View {
        VStack(spacing: 20) {
            TitlePanorama()
                .frame(maxHeight: 240)
                .padding(.top, 8)
            Text(L(.gameTitle))
                .font(Theme.title)
                .foregroundStyle(Theme.accent)
            Text(L(.tagline))
                .font(Theme.body)
                .foregroundStyle(Theme.dim)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
            Spacer()
            if let progress = session.galleryProgress {
                Text(L(.endingsOpened, progress.opened, progress.total))
                    .font(Theme.caption)
                    .foregroundStyle(Theme.dim)
            }
            if let error = session.loadError {
                Text("\(L(.scriptFailed))\n\(error)")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.bad)
            }
            VStack(spacing: 10) {
                if session.canContinue {
                    menuButton(L(.continueGame), id: "title.continue", filled: true) { session.continueGame() }
                }
                menuButton(L(.newGame), id: "title.newGame", filled: !session.canContinue, action: startNewGame)
                menuButton(L(.settings), id: "title.settings", filled: false) { showSettings = true }
            }
        }
        .padding(24)
        .sheet(isPresented: $showSettings) { SettingsView() }
        .confirmationDialog(L(.newGameConfirm), isPresented: $confirmNewGame, titleVisibility: .visible) {
            Button(L(.newGameConfirm), role: .destructive) { session.newGame() }
            Button(L(.cancel), role: .cancel) {}
        } message: {
            Text(L(.newGameWarning))
        }
    }

    /// Час игры одним нажатием не стираем: при начатой партии — сначала вопрос.
    private func startNewGame() {
        if session.canContinue {
            confirmNewGame = true
        } else {
            session.newGame()
        }
    }

    private func menuButton(_ title: String, id: String, filled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.button)
                .foregroundStyle(filled ? Theme.background : Theme.text)
                .frame(maxWidth: .infinity, minHeight: 48)
                .pixelFrame(color: Theme.accent, fill: filled ? Theme.accent : Theme.panel)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

struct EndingView: View {
    let session: GameSession
    let ending: Ending
    let isNew: Bool

    var body: some View {
        VStack(spacing: 16) {
            let place = EndingScene.of(ending)
            SceneImage(name: place.scene, act: place.act, art: "ending_\(ending.id)")
                .frame(maxHeight: 180)
            if isNew {
                Text(L(.newEnding))
                    .font(Theme.caption)
                    .foregroundStyle(Theme.background)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.accent)
            }
            Text(ending.title)
                .font(Theme.title)
                .foregroundStyle(ending.stat == nil ? Theme.accent : Theme.bad)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
            // Финальные тексты длинные: на маленьком айфоне без прокрутки не влезут.
            ScrollView {
                Text(ending.text)
                    .font(Theme.body)
                    .foregroundStyle(Theme.text)
            }
            .frame(maxHeight: 280)
            if let engine = session.engine {
                StatsBar(stats: engine.state.stats)
                Text(L(.daysAndChoices, engine.state.day, engine.state.turn))
                    .font(Theme.caption)
                    .foregroundStyle(Theme.dim)
            }
            if let progress = session.galleryProgress {
                Text(L(.endingsOpened, progress.opened, progress.total))
                    .font(Theme.caption)
                    .foregroundStyle(Theme.dim)
            }
            Spacer()
            Button {
                session.newGame()
            } label: {
                Text(L(.playAgain))
                    .font(Theme.button)
                    .foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .pixelFrame(color: Theme.accent, fill: Theme.accent)
            }
            .buttonStyle(.plain)
            Button(L(.toMenu)) { session.backToTitle() }
                .accessibilityIdentifier("ending.toMenu")
                .font(Theme.button)
                .foregroundStyle(Theme.dim)
        }
        .padding(24)
    }
}

#if DEBUG
private struct Previews: View {
    var showsEnding = false
    @State private var session = PreviewData.session()

    var body: some View {
        Group {
            if showsEnding {
                EndingView(session: session, ending: PreviewData.ending, isNew: true)
            } else {
                TitleView(session: session)
            }
        }
        .background(Theme.background)
    }
}

#Preview("Титул") { Previews() }
#Preview("Концовка") { Previews(showsEnding: true) }
#Preview("Концовка, крупный шрифт") { Previews(showsEnding: true).dynamicTypeSize(.accessibility3) }
#endif

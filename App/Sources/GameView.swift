import MigrantCore
import SwiftUI
import UIKit

struct GameView: View {
    let session: GameSession
    @State private var tapCount = 0
    @State private var showSettings = false

    var body: some View {
        if let engine = session.engine, let card = session.shownCard {
            VStack(spacing: 12) {
                StatsBar(stats: engine.state.stats)
                GameHeader(act: engine.currentAct?.title ?? "", day: engine.state.day,
                           openMenu: { session.menuOpen = true },
                           openSettings: { showSettings = true })
                SceneImage(name: card.scene, act: engine.state.act, art: session.artName(for: card))

                // Обычно текст сверху, кнопки прижаты к низу — под большой палец.
                // Не помещается (длинная карточка, крупный шрифт) — листается всё вместе,
                // иначе кнопки выдавили бы текст с экрана.
                ViewThatFits(in: .vertical) {
                    VStack(spacing: 12) {
                        CardText(card: card)
                        Spacer(minLength: 0)
                        actions(card: card, engine: engine)
                    }
                    ScrollView {
                        VStack(spacing: 12) {
                            CardText(card: card)
                            actions(card: card, engine: engine)
                        }
                    }
                }
            }
            .padding(16)
            .sheet(isPresented: $showSettings) { SettingsView() }
            // Море слышно на пляже, дождь — под дождём; в очереди AIMA тихо.
            .onChange(of: card.id, initial: true) { _, _ in SoundPlayer.shared.ambience(for: card.scene) }
            .onDisappear { SoundPlayer.shared.stopAmbience() }
            .sensoryFeedback(.selection, trigger: tapCount)
            .animation(.easeOut(duration: 0.2), value: session.phase)
        }
    }

    @ViewBuilder
    private func actions(card: Card, engine: GameEngine) -> some View {
        if case .outcome(_, let outcome, _) = session.phase {
            OutcomePanel(outcome: outcome, keepsakes: session.freshKeepsakes) {
                tapCount += 1
                session.dismissOutcome()
            }
        } else {
            ChoiceList(card: card, available: engine.availableChoices) { index in
                tapCount += 1
                session.tap(choice: index)
            }
        }
    }
}

/// Строка над сценой: меню, акт, день, настройки.
struct GameHeader: View {
    let act: String
    let day: Int
    let openMenu: () -> Void
    let openSettings: () -> Void

    var body: some View {
        HStack {
            Button(action: openMenu) {
                Image(systemName: "line.3.horizontal")
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(L(.menu))
            .accessibilityIdentifier("game.menu")
            Text(act)
            Spacer()
            Text(L(.day, day))
            // Настройки прямо из партии: музыку и тему меняют посреди игры, а не только в меню.
            Button(action: openSettings) {
                Image(systemName: "gearshape")
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(L(.settings))
            .accessibilityIdentifier("game.settings")
        }
        .font(Theme.caption)
        .foregroundStyle(Theme.dim)
    }
}

/// Кто говорит и что говорит.
struct CardText: View {
    let card: Card

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let speaker = card.speaker {
                Text(speaker)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.accent)
            }
            Text(card.text)
                .font(Theme.body)
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Иначе ViewThatFits счёл бы обрезанный текст «поместившимся».
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("game.cardText")
    }
}

struct StatsBar: View {
    let stats: Stats

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Stat.allCases, id: \.self) { stat in
                VStack(spacing: 4) {
                    Image(systemName: stat.symbol)
                        .foregroundStyle(color(for: stat))
                    if stat == .money {
                        Text("\(stats.money)€")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.numericText(value: Double(stats.money)))
                            .animation(.easeOut(duration: 0.3), value: stats.money)
                    } else {
                        PixelMeter(value: stats[stat], color: color(for: stat))
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(stat.title)
                .accessibilityValue(stat == .money ? L(.moneyValue, stats.money) : L(.meterValue, stats[stat]))
            }
        }
        .padding(10)
        .pixelFrame()
    }

    /// Шкала краснеет, когда до концовки остаётся немного.
    private func color(for stat: Stat) -> Color {
        let low = stat == .money ? stats.money < 800 : stats[stat] <= 20
        return low && stat != .belonging ? Theme.bad : Theme.accent
    }
}

/// Шкала из десяти «пикселей».
struct PixelMeter: View {
    let value: Int
    let color: Color

    var body: some View {
        HStack(spacing: 1) {
            ForEach(0..<10, id: \.self) { index in
                Rectangle()
                    .fill(index < filledCells ? color : Theme.dim.opacity(0.25))
                    .frame(height: 6)
            }
        }
    }

    private var filledCells: Int {
        // Хоть одна клетка, пока шкала не ноль: «почти пусто» и «пусто» — разное.
        value <= 0 ? 0 : max(1, min(10, (value + 5) / 10))
    }
}

struct SceneImage: View {
    let name: String?
    let act: String
    /// Картинка карточки или выбора из папки Art — главнее фона сцены.
    var art: String? = nil

    var body: some View {
        ZStack {
            if let art, let image = ArtLibrary.image(art) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFill()
                ArtOverlay(kind: ArtLibrary.animation(for: art))
            } else if let name, let image = ArtLibrary.image(name) ?? UIImage(named: name) {
                // Фон сцены: из папки Art или из каталога ассетов.
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFill()
            } else {
                // Картинки ещё нет — сцена рисуется кодом и живёт.
                LiveScene(scene: name, act: act)
            }
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .clipped()
        .pixelFrame()
        // Новая сцена проявляется, а не выскакивает.
        .id(ArtLibrary.has(art ?? "") ? art : name)
        .transition(.opacity)
    }
}

struct ChoiceList: View {
    let card: Card
    let available: [Int]
    let choose: (Int) -> Void

    var body: some View {
        VStack(spacing: 8) {
            ForEach(available, id: \.self) { index in
                Button {
                    choose(index)
                } label: {
                    Text(card.choices[index].label)
                        .font(Theme.button)
                        .foregroundStyle(Theme.text)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.horizontal, 8)
                        .pixelFrame(color: Theme.accent)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("game.choice.\(index)")
            }
        }
    }
}

struct OutcomePanel: View {
    let outcome: Outcome
    var keepsakes: [Keepsake] = []
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let result = outcome.result {
                Text(result)
                    .font(Theme.body)
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(keepsakes) { keepsake in
                // Нашлась памятная вещь — тихо отмечаем, она уже в альбоме.
                Label("\(L(.inAlbum)) \(keepsake.title(AppSettings.shared.value.language))", systemImage: "sparkles")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.accent)
            }
            if !outcome.applied.isEmpty {
                DeltaRow(applied: outcome.applied)
            }
            Button(action: dismiss) {
                Text(L(.next))
                    .font(Theme.button)
                    .foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .pixelFrame(color: Theme.accent, fill: Theme.accent)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("game.next")
        }
        .padding(12)
        .pixelFrame(color: Theme.azulejo)
    }
}

struct DeltaRow: View {
    let applied: StatNumbers

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Stat.allCases, id: \.self) { stat in
                if let change = applied[stat] {
                    Label {
                        Text(change > 0 ? "+\(change)" : "\(change)")
                    } icon: {
                        Image(systemName: stat.symbol)
                    }
                    .font(Theme.caption)
                    .foregroundStyle(change > 0 ? Theme.good : Theme.bad)
                    .accessibilityLabel("\(stat.title) \(change > 0 ? "+" : "")\(change)")
                }
            }
        }
    }
}

#if DEBUG
private struct Previews: View {
    @State private var session: GameSession

    init(_ stage: PreviewData.Stage) {
        _session = State(initialValue: PreviewData.session(stage))
    }

    var body: some View {
        GameView(session: session)
            .background(Theme.background)
    }
}

#Preview("Карточка") { Previews(.card) }
#Preview("Итог выбора") { Previews(.outcome) }
#Preview("Крупный шрифт") { Previews(.card).dynamicTypeSize(.accessibility3) }
#endif

import Foundation
import MigrantCore
import Observation

/// Партия на экране: движок, текущая фаза и сохранение на диск.
@Observable
@MainActor
final class GameSession {
    enum Phase: Equatable {
        case title
        /// Вступление перед новой партией.
        case intro
        case card
        /// Итог выбора показывается поверх карточки, на которой он сделан.
        /// `choice` — номер нажатой кнопки: у каждого выбора своя картинка.
        case outcome(Card, Outcome, choice: Int)
        /// `isNew` — концовка открыта впервые.
        case ending(Ending, isNew: Bool)
    }

    private(set) var engine: GameEngine?
    private(set) var phase: Phase = .title
    private(set) var loadError: String?
    private(set) var gallery = EndingGallery()
    /// Боковое меню открыто — свайпом от левого края или кнопкой ☰.
    var menuOpen = false
    /// Концовка, открытая этим выбором впервые, — до показа экрана концовки.
    private var freshEnding = false

    private var content: GameContent?
    private let store: SaveStore
    private enum File {
        static let save = "save.json"
        static let gallery = "endings.json"
        static let album = "album.json"
    }
    /// Вещи, воспоминания и самая дальняя точка пути — за все партии.
    private(set) var album = Album()
    /// Вещи, открытые последним выбором, — для строки «В альбом: …» под итогом.
    private(set) var freshKeepsakes: [Keepsake] = []

    /// `folder` — где лежат сохранения. Превью передают временную папку,
    /// чтобы не трогать настоящую партию.
    init(language: AppLanguage = .ru, folder: URL = .applicationSupportDirectory) {
        store = SaveStore(folder: folder)
        do {
            content = try ContentLoader.bundled(language: language)
        } catch {
            content = nil
            loadError = String(describing: error)
        }
        // Файлы с диска — чужой ввод: непонятное читается как «ничего нет».
        if let content, let state = store.load(GameState.self, from: File.save) {
            let restored = GameEngine(content: content, restoring: state)
            // Партию, которую нечем продолжить, не показываем пустым экраном.
            engine = restored.isStuck ? nil : restored
        }
        gallery = store.load(EndingGallery.self, from: File.gallery) ?? EndingGallery()
        album = store.load(Album.self, from: File.album) ?? Album()
    }

    var canContinue: Bool {
        guard let engine else { return false }
        return !engine.isFinished
    }

    var introStanzas: [[String]] {
        content?.introStanzas ?? []
    }

    /// «Открыто 3 из 9» — для титульного экрана и концовки.
    var galleryProgress: (opened: Int, total: Int)? {
        guard let content else { return nil }
        let opened = gallery.openedCount(in: content)
        return opened > 0 ? (opened, content.endings.count) : nil
    }

    func newGame() {
        guard let content else { return }
        engine = GameEngine(content: content, seed: UInt64.random(in: .min ... .max))
        phase = introStanzas.isEmpty ? .card : .intro
        save()
    }

    func finishIntro() {
        phase = .card
    }

    func continueGame() {
        guard canContinue else { return }
        phase = .card
    }

    func choose(_ index: Int) {
        guard var engine, let card = engine.currentCard else { return }
        // Недоступную кнопку экран не показывает, так что ошибка тут — баг
        // сценария, а не игрока. Партию из-за неё не роняем.
        guard let outcome = try? engine.choose(index) else { return }
        self.engine = engine
        save()
        freshKeepsakes = album.record(card: card.id, flags: engine.state.flags, act: engine.state.act)
        store.save(album, to: File.album)
        if let ending = outcome.ending {
            freshEnding = gallery.record(ending.id)
            store.save(gallery, to: File.gallery)
        }
        if outcome.result == nil, outcome.applied.isEmpty, outcome.ending == nil, freshKeepsakes.isEmpty {
            advance()
        } else {
            phase = .outcome(card, outcome, choice: index)
        }
    }

    /// К следующей карточке — или в меню, если сценарий зашёл в тупик:
    /// пустой экран без кнопок хуже, чем честное «начни заново».
    private func advance() {
        if engine?.isStuck == true {
            engine = nil
            store.remove(File.save)
            phase = .title
        } else {
            phase = .card
        }
    }

    /// Карточка на экране: пока показан итог — та, на которой сделан выбор.
    var shownCard: Card? {
        if case .outcome(let card, _, _) = phase { return card }
        return engine?.currentCard
    }

    /// Имя картинки: у выбора своя, пока виден его итог; иначе — картинка карточки.
    func artName(for card: Card) -> String {
        if case .outcome(_, _, let choice) = phase {
            let name = ArtLibrary.choiceName(card: card.id, choice: choice)
            if ArtLibrary.has(name) { return name }
        }
        return card.id
    }

    /// Нажатие на вариант: щелчок и сам выбор.
    func tap(choice index: Int) {
        SoundPlayer.shared.click()
        choose(index)
    }

    func dismissOutcome() {
        if let ending = engine?.ending {
            phase = .ending(ending, isNew: freshEnding)
            freshEnding = false
        } else {
            advance()
        }
    }

    func backToTitle() {
        phase = .title
    }

    /// Карточки воспоминаний сценария — для списка в меню.
    var memoryCards: [Card] {
        content?.cards.filter { Album.isMemory($0.id) } ?? []
    }

    /// Самый дальний акт: текущей партии или любой из прошлых.
    var furthestAct: String? {
        Journey.further(album.furthestAct, engine?.state.act)
    }

    /// Все концовки сценария — для галереи в меню.
    var endings: [Ending] {
        content?.endings ?? []
    }

    var isPlaying: Bool {
        switch phase {
        case .card, .outcome: return true
        default: return false
        }
    }

    /// Стирает партию и открытые концовки. Настройки не трогает — это не прогресс.
    func resetProgress() {
        engine = nil
        gallery = EndingGallery()
        album = Album()
        store.remove(File.save)
        store.remove(File.gallery)
        store.remove(File.album)
        phase = .title
    }

    /// Язык сменился: те же карточки с другими текстами. Партия продолжается —
    /// состояние ссылается на карточки по id, а id у переводов те же.
    func reload(language: AppLanguage) {
        guard let fresh = try? ContentLoader.bundled(language: language) else { return }
        content = fresh
        if let state = engine?.state {
            engine = GameEngine(content: fresh, restoring: state)
        }
    }

    private func save() {
        guard let engine else { return }
        // Не сохранилось — игра продолжается, потеряется только прогресс
        // при закрытии. Показывать ошибку посреди сцены хуже.
        store.save(engine.state, to: File.save)
    }
}

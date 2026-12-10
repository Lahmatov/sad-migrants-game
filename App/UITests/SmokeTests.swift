import XCTest

/// Настоящий запуск в симуляторе: игра открывается, партия начинается и идёт.
///
/// Сборка без ошибок ещё не значит, что экран не пустой. Здесь проверяется
/// путь игрока целиком: титул → вступление → карточки → меню.
/// Партия идёт во временной папке (`-uiTesting`), так что прогоны не мешают друг другу.
final class SmokeTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    override func tearDown() {
        // Упало — в журнал идёт то, что было на экране: без Mac иначе не узнать, что именно.
        if (testRun?.failureCount ?? 0) > 0 {
            print("SCREEN-DUMP-BEGIN\n\(app.debugDescription)\nSCREEN-DUMP-END")
        }
    }

    private func startGame() {
        let newGame = app.buttons["title.newGame"]
        XCTAssertTrue(newGame.waitForExistence(timeout: 20), "Титульный экран не появился")
        newGame.tap()
        let skip = app.buttons["intro.skip"]
        if skip.waitForExistence(timeout: 5) {
            print("SKIP-BUTTON hittable=\(skip.isHittable) frame=\(skip.frame)")
            skip.tap()
        }
    }

    /// Первая доступная кнопка выбора на карточке.
    private var firstChoice: XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'game.choice.'")).firstMatch
    }

    func testNewGameShowsFirstCardWithChoices() {
        startGame()
        XCTAssertTrue(firstChoice.waitForExistence(timeout: 10), "На первой карточке нет кнопок")
        XCTAssertTrue(app.descendants(matching: .any)["game.cardText"].exists, "Нет текста карточки")
    }

    func testTwentyTurnsNeverLeaveEmptyScreen() {
        startGame()
        let next = app.buttons["game.next"]
        for turn in 1...20 {
            if next.waitForExistence(timeout: 1) {
                next.tap()
                continue
            }
            // Концовка раньше двадцатого хода — тоже законный исход.
            if app.buttons["ending.toMenu"].exists { return }
            XCTAssertTrue(firstChoice.waitForExistence(timeout: 10), "Ход \(turn): ни кнопок, ни итога")
            firstChoice.tap()
        }
    }

    func testMenuOpensFromGame() {
        startGame()
        let menu = app.buttons["game.menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        XCTAssertTrue(app.buttons["drawer.settings"].waitForExistence(timeout: 5), "Меню не открылось")
    }

    func testSettingsOpenFromTitle() {
        let settings = app.buttons["title.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 20))
        settings.tap()
        XCTAssertTrue(app.buttons["settings.done"].waitForExistence(timeout: 5), "Настройки не открылись")
    }
}

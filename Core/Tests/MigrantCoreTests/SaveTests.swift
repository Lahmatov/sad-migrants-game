import XCTest
@testable import MigrantCore

private typealias T = TestContent

/// Сохранение — чужой ввод: старое, оборванное, подменённое. Игра не падает ни на каком.
final class SaveTests: XCTestCase {
    private var folder: URL!

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("save-tests-\(UUID().uuidString)")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func content() throws -> GameContent {
        try T.make(cards: [T.event("start"), T.pool("a"), T.pool("b")])
    }

    private func write(_ text: String, to name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: folder.appendingPathComponent(name))
    }

    // MARK: Файлы

    func testSavedValueLoadsBack() throws {
        let store = SaveStore(folder: folder)
        let state = GameEngine(content: try content(), seed: 3).state
        XCTAssertTrue(store.save(state, to: "save.json"))
        XCTAssertEqual(store.load(GameState.self, from: "save.json"), state)
    }

    func testMissingFileLoadsAsNothing() {
        XCTAssertNil(SaveStore(folder: folder).load(GameState.self, from: "save.json"))
    }

    func testBrokenJSONLoadsAsNothing() throws {
        try write("{\"stats\": {\"money\": 1", to: "save.json")
        XCTAssertNil(SaveStore(folder: folder).load(GameState.self, from: "save.json"))
    }

    func testEmptyFileLoadsAsNothing() throws {
        try write("", to: "save.json")
        XCTAssertNil(SaveStore(folder: folder).load(GameState.self, from: "save.json"))
    }

    func testWrongShapeLoadsAsNothing() throws {
        try write("[1, 2, 3]", to: "save.json")
        XCTAssertNil(SaveStore(folder: folder).load(GameState.self, from: "save.json"))
    }

    func testOversizedFileIsNotRead() throws {
        // Корректный JSON, но больше предела: даже разбирать не начинаем.
        let padding = String(repeating: "x", count: SaveStore.maxBytes)
        try write("{\"seen\": [\"\(padding)\"]}", to: "endings.json")
        XCTAssertNil(SaveStore(folder: folder).load(EndingGallery.self, from: "endings.json"))
    }

    func testNamesWithPathsAreRefused() throws {
        let store = SaveStore(folder: folder)
        for name in ["../escape.json", "a/b.json", "/etc/passwd", "..", ".", ""] {
            XCTAssertFalse(store.save(EndingGallery(), to: name), name)
            XCTAssertNil(store.load(EndingGallery.self, from: name), name)
        }
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: folder.deletingLastPathComponent().appendingPathComponent("escape.json").path))
    }

    func testRemoveDeletesFile() {
        let store = SaveStore(folder: folder)
        store.save(EndingGallery(seen: ["x"]), to: "endings.json")
        store.remove("endings.json")
        XCTAssertNil(store.load(EndingGallery.self, from: "endings.json"))
    }

    func testRemovingMissingFileDoesNothing() {
        SaveStore(folder: folder).remove("save.json")
    }

    // MARK: Старые и испорченные партии

    func testSaveWithoutNewFieldsStillLoads() throws {
        let json = "{\"stats\": {\"money\": 5, \"nerves\": 50, \"documents\": 50, \"home\": 50, \"belonging\": 50},"
            + " \"act\": \"act\", \"rng\": {\"state\": 1}}"
        let state = try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
        XCTAssertEqual(state.stats.money, 5)
        XCTAssertEqual(state.day, 0)
        XCTAssertTrue(state.flags.isEmpty)
        XCTAssertTrue(state.scheduled.isEmpty)
    }

    func testSaveWithoutStatsIsRejected() {
        let json = "{\"act\": \"act\", \"rng\": {\"state\": 1}}"
        XCTAssertThrowsError(try JSONDecoder().decode(GameState.self, from: Data(json.utf8)))
    }

    func testUnknownFieldsAreIgnored() throws {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(
            with: JSONEncoder().encode(GameEngine(content: try content(), seed: 1).state)) as? [String: Any])
        object["fromTheFuture"] = ["x": 1]
        let data = try JSONSerialization.data(withJSONObject: object)
        XCTAssertNoThrow(try JSONDecoder().decode(GameState.self, from: data))
    }

    func testSanitizingClampsNumbers() throws {
        let content = try content()
        var state = GameEngine(content: content, seed: 1).state
        state.stats = Stats(money: .max, nerves: 900, documents: -5, home: .min, belonging: 100)
        state.day = .max
        state.actStartDay = .max
        state.turn = -3
        state.counters = ["a": .max, "b": .min]
        let clean = state.sanitized(for: content)
        XCTAssertEqual(clean.stats, Stats(money: GameState.Limits.money, nerves: 100, documents: 0,
                                          home: 0, belonging: 100))
        XCTAssertEqual(clean.day, GameState.Limits.days)
        XCTAssertLessThanOrEqual(clean.actStartDay, clean.day)
        XCTAssertEqual(clean.turn, 0)
        XCTAssertEqual(clean.counters, ["a": GameState.Limits.counter, "b": -GameState.Limits.counter])
    }

    func testSanitizingDropsUnknownAndExcessScheduledCards() throws {
        let content = try content()
        var state = GameEngine(content: content, seed: 1).state
        state.scheduled = [ScheduledCard(cardId: "gone", dueDay: 1), ScheduledCard(cardId: "a", dueDay: .max)]
            + Array(repeating: ScheduledCard(cardId: "b", dueDay: 2), count: 1000)
        let clean = state.sanitized(for: content)
        XCTAssertEqual(clean.scheduled.count, GameState.Limits.scheduled)
        XCTAssertFalse(clean.scheduled.contains { $0.cardId == "gone" })
        XCTAssertEqual(clean.scheduled.first, ScheduledCard(cardId: "a", dueDay: GameState.Limits.days))
    }

    func testSanitizingLeavesHealthyStateUntouched() throws {
        let content = try content()
        var engine = GameEngine(content: content, seed: 9)
        try engine.choose(0)
        XCTAssertEqual(engine.state.sanitized(for: content), engine.state)
    }

    func testExtremeSaveDoesNotCrashOnNextChoice() throws {
        let content = try content()
        var state = GameEngine(content: content, seed: 1).state
        state.day = .max
        state.turn = .max
        state.stats.money = .max
        state.counters = ["x": .max]
        var engine = GameEngine(content: content, restoring: state)
        XCTAssertNoThrow(try engine.choose(0))
        XCTAssertEqual(engine.state.day, GameState.Limits.days)
    }

    func testCappedAdditionNeverOverflows() {
        XCTAssertEqual(GameEngine.capped(.max, plus: 1, limit: 10), 10)
        XCTAssertEqual(GameEngine.capped(.min, plus: -1, limit: 10), -10)
        XCTAssertEqual(GameEngine.capped(3, plus: 4, limit: 10), 7)
        XCTAssertEqual(GameEngine.capped(8, plus: 4, limit: 10), 10)
    }

    func testSaveFromRemovedActIsStuckNotBlank() throws {
        let content = try content()
        var state = GameEngine(content: content, seed: 1).state
        state.act = "act_removed_in_update"
        state.currentCardId = nil
        let engine = GameEngine(content: content, restoring: state)
        XCTAssertTrue(engine.isStuck)
        XCTAssertFalse(engine.isFinished)
    }

    func testFreshAndFinishedGamesAreNotStuck() throws {
        XCTAssertFalse(GameEngine(content: try content(), seed: 1).isStuck)
    }
}

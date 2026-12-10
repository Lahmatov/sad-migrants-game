public struct ScheduledCard: Codable, Equatable, Sendable {
    public var cardId: String
    public var dueDay: Int

    public init(cardId: String, dueDay: Int) {
        self.cardId = cardId
        self.dueDay = dueDay
    }
}

/// Всё, что меняется за партию. Целиком сохраняется на диск.
public struct GameState: Codable, Equatable, Sendable {
    public var stats: Stats
    public var flags: Set<String>
    public var counters: [String: Int]
    public var day: Int
    public var act: String
    /// День, когда начался текущий акт.
    public var actStartDay: Int
    public var seen: Set<String>
    public var scheduled: [ScheduledCard]
    public var currentCardId: String?
    public var endingId: String?
    /// Сколько выборов сделано. Для статистики и «часа игры».
    public var turn: Int
    public var rng: SeededRandom

    public init(stats: Stats, act: String, rng: SeededRandom,
                flags: Set<String> = [], counters: [String: Int] = [:], day: Int = 0,
                actStartDay: Int = 0,
                seen: Set<String> = [], scheduled: [ScheduledCard] = [],
                currentCardId: String? = nil, endingId: String? = nil, turn: Int = 0) {
        self.stats = stats
        self.flags = flags
        self.counters = counters
        self.day = day
        self.act = act
        self.actStartDay = actStartDay
        self.seen = seen
        self.scheduled = scheduled
        self.currentCardId = currentCardId
        self.endingId = endingId
        self.turn = turn
        self.rng = rng
    }

    /// Сохранение старой версии игры читается и после обновления: поля,
    /// которых в нём нет, получают значения новой партии. Без шкал, акта
    /// и случайности партию не восстановить — такое сохранение отвергается.
    public init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        stats = try box.decode(Stats.self, forKey: .stats)
        act = try box.decode(String.self, forKey: .act)
        rng = try box.decode(SeededRandom.self, forKey: .rng)
        flags = try box.decodeIfPresent(Set<String>.self, forKey: .flags) ?? []
        counters = try box.decodeIfPresent([String: Int].self, forKey: .counters) ?? [:]
        day = try box.decodeIfPresent(Int.self, forKey: .day) ?? 0
        actStartDay = try box.decodeIfPresent(Int.self, forKey: .actStartDay) ?? 0
        seen = try box.decodeIfPresent(Set<String>.self, forKey: .seen) ?? []
        scheduled = try box.decodeIfPresent([ScheduledCard].self, forKey: .scheduled) ?? []
        currentCardId = try box.decodeIfPresent(String.self, forKey: .currentCardId)
        endingId = try box.decodeIfPresent(String.self, forKey: .endingId)
        turn = try box.decodeIfPresent(Int.self, forKey: .turn) ?? 0
    }

    /// Границы, в которые загоняются числа из сохранения. Настоящая партия
    /// до них не доходит (час игры — около 1500 дней), а испорченный файл
    /// с `Int.max` иначе уронил бы игру на первом же сложении.
    public enum Limits {
        public static let days = 1_000_000
        public static let counter = 1_000_000
        public static let money = 1_000_000_000
        public static let scheduled = 256
    }

    /// То же состояние, но безопасное для движка: числа в границах,
    /// отложенные карточки — только существующие в сценарии.
    public func sanitized(for content: GameContent) -> GameState {
        var clean = self
        for stat in Stat.allCases {
            let top = stat == .money ? Limits.money : stat.upperBound
            clean.stats[stat] = Swift.min(Swift.max(stats[stat], 0), top)
        }
        clean.day = Swift.min(Swift.max(day, 0), Limits.days)
        clean.actStartDay = Swift.min(Swift.max(actStartDay, 0), clean.day)
        clean.turn = Swift.min(Swift.max(turn, 0), Limits.days)
        clean.counters = counters.mapValues { Swift.min(Swift.max($0, -Limits.counter), Limits.counter) }
        clean.scheduled = scheduled
            .filter { content.card($0.cardId) != nil }
            .prefix(Limits.scheduled)
            .map { ScheduledCard(cardId: $0.cardId, dueDay: Swift.min(Swift.max($0.dueDay, 0), Limits.days)) }
        return clean
    }

    /// Сколько дней прошло с начала текущего акта.
    public var actDay: Int { day - actStartDay }

    public func counter(_ name: String) -> Int {
        counters[name] ?? 0
    }

    /// Выполнено ли условие. Отсутствующее условие выполняется всегда.
    public func meets(_ requirement: Requirement?) -> Bool {
        guard let requirement else { return true }
        if let flags = requirement.flags, !flags.allSatisfy(self.flags.contains) {
            return false
        }
        if let notFlags = requirement.notFlags, notFlags.contains(where: self.flags.contains) {
            return false
        }
        if let anyFlags = requirement.anyFlags, !anyFlags.contains(where: self.flags.contains) {
            return false
        }
        for stat in Stat.allCases {
            if let bound = requirement.minStats?[stat], stats[stat] < bound { return false }
            if let bound = requirement.maxStats?[stat], stats[stat] > bound { return false }
        }
        for (name, bound) in requirement.minCounters ?? [:] where counter(name) < bound {
            return false
        }
        for (name, bound) in requirement.maxCounters ?? [:] where counter(name) > bound {
            return false
        }
        if let fromDay = requirement.fromDay, day < fromDay {
            return false
        }
        if let fromActDay = requirement.fromActDay, actDay < fromActDay {
            return false
        }
        return true
    }
}

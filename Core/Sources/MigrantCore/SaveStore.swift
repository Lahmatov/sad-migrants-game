import Foundation

/// Файлы игрока на диске: партия, открытые концовки, альбом.
///
/// Файл с диска — чужой ввод: его могли оборвать на полуслове, подменить
/// или оставить от старой версии. Поэтому чтение ничего не бросает —
/// непонятный файл равен отсутствующему, а слишком большой даже не читается.
public struct SaveStore: Sendable {
    /// Партия занимает несколько килобайт; мегабайт — заведомо не наш файл.
    public static let maxBytes = 1_000_000

    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// Имя — только простое, без путей: `save.json`, а не `../чужой.json`.
    static func isSafe(_ name: String) -> Bool {
        !name.isEmpty && name != "." && name != ".."
            && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "_" || $0 == "-") }
    }

    func url(_ name: String) -> URL? {
        Self.isSafe(name) ? folder.appendingPathComponent(name, isDirectory: false) : nil
    }

    public func load<T: Decodable>(_ type: T.Type, from name: String) -> T? {
        guard let url = url(name), let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        // Читаем не больше предела плюс байт: по лишнему байту видно, что файл слишком велик,
        // а в память он целиком так и не попадает.
        guard let data = try? handle.read(upToCount: Self.maxBytes + 1),
              data.count <= Self.maxBytes else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    /// Пишет целиком или никак: оборванная запись не оставляет полфайла.
    /// Возвращает, удалось ли, — решать, говорить ли игроку, будет экран.
    @discardableResult
    public func save<T: Encodable>(_ value: T, to name: String) -> Bool {
        guard let url = url(name) else { return false }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    public func remove(_ name: String) {
        guard let url = url(name) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

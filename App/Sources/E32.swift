import SwiftUI

/// Палитра Endesga 32 — та же, в которой рисуются картинки по брифу.
/// Сцены и интерфейс из одной палитры не спорят друг с другом.
enum E32 {
    static func hex(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255,
              green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }

    static let night = hex(0x181425)
    static let navy = hex(0x262b44)
    static let slate = hex(0x3a4466)
    static let steel = hex(0x5a6988)
    static let mist = hex(0x8b9bb4)
    static let cloud = hex(0xc0cbdc)
    static let white = hex(0xffffff)
    static let deepSea = hex(0x193c3e)
    static let pine = hex(0x265c42)
    static let green = hex(0x3e8948)
    static let lime = hex(0x63c74d)
    static let ocean = hex(0x124e89)
    static let sky = hex(0x0099db)
    static let cyan = hex(0x2ce8f5)
    static let plum = hex(0x3e2731)
    static let brown = hex(0x733e39)
    static let clay = hex(0xb86f50)
    static let tan = hex(0xe4a672)
    static let sand = hex(0xead4aa)
    static let rust = hex(0xbe4a2f)
    static let orange = hex(0xd77643)
    static let tangerine = hex(0xf77622)
    static let gold = hex(0xfeae34)
    static let lemon = hex(0xfee761)
    static let red = hex(0xe43b44)
    static let purple = hex(0x68386c)
    static let magenta = hex(0xb55088)
    static let pink = hex(0xf6757a)
    static let peach = hex(0xe8b796)
    static let skin = hex(0xc28569)
}

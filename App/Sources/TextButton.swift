import SwiftUI

/// Кнопка-надпись («Готово», «Пропустить»). Область нажатия — не меньше 44×44:
/// рамка вокруг обычной `Button` раскладку увеличивает, а попасть пальцем
/// всё равно можно только в буквы — у подписи в 9 пунктов это почти невозможно.
struct TextButton: View {
    let title: String
    var font: Font = Theme.button
    var color: Color = Theme.accent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(font)
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#if DEBUG
private struct Previews: View {
    var title = "Готово"

    var body: some View {
        TextButton(title: title) {}
            .padding()
            .background(Theme.background)
    }
}

#Preview("Обычная") { Previews() }
#Preview("Одна буква, крупный шрифт") { Previews(title: "×").dynamicTypeSize(.accessibility3) }
#endif

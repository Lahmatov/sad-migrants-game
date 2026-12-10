import SwiftUI

/// Сцена, нарисованная кодом: 180×135 «пикселей», 8 кадров в секунду.
struct LiveScene: View {
    let scene: String?
    let act: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let recipe = SceneRecipe.make(scene: scene, act: act)
        TimelineView(.animation(minimumInterval: 1.0 / 8, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let frame = Int(timeline.date.timeIntervalSinceReferenceDate * 8)
                SceneRenderer(canvas: PixelCanvas(context: context, size: size),
                              recipe: recipe, frame: frame).draw()
            }
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG
private struct Previews: View {
    var scene: String? = "batumi_beach"
    var act = "batumi"

    var body: some View {
        LiveScene(scene: scene, act: act)
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .padding()
    }
}

#Preview("Батуми") { Previews() }
#Preview("Неизвестная сцена") { Previews(scene: nil, act: "нет такого акта") }
#endif

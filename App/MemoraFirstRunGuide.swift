import SwiftUI

/// Home before the first record: what Memora does, in one line of the pen.
/// Say it, it becomes a page, ask about it.
struct MemoraFirstRunGuide: View {
  var onRecord: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var progress: Double = 0

  private struct Step: Identifiable {
    var id: Int
    var title: LocalizedStringKey
    var detail: LocalizedStringKey
  }

  private let steps = [
    Step(id: 0, title: "録る", detail: "話すだけ"),
    Step(id: 1, title: "まとまる", detail: "文字と要約に"),
    Step(id: 2, title: "聞ける", detail: "あとで質問"),
  ]

  var body: some View {
    let shown = reduceMotion ? 1 : progress
    VStack(spacing: MemoraSpacing.xl) {
      VStack(spacing: MemoraSpacing.md) {
        if !typeSize.isAccessibilitySize {
          MemoraLoopingDrawing(name: "first-run")
        }
        stepLabels(shown: shown)
      }
      .frame(maxWidth: 350)

      Text("最初の会議を録ってみましょう")
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.center)
        .accessibilityAddTraits(.isHeader)

      Button(action: onRecord) {
        Label { Text("録音する") } icon: { Image(icon: .mic) }
      }
      .buttonStyle(MemoraButtonStyle())
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .frame(maxWidth: .infinity)
    .onAppear {
      guard !reduceMotion, progress == 0 else { return }
      withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.5)) { progress = 1 }
    }
  }

  private func stepLabels(shown: Double) -> some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: MemoraSpacing.md))
      : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
    return layout {
      ForEach(steps) { step in
        VStack(spacing: MemoraSpacing.xxs) {
          Text(step.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(step.detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .opacity(reduceMotion || shown > 0 ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2).delay(0.35 + Double(step.id) * 0.45), value: shown > 0)
        .accessibilityElement(children: .combine)
      }
    }
  }
}

import SwiftUI

/// Home before the first record: what Memora does, in one line of the pen.
/// Say it, it becomes a page, ask about it. One drawing, then its three steps.
struct MemoraFirstRunGuide: View {
  var onRecord: () -> Void

  @Environment(\.dynamicTypeSize) private var typeSize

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
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      Text("最初の会議を\n録ってみましょう")
        .memoraCalmTitle(32)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityLabel("最初の会議を録ってみましょう")
        .accessibilityAddTraits(.isHeader)

      if !typeSize.isAccessibilitySize {
        MemoraLoopingDrawing(name: "first-run")
          .frame(maxWidth: 350)
          .frame(maxWidth: .infinity)
          .memoraDrawIn()
          .accessibilityHidden(true)
        stepLabels
      }

      Button(action: onRecord) {
        Text("録音する")
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle(height: 52))
      .padding(.top, MemoraSpacing.sm)
      .accessibilityHint("録った内容は文字と要約にまとまり、あとで質問できます。")
    }
    .padding(MemoraSpacing.xl)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraTone(.suna)
    .padding(.horizontal, MemoraSpacing.screen)
  }

  private var stepLabels: some View {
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
            .foregroundStyle(.memoraQuiet)
        }
        .frame(maxWidth: .infinity)
        .memoraDrawIn(delay: Double(step.id) * 0.25)
        .accessibilityElement(children: .combine)
      }
    }
  }
}

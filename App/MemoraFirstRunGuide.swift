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
    VStack(spacing: typeSize.isAccessibilitySize ? MemoraSpacing.md : MemoraSpacing.xl) {
      if !typeSize.isAccessibilitySize {
        MemoraLoopingDrawing(name: "first-run")
          .frame(maxWidth: 350)
          .memoraDrawIn()
          .accessibilityHidden(true)
        stepLabels
      }

      Text("最初の会議を録ってみましょう")
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.center)
        .accessibilityAddTraits(.isHeader)

      Button(action: onRecord) {
        Text("録音する")
          .frame(minWidth: MemoraSpacing.page * 2 + MemoraSpacing.xxl)
      }
      .buttonStyle(MemoraButtonStyle(height: MemoraSpacing.page))
      .accessibilityHint("録った内容は文字と要約にまとまり、あとで質問できます。")
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .frame(maxWidth: .infinity)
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
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .memoraDrawIn(delay: Double(step.id) * 0.25)
        .accessibilityElement(children: .combine)
      }
    }
  }
}

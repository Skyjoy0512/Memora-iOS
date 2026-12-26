import SwiftUI

/// Home before the first record: what Memora does, in one line of the pen.
/// Say it, it becomes a page, ask about it.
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

  private let stripWidth: CGFloat = 350
  private let stripHeight: CGFloat = 131

  var body: some View {
    VStack(spacing: MemoraSpacing.xl) {
      if typeSize.isAccessibilitySize {
        VStack(spacing: MemoraSpacing.lg) {
          ForEach(steps) { step in
            VStack(spacing: MemoraSpacing.xxs) {
              Text(step.title)
                .font(MemoraTypography.rowTitle)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text(step.detail)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            .accessibilityElement(children: .combine)
          }
        }
      } else {
        HStack(alignment: .top, spacing: 0) {
          ForEach(steps) { step in
            VStack(spacing: MemoraSpacing.md) {
              MemoraLoopingDrawing(name: "first-run")
                .frame(width: stripWidth, height: stripHeight)
                .offset(x: -CGFloat(step.id) * stripWidth / 3)
                .frame(width: stripWidth / 3, height: stripHeight, alignment: .leading)
                .clipped()
                .accessibilityHidden(true)
              VStack(spacing: MemoraSpacing.xxs) {
                Text(step.title)
                  .font(MemoraTypography.rowTitle)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text(step.detail)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
              }
              .multilineTextAlignment(.center)
              .frame(maxWidth: .infinity)
            }
            .memoraDrawIn(delay: Double(step.id) * 0.25)
            .accessibilityElement(children: .combine)
          }
        }
        .frame(width: stripWidth)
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
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .frame(maxWidth: .infinity)
  }
}

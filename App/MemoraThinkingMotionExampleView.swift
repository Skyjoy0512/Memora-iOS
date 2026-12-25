#if DEBUG
import SwiftUI

/// Compares the motion identities without touching the real conversation.
/// A–C render the previous v1 mark for history; D uses the adopted symbol.
/// Production stays on the static adopted mark.
struct MemoraThinkingMotionExampleView: View {
  @State private var playing = Set(MemoraThinkingIndicator.Motion.animatedCases)

  private var allPlaying: Bool {
    playing.count == MemoraThinkingIndicator.Motion.animatedCases.count
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
        Text("架空の表示比較です。記録の保存・外部通信は行いません。Playful Assemblyは採用済みで、A–Cは旧v1形状の参考、Dは新シンボルの比較候補です。実際のAsk AIは静止表示のままです。")
          .font(.footnote)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)

        Toggle("すべて再生", isOn: Binding {
          allPlaying
        } set: { isOn in
          playing = isOn ? Set(MemoraThinkingIndicator.Motion.animatedCases) : []
        })

        ForEach(MemoraThinkingIndicator.Motion.allCases) { motion in
          row(for: motion)
        }

        Text("Reduce Motionではすべて静止シンボルになります。画面が非アクティブの間も停止します。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(MemoraSpacing.screen)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .navigationTitle("ブランドのモーション")
    .navigationBarTitleDisplayMode(.inline)
  }

  private func row(for motion: MemoraThinkingIndicator.Motion) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      HStack(alignment: .center, spacing: MemoraSpacing.lg) {
        MemoraThinkingIndicator(motion: motion, width: 96,
          isAnimating: playing.contains(motion))
          .frame(width: 112, alignment: .leading)

        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(motion.title)
            .font(MemoraTypography.rowTitle)
          Text(motion.detail)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        if motion == .still {
          Text("現行")
            .font(MemoraTypography.metadata)
            .foregroundStyle(.secondary)
            .frame(width: MemoraSpacing.touchTarget)
        } else {
          Button(playing.contains(motion) ? "停止" : "再生",
            icon: playing.contains(motion) ? .pauseFill : .playFill) {
            if playing.contains(motion) {
              playing.remove(motion)
            } else {
              playing.insert(motion)
            }
          }
          .labelStyle(.iconOnly)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .accessibilityLabel(playing.contains(motion) ? "\(motion.title)を停止" : "\(motion.title)を再生")
        }
      }
      Divider()
    }
  }
}
#endif

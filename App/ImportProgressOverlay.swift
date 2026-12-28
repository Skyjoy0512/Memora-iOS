import SwiftUI

struct ImportProgressOverlay: View {
  /// Nil while the work cannot be measured, shown as an indeterminate spinner.
  var progress: Double?

  var body: some View {
    ZStack {
      Color.black.opacity(0.22)
        .ignoresSafeArea()

      VStack(spacing: MemoraSpacing.lg) {
        if let progress {
          MemoraPlaneProgress(value: progress)
            .frame(maxWidth: 264)
            .memoraEnter()
        } else {
          MemoraSpinner(size: MemoraSpacing.group, label: "取り込み中", immediate: true)
            .frame(width: 264, height: MemoraSpacing.page * 3)
            .memoraEnter()
        }

        VStack(spacing: MemoraSpacing.xs) {
          Text("取り込んでいます")
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("元のファイルを残して、内容を準備します")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.center)
        }
        .memoraEnter()
      }
      .padding(MemoraSpacing.xxl)
      .frame(maxWidth: 310)
      .background(MemoraPalette.card,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .padding(.horizontal, MemoraSpacing.group)
      .memoraScreenEntrance()
    }
    .accessibilityElement(children: .ignore)
    .accessibilityAddTraits(.isModal)
    .accessibilityLabel("音声を取り込み中")
    .accessibilityValue(progress.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "")
  }
}

import SwiftUI

/// How much of the recording is written down, in settled minutes.
struct TranscriptionProgressBar: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var progress: TranscriptionProgress

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .firstTextBaseline) { title; Spacer(minLength: MemoraSpacing.md); amount }
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) { title; amount }
      }
      GeometryReader { geometry in
        Capsule().fill(.memoraChip)
          .overlay(alignment: .leading) {
            Capsule().fill(MemoraPalette.textPrimary)
              .frame(width: max(geometry.size.height, geometry.size.width * progress.fraction))
          }
      }
      .frame(height: MemoraSpacing.sm)
      .animation(reduceMotion ? nil : MemoraMotion.control, value: progress.fraction)
      .accessibilityHidden(true)
      Text("ほかの画面を見ていても続きます")
        .font(MemoraTypography.secondary)
        .foregroundStyle(.memoraQuiet)
        .fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("transcription.progress")
  }

  private var title: some View {
    Text("文字に起こしています")
      .font(MemoraTypography.rowTitle)
      .foregroundStyle(MemoraPalette.textPrimary)
  }

  @ViewBuilder
  private var amount: some View {
    if let label = progress.label {
      Text(label)
        .font(MemoraTypography.fact.monospacedDigit())
        .foregroundStyle(.memoraQuiet)
    }
  }
}

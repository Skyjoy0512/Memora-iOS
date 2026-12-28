import SwiftUI

struct DocumentPDFExportProgressView: View {
  @AccessibilityFocusState private var isTitleFocused: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var progress: DocumentPDFProgress
  var cancel: () -> Void

  var body: some View {
    VStack(spacing: 0) {
      switch progress {
      case .preparing:
        VStack(spacing: MemoraSpacing.lg) {
          Text("PDFを書き出しています")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.center)
            .accessibilityFocused($isTitleFocused)
          MemoraLoadingLabel(label: "ページを組んでいます…", immediate: true)
          Button("やめる", role: .cancel, action: cancel)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(minHeight: MemoraSpacing.touchTarget)
            .padding(.top, MemoraSpacing.xl)
        }
      case .writing(let completed, let total):
        VStack(spacing: 0) {
          MemoraPageStack(completed: completed, total: total)
            .frame(maxWidth: MinutesLayout.pdfPageStackWidth)
            .scaleEffect(0.724)
            .frame(height: MinutesLayout.pdfPageStackHeight)
            .accessibilityHidden(true)
          Text("PDFにしています")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.center)
            .padding(.top, MemoraSpacing.sm)
            .accessibilityFocused($isTitleFocused)
          Text("\(completed) / \(total) ページ")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.top, MemoraSpacing.xs)
            .accessibilityLabel("\(completed) / \(total)ページを作成")
          progressBar(completed: completed, total: total)
            .padding(.top, MemoraSpacing.xl)
          Button("やめる", role: .cancel, action: cancel)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(minHeight: MemoraSpacing.touchTarget)
            .padding(.top, MemoraSpacing.xl)
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.xxl)
    .padding(.top, MemoraSpacing.xxl)
    .padding(.bottom, MemoraSpacing.md)
    .frame(maxWidth: MinutesLayout.pdfCardWidth)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MinutesLayout.pdfCardRadius, style: .continuous))
    .padding(MemoraSpacing.xl)
    .accessibilityElement(children: .contain)
    .accessibilityAddTraits(.isModal)
    .accessibilityIdentifier("document.pdf.progress")
    .onAppear { isTitleFocused = true }
  }

  private func progressBar(completed: Int, total: Int) -> some View {
    let fraction = min(1, max(0, Double(completed) / Double(max(1, total))))
    return GeometryReader { geometry in
      ZStack(alignment: .leading) {
        Capsule()
          .fill(MemoraPalette.border)
        Capsule()
          .fill(MemoraPalette.textPrimary)
          .frame(width: max(2, geometry.size.width * fraction))
      }
    }
    .frame(width: MinutesLayout.pdfProgressWidth, height: 4)
    .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: fraction)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("PDFの書き出し")
    .accessibilityValue(Text(fraction, format: .percent.precision(.fractionLength(0))))
  }
}

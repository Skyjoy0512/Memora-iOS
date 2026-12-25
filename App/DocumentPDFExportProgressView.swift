import SwiftUI

struct DocumentPDFExportProgressView: View {
  @AccessibilityFocusState private var isTitleFocused: Bool
  var progress: DocumentPDFProgress
  var cancel: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      Text("PDFを書き出しています").font(MemoraTypography.rowTitle)
        .accessibilityFocused($isTitleFocused)
      switch progress {
      case .preparing:
        MemoraLoadingLabel(label: "ページを組んでいます…")
      case .writing(let completed, let total):
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          MemoraProgressLine(value: Double(completed) / Double(max(1, total)), label: "PDFの書き出し")
          Text("\(completed) / \(total)ページを作成")
        }
      }
      Button("キャンセル", role: .cancel, action: cancel)
        .buttonStyle(.bordered)
        .controlSize(.large)
    }
    .padding(24)
    .frame(maxWidth: 360, alignment: .leading)
    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    .padding(20)
    .accessibilityElement(children: .contain)
    .accessibilityAddTraits(.isModal)
    .accessibilityIdentifier("document.pdf.progress")
    .onAppear { isTitleFocused = true }
  }
}

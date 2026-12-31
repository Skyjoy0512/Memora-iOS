#if DEBUG
import PDFKit
import SwiftUI

/// Runs the real renderers and shows what they made, so the PDF and the
/// picture can be checked without opening a share sheet.
struct NoteShareFilesExampleView: View {
  @Environment(MemoraModel.self) private var model
  var meeting: Meeting
  @State private var picture: UIImage?
  @State private var pages: [UIImage] = []
  @State private var failure: String?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
        Text(failure ?? "PDF \(pages.count)ページ")
          .font(MemoraTypography.sectionHeading)
          .accessibilityIdentifier("share.files.status")
        ForEach(Array(pages.enumerated()), id: \.offset) { _, page in
          Image(uiImage: page).resizable().scaledToFit()
        }
        if let picture {
          Text("画像").font(MemoraTypography.sectionHeading)
          Image(uiImage: picture).resizable().scaledToFit()
        }
      }
      .padding(MemoraSpacing.screen)
    }
    .background(MemoraPalette.selection)
    .task {
      let share = model.summaryShare(of: meeting)
      let document = share.document(for: .absent, parts: share.startingParts(for: .absent))
      do {
        let image = try NoteShareRenderer.image(document, tone: model.tone(for: meeting))
        picture = UIImage(contentsOfFile: image.path)
        let pdf = try await NoteShareRenderer.pdf(document, tone: model.tone(for: meeting))
        if let file = PDFDocument(url: pdf) {
          pages = (0..<file.pageCount).compactMap { file.page(at: $0)?.thumbnail(of: CGSize(width: 1_190, height: 1_684), for: .mediaBox) }
        }
      } catch {
        failure = "作れませんでした"
      }
    }
  }
}
#endif

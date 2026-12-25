import SwiftUI

struct DocumentSlidesView: View {
  var document: MemoraDocument

  var body: some View {
    let pages = SlidePageLayout.pages(for: document)
    LazyVStack(alignment: .leading, spacing: MemoraSpacing.section) {
      ForEach(pages.enumerated(), id: \.element.id) { index, page in
        DocumentSlidePageView(page: page, number: index + 1, total: pages.count)
      }
    }
  }
}

private struct DocumentSlidePageView: View {
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  var page: SlidePage
  var number: Int
  var total: Int

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text("\(number) / \(total)")
        .font(MemoraTypography.metadata.monospacedDigit())
        .foregroundStyle(.secondary)
        .accessibilityLabel("\(total)ページ中\(number)ページ")
      if dynamicTypeSize.isAccessibilitySize {
        SlideReadingContent(page: page)
      } else {
        SlideView(page: page)
        DisclosureGroup {
          SlideReadingContent(page: page)
        } label: {
          Text("テキストを読む")
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
        }
          .font(.subheadline)
      }
      if !page.notes.isEmpty {
        DisclosureGroup {
          Text(page.notes)
            .memoraReadingText()
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
          Text("発表者ノート")
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
        }
        .font(.subheadline)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct SlideReadingContent: View {
  var page: SlidePage

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      Text(page.title)
        .font(MemoraTypography.sectionHeading.bold())
        .accessibilityAddTraits(.isHeader)
      ForEach(page.bullets) { bullet in
        Text(bullet.text).memoraReadingText()
      }
      if let text = page.readingText {
        Text(text.joined(separator: "\n\n")).memoraReadingText()
      }
    }
    .textSelection(.enabled)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

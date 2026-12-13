import SwiftUI

/// One scrollable legal document. The Figma Mobile frame is the first viewport
/// of the Full Content frame, so both nodes share this screen. The draft notice
/// stays visible above the text; it is not presented as a published policy.
struct LegalDocumentView: View {
  var document: LegalDocument

  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .caption) private var eyebrowSize: CGFloat = 11
  @ScaledMetric(relativeTo: .caption) private var eyebrowLine: CGFloat = 19
  @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 28
  @ScaledMetric(relativeTo: .title) private var titleLine: CGFloat = 47
  @ScaledMetric(relativeTo: .caption) private var versionSize: CGFloat = 12
  @ScaledMetric(relativeTo: .caption) private var versionLine: CGFloat = 20
  @ScaledMetric(relativeTo: .subheadline) private var noticeTitleSize: CGFloat = 13
  @ScaledMetric(relativeTo: .subheadline) private var noticeTitleLine: CGFloat = 22
  @ScaledMetric(relativeTo: .caption) private var noticeBodySize: CGFloat = 12
  @ScaledMetric(relativeTo: .caption) private var noticeBodyLine: CGFloat = 20
  @ScaledMetric(relativeTo: .headline) private var headingSize: CGFloat = 17
  @ScaledMetric(relativeTo: .headline) private var headingLine: CGFloat = 29
  @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 15
  @ScaledMetric(relativeTo: .body) private var bodyLine: CGFloat = 25
  @ScaledMetric(relativeTo: .caption) private var footerSize: CGFloat = 12
  @ScaledMetric(relativeTo: .caption) private var footerLine: CGFloat = 20

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        header
        notice
          .padding(.top, 26)
        divider
          .padding(.top, 26)
        sections
          .padding(.top, 26)
        divider
          .padding(.top, 26)
        footer
          .padding(.top, 26)
      }
      .padding(.horizontal, 24)
      .padding(.top, 10)
      .padding(.bottom, 34)
    }
    .background(MemoraPalette.card)
    .navigationBarTitleDisplayMode(.inline)
    .navigationBarBackButtonHidden(true)
    .toolbar {
      ToolbarItem(placement: .principal) {
        Text(document.kind.navigationTitle)
          .font(.system(size: 18, weight: .medium))
      }
      ToolbarItem(placement: .topBarLeading) {
        ToolbarIconButton("戻る", icon: .chevronLeft) { dismiss() }
      }
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("MEMORA  /  LEGAL")
        .font(.system(size: eyebrowSize, weight: .medium))
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: eyebrowLine, alignment: .leading)

      Text(document.kind.navigationTitle)
        .font(.system(size: titleSize, weight: .semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(minHeight: titleLine, alignment: .leading)
        .padding(.top, 8)

      Text(document.kind.englishTitle)
        .font(.system(size: eyebrowSize, weight: .medium))
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: eyebrowLine, alignment: .leading)
        .padding(.top, 8)

      Text(LegalDocument.version)
        .font(.system(size: versionSize, weight: .medium))
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: versionLine, alignment: .leading)
        .padding(.top, 8)
    }
  }

  private var notice: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(LegalDocument.noticeTitle)
        .font(.system(size: noticeTitleSize, weight: .semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(minHeight: noticeTitleLine, alignment: .leading)

      Text(LegalDocument.noticeBody)
        .font(.system(size: noticeBodySize))
        .foregroundStyle(MemoraPalette.textPrimary.opacity(0.75))
        .lineSpacing(max(0, noticeBodyLine - noticeBodySize * 1.2))
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.horizontal, 14)
    .padding(.top, 12)
    .padding(.bottom, 16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.secondaryBackground, in: RoundedRectangle(cornerRadius: 12))
    .overlay {
      if colorScheme == .dark {
        RoundedRectangle(cornerRadius: 12)
          .strokeBorder(MemoraPalette.border.opacity(0.7), lineWidth: 1)
      }
    }
  }

  private var sections: some View {
    VStack(alignment: .leading, spacing: 26) {
      ForEach(document.sections) { section in
        VStack(alignment: .leading, spacing: 9) {
          Text(section.heading)
            .font(.system(size: headingSize, weight: .semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(minHeight: headingLine, alignment: .leading)

          ForEach(Array(section.paragraphs.enumerated()), id: \.offset) { _, paragraph in
            Text(paragraph)
              .font(.system(size: bodySize))
              .foregroundStyle(MemoraPalette.textPrimary.opacity(0.82))
              .lineSpacing(max(0, bodyLine - bodySize * 1.2))
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
    }
  }

  private var footer: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(LegalDocument.footerVersion)
        .font(.system(size: footerSize, weight: .medium))
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: footerLine, alignment: .leading)
      Text(LegalDocument.footerDate)
        .font(.system(size: footerSize))
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: footerLine, alignment: .leading)
    }
  }

  private var divider: some View {
    Rectangle()
      .fill(MemoraPalette.border)
      .frame(height: 1)
  }
}

import Foundation
import SwiftUI

/// A card for the Library's grid layout. It shows only content that already
/// exists: a page's saved text, the record's source glyph and duration, and a
/// Web source's title and domain. Saved source thumbnails are read as before;
/// a local PDF additionally gets a lazily rendered first-page preview from its
/// own workspace file.
struct LibraryKnowledgeCard: View {
  enum Item {
    case record(Meeting, sharedBy: String?)
    case source(ProjectSource)
    case document(MemoraDocument)
  }

  var item: Item

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      artwork
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(title)
          .font(MemoraTypography.body.weight(.medium))
          .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
          .fixedSize(horizontal: false, vertical: true)
        Text(metadata)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
          .fixedSize(horizontal: false, vertical: true)
        if let domain {
          Text(domain)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
        }
        if let previewText {
          Text(previewText)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
            .fixedSize(horizontal: false, vertical: true)
        }
        if let sharedBy {
          SharedOwnerBadge(ownerName: sharedBy)
        }
        if let meeting = sampleMeeting,
           SampleContent.isSample(meetingID: meeting.id),
           !meeting.displayTitle.contains("（サンプル）") {
          SampleTag()
        }
      }
    }
    .padding(MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card))
    .overlay {
      RoundedRectangle(cornerRadius: MemoraRadius.card)
        .stroke(MemoraPalette.border, lineWidth: 1)
    }
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card))
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder
  private var artwork: some View {
    switch item {
    case .record(let meeting, _):
      iconTile(meeting.source.icon)
    case .source(let source):
      if source.kind == .pdf, source.localFileReference != nil {
        LibraryPDFThumbnail(source: source)
      } else if source.thumbnailReference != nil || source.service != nil {
        ProjectSourceThumbnail(source: source, size: 36, iconSize: 20)
          .frame(width: 36, height: 36)
          .background(MemoraPalette.selection, in: RoundedRectangle(cornerRadius: MemoraRadius.small))
      } else {
        iconTile(source.icon)
      }
    case .document(let document):
      if let ref = document.artifactFileReference,
         ["docx", "pptx"].contains(where: { document.artifactFormat?.lowercased() == $0 }) {
        MemoraFileIcon(fileReference: ref, fallback: document.kind.symbol, size: 28)
          .frame(width: 36, height: 36)
      } else {
        iconTile(document.kind.symbol)
      }
    }
  }

  private func iconTile(_ icon: MemoraIcon) -> some View {
    Image(icon: icon, size: 20)
      .foregroundStyle(MemoraPalette.textSecondary)
      .frame(width: 36, height: 36)
      .background(MemoraPalette.selection, in: RoundedRectangle(cornerRadius: MemoraRadius.small))
      .accessibilityHidden(true)
  }

  private var title: String {
    switch item {
    case .record(let meeting, _): meeting.displayTitle
    case .source(let source): source.title
    case .document(let document): document.displayTitle
    }
  }

  private var metadata: String {
    switch item {
    case .record(let meeting, _):
      var parts = [MemoraFormat.relativeDate(meeting.createdAt), meeting.source.label]
      if meeting.duration > 0 {
        parts.append(MemoraFormat.duration(meeting.duration))
      }
      return parts.joined(separator: " · ")
    case .source(let source):
      return [source.kindLabel, MemoraFormat.relativeDate(source.createdAt)].joined(separator: " · ")
    case .document(let document):
      var parts = [document.isPage == true ? "ページ" : document.kind.label,
        MemoraFormat.documentDate(document.createdAt)]
      if document.kind == .slides {
        parts.append("\(document.slides.count)枚")
      }
      return parts.joined(separator: " · ")
    }
  }

  /// A Web source keeps its saved title and the host it was saved from. Other
  /// kinds have no domain to show.
  private var domain: String? {
    guard case .source(let source) = item, source.kind == .web,
          let url = source.originalURL,
          let host = URLComponents(url: url, resolvingAgainstBaseURL: false)?.host else { return nil }
    let lowercased = host.lowercased()
    return lowercased.hasPrefix("www.") ? String(lowercased.dropFirst(4)) : lowercased
  }

  private var previewText: String? {
    guard case .document(let document) = item else { return nil }
    let preview = document.preview
    return preview.isEmpty ? nil : preview
  }

  private var sharedBy: String? {
    guard case .record(_, let sharedBy) = item else { return nil }
    return sharedBy
  }

  private var sampleMeeting: Meeting? {
    guard case .record(let meeting, _) = item else { return nil }
    return meeting
  }
}

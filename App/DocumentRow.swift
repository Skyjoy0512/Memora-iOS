import SwiftUI

/// One document in a list: its kind, title, and where and when it was made.
struct DocumentRow: View {
  var document: MemoraDocument
  var spaceName: String?

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let preview = document.preview
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(document.displayTitle)
        .font(MemoraTypography.body.weight(.medium))
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)
      Text(caption)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
      if document.kind == .document && !preview.isEmpty {
        Text(preview)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
      }
    }
    .padding(.vertical, MemoraSpacing.sm)
    .frame(maxWidth: .infinity, minHeight: ProjectLayout.minimumRowHeight, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  private var caption: String {
    var parts = [document.weekStart == nil ? document.kind.label : "週報", MemoraFormat.documentDate(document.createdAt)]
    if let spaceName {
      parts.append(spaceName)
    }
    if document.kind == .slides {
      parts.append("\(document.slides.count)枚")
    }
    return parts.joined(separator: " · ")
  }
}

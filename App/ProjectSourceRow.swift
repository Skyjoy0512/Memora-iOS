import SwiftUI

struct ProjectSourceRow: View {
  var source: ProjectSource
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let metadata = [source.kindLabel, MemoraFormat.relativeDate(source.createdAt)]
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.sm))
      : AnyLayout(HStackLayout(alignment: .top, spacing: MemoraSpacing.md))
    layout {
      ProjectSourceThumbnail(source: source, size: MemoraFileTile.rowSize)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(source.title).font(MemoraTypography.body.weight(.medium))
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
          .fixedSize(horizontal: false, vertical: true)
        Text(metadata.joined(separator: " · "))
          .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
        if let status = acquisitionStatus {
          Text(status).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(maxWidth: .infinity, minHeight: ProjectLayout.minimumRowHeight, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private var acquisitionStatus: String? {
    switch source.processingStatus {
    case .pending, .processing:
      return "取得中"
    case .failed, .unavailable:
      return metadataOnlyStatus ?? "内容未取得"
    case .ready:
      guard source.canProvideText else {
        return metadataOnlyStatus ?? "内容未取得"
      }
      return source.textCoverage == .partial ? "一部の内容" : nil
    }
  }

  private var metadataOnlyStatus: String? {
    if hasYouTubeMetadata { return "メタデータのみ" }
    if source.kind == .web, !source.canProvideText, hasFetchedWebMetadata { return "タイトルとURLのみ" }
    return nil
  }

  private var hasYouTubeMetadata: Bool {
    source.kind == .youtube &&
      !(source.metadata?["youtubeTitle"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  private var hasFetchedWebMetadata: Bool {
    !(source.metadata?["webFetchedAt"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }
}

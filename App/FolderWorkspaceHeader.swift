import SwiftUI

/// The folder's cover at the top of its workspace. On the overview it is tall:
/// a large name, the symbol and the counts. On the other tabs it shrinks to the
/// name and one line, so the files and chats start higher. It scrolls away
/// with the content.
struct FolderWorkspaceHeader: View {
  var space: MemoraSpace
  var summary: FolderSummary
  var tone: MemoraTone
  var parentPath: String?
  var isTall = true
  var onNameVisibilityChange: (Bool) -> Void = { _ in }
  var onCoverVisibilityChange: (Bool) -> Void = { _ in }

  @Environment(\.dynamicTypeSize) private var typeSize

  private var symbol: String { FolderIcon.resolve(space.symbol).rawValue }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(space.name)
        .memoraCalmTitle(isTall ? 44 : 36)
        .lineLimit(2)
        .minimumScaleFactor(0.6)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("folder.workspace.headerTitle")
        .onGeometryChange(for: Bool.self) { proxy in
          proxy.frame(in: .global).maxY > WindowSafeArea.insets.top + 44
        } action: { _, visible in
          onNameVisibilityChange(visible)
        }

      if isTall, !typeSize.isAccessibilitySize {
        Spacer(minLength: MemoraSpacing.xxl)
        HStack(alignment: .bottom, spacing: MemoraSpacing.lg) {
          MemoraFolderGlyph(symbol: symbol, size: 78)
            .memoraDrawIn(on: symbol)
          Spacer(minLength: 0)
          VStack(alignment: .trailing, spacing: MemoraSpacing.xs) {
            Text(summary.countSummary)
            if let detail { Text(detail) }
          }
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
          .multilineTextAlignment(.trailing)
          .fixedSize(horizontal: false, vertical: true)
        }
      } else {
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          MemoraFolderGlyph(symbol: symbol, size: 20)
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
          Text([summary.countSummary, typeSize.isAccessibilitySize ? detail : nil]
            .compactMap { $0 }.joined(separator: " · "))
        }
        .font(MemoraTypography.metadata)
        .foregroundStyle(.memoraQuiet)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, MemoraSpacing.sm)
      }
    }
    .padding(.horizontal, MemoraSpacing.xxl)
    .padding(.top, MemoraSpacing.xs)
    .padding(.bottom, isTall ? MemoraSpacing.xxl : MemoraSpacing.xl)
    .frame(maxWidth: .infinity,
           minHeight: isTall && !typeSize.isAccessibilitySize ? 200 : 0,
           alignment: .topLeading)
    .memoraCover(tone)
    .onGeometryChange(for: Bool.self) { proxy in
      proxy.frame(in: .global).maxY > WindowSafeArea.insets.top + 44
    } action: { _, visible in
      onCoverVisibilityChange(visible)
    }
    .accessibilityElement(children: .combine)
  }

  private var detail: String? {
    var parts: [String] = []
    if let latest = summary.latestActivity {
      parts.append("\(MemoraFormat.shortDate(latest))更新")
    }
    if let parentPath, !parentPath.isEmpty {
      parts.append(parentPath)
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
}

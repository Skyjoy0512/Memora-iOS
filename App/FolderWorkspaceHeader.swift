import SwiftUI

/// The folder's cover at the top of its workspace. On the overview it is tall:
/// a large name, the symbol and the counts. On the other tabs it shrinks to the
/// name and one line, so the files and chats start higher. It scrolls away
/// with the content. When a note in the folder has a cover sentence, the
/// overview says where things stand instead of showing a large empty symbol.
struct FolderWorkspaceHeader: View {
  var space: MemoraSpace
  var summary: FolderSummary
  var tone: MemoraTone
  var parentPath: String?
  var isTall = true
  var standing: FolderOverview.Standing? = nil
  var onNameVisibilityChange: (Bool) -> Void = { _ in }
  var onCoverHeightChange: (CGFloat) -> Void = { _ in }

  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var symbol: String { FolderIcon.resolve(space.symbol).rawValue }

  private nonisolated func shrink(_ proxy: GeometryProxy, reduceMotion: Bool) -> CGFloat {
    guard !reduceMotion else { return 0 }
    let minY = proxy.frame(in: .scrollView).minY
    return min(1, max(0, -minY / 170))
  }

  var body: some View {
    let isReduced = reduceMotion
    VStack(alignment: .leading, spacing: 0) {
      Text(space.name)
        .memoraCalmTitle(isTall ? 44 : 36)
        .lineLimit(2)
        .minimumScaleFactor(0.6)
        .fixedSize(horizontal: false, vertical: true)
        .visualEffect { content, proxy in
          let progress = shrink(proxy, reduceMotion: isReduced)
          return content
            .scaleEffect(1 - 0.42 * progress, anchor: .topLeading)
            .opacity(1 - 0.2 * progress)
        }
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("folder.workspace.headerTitle")
        .onGeometryChange(for: Bool.self) { proxy in
          proxy.frame(in: .global).maxY > WindowSafeArea.insets.top + 44
        } action: { _, visible in
          onNameVisibilityChange(visible)
        }

      if isTall, let standing {
        Text(summary.countSummary)
          .font(MemoraTypography.fact)
          .foregroundStyle(.memoraQuiet)
          .padding(.top, MemoraSpacing.xs)
        Text(standing.text)
          .memoraCalmTitle(21)
          .lineSpacing(MemoraSpacing.xs)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.top, MemoraSpacing.xxl)
          .accessibilityIdentifier("folder.workspace.standing")
        HStack(alignment: .bottom, spacing: MemoraSpacing.md) {
          MemoraFolderGlyph(symbol: symbol, size: 40)
            .accessibilityHidden(true)
          Spacer(minLength: 0)
          Text(standing.source)
            .font(MemoraTypography.fact)
            .foregroundStyle(.memoraQuiet)
        }
        .padding(.top, MemoraSpacing.xl)
      } else if isTall, !typeSize.isAccessibilitySize {
        Spacer(minLength: MemoraSpacing.xxl)
        HStack(alignment: .bottom, spacing: MemoraSpacing.lg) {
          MemoraFolderMotionGlyph(symbol: symbol, size: 78)
            .visualEffect { content, proxy in
              let progress = shrink(proxy, reduceMotion: isReduced)
              return content
                .scaleEffect(1 - 0.5 * progress, anchor: .topTrailing)
                .offset(x: 18 * progress, y: 8 * progress)
            }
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
    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onCoverHeightChange($0) }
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

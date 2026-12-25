import SwiftUI

struct CaptureMenuSheet: View {
  var onSelect: (CaptureSheetAction) -> Void
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.verticalSizeClass) private var verticalSizeClass

  private static let items: [CaptureSheetAction] = FeatureFlags.isOnlineMeetingCaptureEnabled
    ? [.recording, .importAudio, .onlineMeeting, .newNote] : [.recording, .importAudio, .newNote]

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        ForEach(Array(Self.items.enumerated()), id: \.element) { index, action in
          if index > 0 {
            MemoraRowDivider(leadingInset: MemoraIconMetrics.slot + MemoraSpacing.md)
          }
          Button { select(action) } label: {
            HStack(spacing: MemoraSpacing.md) {
              Image(icon: action.icon, size: MemoraIconMetrics.glyph)
                .frame(width: MemoraIconMetrics.slot, height: MemoraIconMetrics.slot)
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                Text(action.title)
                  .font(MemoraTypography.body.weight(.medium))
                  .foregroundStyle(MemoraPalette.textPrimary)
                if let subtitle = action.subtitle {
                  Text(subtitle)
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
            .contentShape(Rectangle())
          }
          .accessibilityLabel(action.title)
          .accessibilityHint(action.subtitle ?? "")
        }
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.section)
      .padding(.bottom, MemoraSpacing.xl)
    }
    .scrollBounceBehavior(.basedOnSize)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .foregroundStyle(MemoraPalette.textPrimary)
    .buttonStyle(.plain)
    .presentationBackground(MemoraPalette.background)
    .presentationDetents(typeSize.isAccessibilitySize || verticalSizeClass == .compact
      ? [.large] : [.height(300)])
    .presentationDragIndicator(.visible)
    .presentationContentInteraction(.scrolls)
  }

  private func select(_ action: CaptureSheetAction) {
    InteractionFeedback.shared.send(.tap)
    onSelect(action)
  }
}

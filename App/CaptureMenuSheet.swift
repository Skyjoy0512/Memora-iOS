import SwiftUI

struct CaptureMenuSheet: View {
  var onSelect: (CaptureSheetAction) -> Void
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.verticalSizeClass) private var verticalSizeClass

  private static let items: [CaptureSheetAction] = FeatureFlags.isOnlineMeetingCaptureEnabled
    ? [.recording, .importAudio, .onlineMeeting, .newNote] : [.recording, .importAudio, .newNote]

  var body: some View {
    ScrollView {
      // Rows are separated by spacing alone, not a MemoraRowDivider.
      VStack(spacing: 0) {
        ForEach(Array(Self.items.enumerated()), id: \.element) { _, action in
          Button { select(action) } label: {
            HStack(spacing: MemoraSpacing.md) {
              Image(icon: action.icon, size: 26)
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(width: MemoraSpacing.page, height: MemoraSpacing.page)
                .background(MemoraPalette.selection,
                            in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                Text(action.title)
                  .font(MemoraTypography.rowTitle)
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
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .memoraEnter()
          .accessibilityLabel(action.title)
          .accessibilityHint(action.subtitle ?? "")
        }
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.xxl)
      .padding(.bottom, MemoraSpacing.xl)
    }
    .scrollBounceBehavior(.basedOnSize)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .foregroundStyle(MemoraPalette.textPrimary)
    .presentationBackground(MemoraPalette.background)
    .presentationDetents(typeSize.isAccessibilitySize || verticalSizeClass == .compact
      ? [.large] : [.height(270)])
    .presentationDragIndicator(.visible)
    .presentationContentInteraction(.scrolls)
    .memoraScreenEntrance()
    .memoraEnter()
  }

  private func select(_ action: CaptureSheetAction) {
    InteractionFeedback.shared.send(.tap)
    onSelect(action)
  }
}

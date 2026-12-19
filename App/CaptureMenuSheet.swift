import SwiftUI

struct CaptureMenuSheet: View {
  var onSelect: (CaptureSheetAction) -> Void
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.verticalSizeClass) private var verticalSizeClass

  private static let items: [CaptureSheetAction] = FeatureFlags.isOnlineMeetingCaptureEnabled
    ? [.recording, .importAudio, .onlineMeeting, .newNote] : [.recording, .importAudio, .newNote]
  private let cornerRadius: CGFloat = 32

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        ForEach(Self.items) { action in
          if action == .newNote {
            Divider()
              .padding(.vertical, 0)
          }
          Button { select(action) } label: {
            HStack(spacing: 14) {
              Image(icon: action.icon, size: 23)
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: 1) {
                Text(action.title)
                  .memoraFont(16, weight: .medium)
                  .foregroundStyle(MemoraPalette.textPrimary)
                if let subtitle = action.subtitle {
                  Text(subtitle)
                    .memoraFont(12)
                    .foregroundStyle(MemoraPalette.textSecondary)
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .contentShape(Rectangle())
          }
          .accessibilityLabel(action.title)
          .accessibilityHint(action.subtitle ?? "")
        }
      }
      .padding(.horizontal, 24)
      .padding(.top, 35)
      .padding(.bottom, 20)
    }
    .scrollBounceBehavior(.basedOnSize)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .foregroundStyle(MemoraPalette.textPrimary)
    .buttonStyle(.plain)
    .presentationBackground(.regularMaterial)
    .presentationCornerRadius(cornerRadius)
    .presentationDetents(typeSize.isAccessibilitySize || verticalSizeClass == .compact
      ? [.large] : [.height(244), .large])
    .presentationDragIndicator(.visible)
    .presentationContentInteraction(.scrolls)
  }

  private func select(_ action: CaptureSheetAction) {
    InteractionFeedback.shared.send(.tap)
    onSelect(action)
  }
}

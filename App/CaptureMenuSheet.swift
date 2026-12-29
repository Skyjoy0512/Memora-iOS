import SwiftUI

struct CaptureMenuSheet: View {
  var onSelect: (CaptureSheetAction) -> Void
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.verticalSizeClass) private var verticalSizeClass

  private static let items: [CaptureSheetAction] = FeatureFlags.isOnlineMeetingCaptureEnabled
    ? [.recording, .importAudio, .onlineMeeting, .newNote] : [.recording, .importAudio, .newNote]

  var body: some View {
    ScrollView {
      VStack(spacing: MemoraSpacing.md) {
        actionCard(.recording, isMain: true)
        LazyVGrid(columns: columns, spacing: MemoraSpacing.md) {
          ForEach(Self.items.filter { $0 != .recording }) { action in
            actionCard(action, isMain: false)
          }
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
      ? [.large] : [.height(Self.items.count > 3 ? 520 : 372)])
    .presentationDragIndicator(.visible)
    .presentationContentInteraction(.scrolls)
    .memoraScreenEntrance()
    .memoraEnter()
  }

  private var columns: [GridItem] {
    Array(repeating: GridItem(.flexible(minimum: 0), spacing: MemoraSpacing.md, alignment: .top),
          count: typeSize.isAccessibilitySize ? 1 : 2)
  }

  /// Recording is the one coloured card; the other ways in stay white.
  private func actionCard(_ action: CaptureSheetAction, isMain: Bool) -> some View {
    Button { select(action) } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        Text(action.title)
          .memoraCalmTitle(isMain ? 26 : 18)
          .multilineTextAlignment(.leading)
        Spacer(minLength: MemoraSpacing.sm)
        HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
          Image(icon: action.icon, size: isMain ? 46 : 30)
            .accessibilityHidden(true)
          Spacer(minLength: 0)
          if isMain, let subtitle = action.subtitle {
            Text(subtitle)
              .font(MemoraTypography.metadata)
              .foregroundStyle(.memoraQuiet)
              .multilineTextAlignment(.trailing)
          }
        }
      }
      .padding(MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: isMain ? 156 : 128, alignment: .topLeading)
      .modifier(CaptureCardSurface(isMain: isMain))
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .memoraEnter()
    .accessibilityLabel(action.title)
    .accessibilityHint(action.subtitle ?? "")
  }

  private func select(_ action: CaptureSheetAction) {
    InteractionFeedback.shared.send(.tap)
    onSelect(action)
  }
}

private struct CaptureCardSurface: ViewModifier {
  var isMain: Bool

  func body(content: Content) -> some View {
    if isMain {
      content.memoraTone(.suna)
    } else {
      content.memoraCard()
    }
  }
}

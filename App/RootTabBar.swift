import SwiftUI

struct RootTabBar: View {
  @Binding var selection: RootTab
  var interaction: RootTabInteraction
  var isInteractive: Bool
  var collapseState: RootTabScrollState? = nil
  var onReselect: (RootTab) -> Void = { _ in }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @Environment(\.scenePhase) private var scenePhase

  private static let preferredPitch: CGFloat = 82
  private static let height: CGFloat = 50
  static let layoutWidth: CGFloat = preferredPitch * CGFloat(RootTab.allCases.count)
  static let layoutInnerHeight: CGFloat = height
  static let layoutHeight: CGFloat = height + MemoraSpacing.xs * 2

  var body: some View {
    let interactive = isInteractive && !(collapseState?.isCollapsed ?? false)
    HStack(spacing: 0) {
      ForEach(RootTab.allCases) { tab in
        Button { select(tab) } label: {
          Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(interactive ? tab.title : ""))
        .accessibilityAddTraits(tab == selection ? .isSelected : [])
        .accessibilityIdentifier(interactive ? "root.tab.\(tab.rawValue)" : "")
        .accessibilityHidden(!interactive)
      }
    }
    .frame(maxWidth: Self.preferredPitch * CGFloat(RootTab.allCases.count))
    .overlay {
      RootTabTouchSurface(
        onBegin: { point, frame, timestamp in
          interaction.begin(at: point, in: frame, timestamp: timestamp, reduceMotion: reduceMotion)
        },
        onMove: interaction.move,
        onEnd: { point in
          if case .tab(let tab) = interaction.end(at: point) { select(tab) }
        },
        onCancel: interaction.cancel
      )
      .allowsHitTesting(!voiceOver)
      .accessibilityHidden(true)
    }
    .anchorPreference(key: RootTabBarAnchor.self, value: .bounds) { $0 }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.xs)
    .frame(maxWidth: .infinity)
    .allowsHitTesting(interactive)
    .accessibilityHidden(!interactive)
    .onDisappear(perform: interaction.cancel)
    .onChange(of: interactive) { _, enabled in if !enabled { interaction.cancel() } }
    .onChange(of: selection) { _, _ in interaction.cancel() }
    .onChange(of: scenePhase) { _, phase in if phase != .active { interaction.cancel() } }
    .onChange(of: reduceMotion) { _, _ in interaction.cancel() }
  }

  private func select(_ tab: RootTab) {
    guard isInteractive, !(collapseState?.isCollapsed ?? false) else { return }
    InteractionFeedback.shared.send(.selection)
    if tab == selection {
      onReselect(tab)
    } else {
      selection = tab
    }
  }
}

struct RootTabBarAnchor: PreferenceKey {
  static var defaultValue: Anchor<CGRect>? { nil }

  static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
    value = nextValue() ?? value
  }
}

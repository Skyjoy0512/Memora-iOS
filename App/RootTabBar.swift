import SwiftUI

struct RootTabBar: View {
  @Binding var selection: RootTab
  var interaction: RootTabInteraction
  var isInteractive: Bool
  var quickActions: (RootTab) -> [RootTabQuickAction]
  var onQuickAction: (RootTabQuickAction) -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @Environment(\.scenePhase) private var scenePhase
  @State private var frame = CGRect.zero

  private static let preferredPitch: CGFloat = 82
  private static let height: CGFloat = 50
  static let layoutWidth: CGFloat = preferredPitch * CGFloat(RootTab.allCases.count)
  static let layoutInnerHeight: CGFloat = height
  static let layoutHeight: CGFloat = height + MemoraSpacing.xs * 2

  var body: some View {
    HStack(spacing: 0) {
      ForEach(RootTab.allCases) { tab in
        Button { select(tab) } label: {
          Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(tab == selection ? .isSelected : [])
        .accessibilityIdentifier("root.tab.\(tab.rawValue)")
        .accessibilityActions {
          if !quickActions(tab).isEmpty {
            Button("クイックアクションを開く") {
              interaction.openMenu(for: tab, reduceMotion: reduceMotion)
            }
          }
        }
        .accessibilityHidden(!isInteractive)
      }
    }
    .frame(maxWidth: Self.preferredPitch * CGFloat(RootTab.allCases.count))
    .overlay {
      RootTabTouchSurface(
        frame: frame,
        onBegin: { point, frame, timestamp in
          interaction.begin(at: point, in: frame, timestamp: timestamp, reduceMotion: reduceMotion) { !quickActions($0).isEmpty }
        },
        onMove: interaction.move,
        onEnd: { point in
          switch interaction.end(at: point) {
          case .tab(let tab): select(tab)
          case .action(let action): onQuickAction(action)
          case nil: break
          }
        },
        onCancel: interaction.cancel
      )
      .allowsHitTesting(!voiceOver)
      .accessibilityHidden(true)
    }
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
    .anchorPreference(key: RootTabBarAnchor.self, value: .bounds) { $0 }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.xs)
    .frame(maxWidth: .infinity)
    .allowsHitTesting(isInteractive)
    .accessibilityHidden(!isInteractive)
    .onDisappear(perform: interaction.cancel)
    .onChange(of: isInteractive) { _, enabled in if !enabled { interaction.cancel() } }
    .onChange(of: selection) { _, _ in interaction.cancel() }
    .onChange(of: scenePhase) { _, phase in if phase != .active { interaction.cancel() } }
    .onChange(of: reduceMotion) { _, _ in interaction.cancel() }
  }

  private func select(_ tab: RootTab) {
    guard isInteractive, tab != selection else { return }
    InteractionFeedback.shared.send(.selection)
    selection = tab
  }
}

struct RootTabBarAnchor: PreferenceKey {
  static var defaultValue: Anchor<CGRect>? { nil }

  static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
    value = nextValue() ?? value
  }
}

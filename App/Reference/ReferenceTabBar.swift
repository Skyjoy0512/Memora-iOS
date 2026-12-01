#if DEBUG
import SwiftUI

/// Method A: keep Memora's TabView, NavigationStacks and footer, and replace
/// only the bar with the upstream UISegmentedControl engine.
struct ReferenceTabBar: View {
  @Binding var selection: RootTab
  var isInteractive: Bool
  var quickActions: (RootTab) -> [RootTabQuickAction]
  var style: TabsBar.Style
  var menu: TabsMenu
  var onQuickAction: (RootTabQuickAction) -> Void
  var onFrame: (CGRect) -> Void

  var body: some View {
    TabsBar(items: items, style: style, menu: menu, selection: indexBinding)
      .frame(maxWidth: .infinity)
      .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onFrame($0) }
      .padding(.vertical, MemoraSpacing.xs)
      .allowsHitTesting(isInteractive)
      .accessibilityHidden(!isInteractive)
      .onChange(of: isInteractive) { _, enabled in
        if !enabled { menu.show(nil) }
      }
      .onAppear { NavigationDiagnostics.shared.engine = .reference }
      .task {
        try? await Task.sleep(for: .milliseconds(700))
        let diagnostics = NavigationDiagnostics.shared
        diagnostics.persist()
        print("""
        Memora reference diagnostics: lens=\(diagnostics.nativeLensDetected) \
        fallback=\(diagnostics.fallbackActive) updateLink=\(diagnostics.updateLinkActive) \
        icons=\(diagnostics.iconRenderCount) show=\(diagnostics.showCount) \
        updates=\(diagnostics.updateUIViewCount)
        """)
        try? await Task.sleep(for: .seconds(4))
        NavigationDiagnostics.shared.persist()
      }
  }

  private var indexBinding: Binding<Int> {
    Binding {
      RootTab.allCases.firstIndex(of: selection) ?? 0
    } set: { index in
      guard RootTab.allCases.indices.contains(index) else { return }
      let tab = RootTab.allCases[index]
      guard tab != selection else { return }
      InteractionFeedback.shared.send(.selection)
      selection = tab
    }
  }

  private var items: [TabsBar.Item] {
    RootTab.allCases.map { tab in
      TabsBar.Item(
        title: tab.title,
        image: ReferenceTabsIcon.image(for: tab, filled: false),
        selectedImage: ReferenceTabsIcon.image(for: tab, filled: true),
        hasMenu: !quickActions(tab).isEmpty,
        identifier: "root.tab.\(tab.rawValue)"
      )
    }
  }
}
#endif

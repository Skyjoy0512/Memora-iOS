#if DEBUG
import SwiftUI

/// Method A: keep Memora's TabView, NavigationStacks and footer, and replace
/// only the bar with the upstream UISegmentedControl engine.
struct ReferenceTabBar: View {
  @Binding var selection: RootTab
  var isInteractive: Bool
  var collapseState: RootTabScrollState? = nil
  var onReselect: (RootTab) -> Void = { _ in }
  var style: TabsBar.Style
  @State private var menu = TabsMenu()

  var body: some View {
    let interactive = isInteractive && !(collapseState?.isCollapsed ?? false)
    TabsBar(items: items, style: style, menu: menu, selection: indexBinding,
             isAccessibilityHidden: !interactive)
      .frame(maxWidth: .infinity)
      .padding(.vertical, MemoraSpacing.xs)
      .allowsHitTesting(interactive)
      .accessibilityHidden(!interactive)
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
      InteractionFeedback.shared.send(.selection)
      if tab == selection {
        onReselect(tab)
      } else {
        selection = tab
      }
    }
  }

  private var items: [TabsBar.Item] {
    RootTab.allCases.map { tab in
      TabsBar.Item(
        title: tab.title,
        image: ReferenceTabsIcon.image(for: tab, filled: false),
        selectedImage: ReferenceTabsIcon.image(for: tab, filled: true),
        identifier: "root.tab.\(tab.rawValue)"
      )
    }
  }
}
#endif

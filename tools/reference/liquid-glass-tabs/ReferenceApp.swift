#if DEBUG && targetEnvironment(simulator)
import SwiftUI

@main
struct ReferenceApp: App {
  @State private var selection = ReferenceTab.library
  @State private var lastAction: String?

  var body: some Scene {
    WindowGroup {
      Tabs.Root(selection: $selection) {
        Tabs.Tab("ライブラリ", systemImage: "folder", value: ReferenceTab.library) {
          panel(.library)
        }
        .contextMenu {
          action("録音を開始", icon: "mic")
          action("ファイルを追加", icon: "doc.badge.plus")
          action("URLを追加", icon: "link")
          action("新規プロジェクト", icon: "folder.badge.plus")
        }
        Tabs.Tab("ジャーナル", systemImage: "calendar", value: ReferenceTab.journal) {
          panel(.journal)
        }
        .contextMenu {
          action("イベントを追加", icon: "calendar.badge.plus")
          action("日記を書く", icon: "square.and.pencil")
          action("今日に移動", icon: "calendar")
        }
        Tabs.Tab("Ask AI", systemImage: "sparkle", value: ReferenceTab.askAI) {
          panel(.askAI)
        }
        .contextMenu {
          action("新規チャット", icon: "square.and.pencil")
          action("チャット履歴", icon: "clock")
        }
      }
    }
  }

  private func panel(_ tab: ReferenceTab) -> some View {
    NavigationStack {
      List {
        Section {
          if let lastAction { Text(lastAction).accessibilityIdentifier("reference.lastAction") }
          ForEach(1...20, id: \.self) { index in
            Text("スクロール確認 \(index)")
          }
        } header: {
          Text("Liquid Glass 参照アプリ")
        }
      }
      .navigationTitle(tab.title)
    }
  }

  private func action(_ title: String, icon: String) -> some View {
    Button {
      lastAction = title
    } label: {
      Label(title, systemImage: icon)
    }
  }
}

private enum ReferenceTab: Hashable {
  case library, journal, askAI

  var title: String {
    switch self {
    case .library: "ライブラリ"
    case .journal: "ジャーナル"
    case .askAI: "Ask AI"
    }
  }
}
#else
#error("Build the reference app in Debug for an iOS simulator.")
#endif

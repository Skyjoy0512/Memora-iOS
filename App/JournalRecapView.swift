import SwiftUI

/// Looking back on one day. The journal lane fills this in.
struct JournalRecapView: View {
  var date: Date

  var body: some View {
    MemoraEmptyState(illustration: .notebook, title: "ふりかえりはまだありません")
  }
}

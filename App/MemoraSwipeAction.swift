import SwiftUI

/// One revealed swipe action for rows outside a native `List`.
struct MemoraSwipeAction {
  enum Kind {
    case select
    case destructive
  }

  var title: String
  var icon: MemoraIcon
  var kind: Kind = .select
  var action: () -> Void
}

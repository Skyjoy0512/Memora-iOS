import Foundation

/// A request to bring the active tab back to its first screen and top.
struct RootTabReselectRequest: Equatable {
  var id = UUID()
  var tab: RootTab
}

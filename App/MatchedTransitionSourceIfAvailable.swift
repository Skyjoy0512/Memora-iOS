import SwiftUI

extension View {
  /// Tags a row as the source of a hero transition only when the screen was
  /// opened with a zoom namespace. A screen presented without one (for example
  /// from a sheet) keeps its ordinary push.
  @ViewBuilder
  func matchedTransitionSourceIfAvailable(
    id: some Hashable,
    in namespace: Namespace.ID?
  ) -> some View {
    if let namespace {
      matchedTransitionSource(id: id, in: namespace)
    } else {
      self
    }
  }
}

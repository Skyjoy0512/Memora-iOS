import SwiftUI

extension View {
  /// Tags a row as the source of a hero transition only when the screen was
  /// opened with a zoom namespace. A screen presented without one (for example
  /// from a sheet) keeps its ordinary push.
  @ViewBuilder
  func matchedTransitionSourceIfAvailable(
    id: some Hashable,
    in namespace: Namespace.ID?,
    radius: CGFloat = MemoraRadius.card
  ) -> some View {
    if let namespace {
      matchedTransitionSource(id: id, in: namespace) { source in
        source
          .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
          .background(MemoraPalette.background)
      }
    } else {
      self
    }
  }

  /// A note or card grows from a rounded surface, never a square snapshot.
  func memoraZoomSource(id: some Hashable, in namespace: Namespace.ID,
                        radius: CGFloat = MemoraRadius.card) -> some View {
    matchedTransitionSource(id: id, in: namespace) { source in
      source
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .background(MemoraPalette.background)
    }
  }
}

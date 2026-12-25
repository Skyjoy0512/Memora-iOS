import SwiftUI

extension View {
  /// Root screens (Home and Library) lead with their title. iOS 27.2 adds the
  /// native leading alignment for an inline title; earlier runtimes keep the
  /// standard centered inline title without losing toolbar controls.
  @ViewBuilder
  func memoraLeadingInlineTitle() -> some View {
    if #available(iOS 27.2, *) {
      toolbarTitleDisplayMode(.inline)
        .toolbarTitleAlignment(.leading)
    } else {
      toolbarTitleDisplayMode(.inline)
    }
  }
}

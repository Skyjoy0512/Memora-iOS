import SwiftUI

extension View {
  /// Root screens (Home and Library) follow the centered inline title in the
  /// approved layout. iOS 27.2 supports choosing the alignment explicitly;
  /// earlier runtimes keep their standard centered inline title.
  @ViewBuilder
  func memoraCenteredInlineTitle() -> some View {
    if #available(iOS 27.2, *) {
      toolbarTitleDisplayMode(.inline)
        .toolbarTitleAlignment(.center)
    } else {
      toolbarTitleDisplayMode(.inline)
    }
  }
}

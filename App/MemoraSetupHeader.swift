import SwiftUI

/// The top of a connection or setup screen before it is set up: a drawing, a
/// heading and one short explanation. Once connected, the screen drops it.
struct MemoraSetupHeader: View {
  var illustration: MemoraIllustration
  var title: LocalizedStringKey
  var message: LocalizedStringKey

  var body: some View {
    MemoraTonePanel(tone: .suna, illustration: illustration, title: title, message: message,
                    minHeight: 220)
      .listRowInsets(EdgeInsets())
  }
}

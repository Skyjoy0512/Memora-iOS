import SwiftUI

/// The full waiting cover lifts away to the height of the record header once
/// the first summary is ready. The content underneath is already settled; this
/// only shows the reveal for one moment.
struct SummaryReadyCurtain: View {
  var tone: MemoraTone
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var raised = false

  var body: some View {
    GeometryReader { geometry in
      let height = raised ? min(206, geometry.size.height * 0.24) : geometry.size.height
      tone.ink(isDark: colorScheme == .dark).surface
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .clipShape(UnevenRoundedRectangle(
          bottomLeadingRadius: raised ? MemoraRadius.cover : 0,
          bottomTrailingRadius: raised ? MemoraRadius.cover : 0,
          style: .continuous))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
          if reduceMotion { raised = true }
          else { withAnimation(.easeInOut(duration: 0.64)) { raised = true } }
        }
    }
    .ignoresSafeArea()
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

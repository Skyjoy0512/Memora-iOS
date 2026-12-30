import SwiftUI

/// The full waiting cover lifts away to the height of the record header once
/// the first summary is ready. The content underneath is already settled; this
/// only shows the reveal for one moment.
struct SummaryReadyCurtain: View {
  var tone: MemoraTone
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var raised = false
  @State private var isGone = false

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
        // The cover below has its own height and carries the title, so the
        // curtain clears as it arrives instead of resting on top of it.
        .opacity(isGone || reduceMotion ? 0 : 1)
        .onAppear {
          guard !reduceMotion else { return }
          withAnimation(.easeInOut(duration: 0.64)) { raised = true }
          withAnimation(.easeOut(duration: 0.24).delay(0.44)) { isGone = true }
        }
    }
    .ignoresSafeArea()
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

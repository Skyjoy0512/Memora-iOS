import SwiftUI

/// The waiting cover fills from the bottom only while the work reports real
/// progress. Without a fraction the caller keeps the plain recording drawing.
struct MemoraWaitingCoverFill: View {
  var tone: MemoraTone
  var progress: Double

  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    GeometryReader { geometry in
      let fraction = min(1, max(0, progress.isFinite ? progress : 0))
      VStack(spacing: 0) {
        Spacer(minLength: 0)
        Rectangle()
          .fill(tone.ink(isDark: colorScheme == .dark).text.opacity(0.12))
          .frame(height: geometry.size.height * CGFloat(fraction))
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
    .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: MemoraRadius.cover,
                                      bottomTrailingRadius: MemoraRadius.cover,
                                      style: .continuous))
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

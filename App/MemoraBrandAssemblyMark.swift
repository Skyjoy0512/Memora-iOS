import SwiftUI

/// One-time Assembly at the Ask AI empty state. Only the new orb travels into
/// the existing three pieces, matching the reviewed 780ms scene. The start is
/// held for the session so a parent re-render cannot restart the animation.
struct MemoraBrandAssemblyMark: View {
  var width: CGFloat = 72

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var finished = false

  @MainActor private static var assemblyStart: Date?

  var body: some View {
    TimelineView(.animation(
      minimumInterval: 1 / 60,
      paused: reduceMotion || finished
    )) { context in
      let started = Self.assemblyStart ?? context.date
      let elapsed = max(0, context.date.timeIntervalSince(started))
      let t = (reduceMotion || finished) ? 1 : min(1, elapsed / 0.78)
      let u = CGFloat(minimumJerk(t))

      ZStack {
        piece("MemoraAssemblyBlock")
        piece("MemoraAssemblyFragment")
        piece("MemoraAssemblyPeak")
        piece("MemoraAssemblyOrb")
          .scaleEffect(0.5 + 0.5 * u)
          .offset(x: width * 0.62 * (1 - u),
            y: -width * 0.22 * (1 - u))
          .opacity(0.55 + 0.45 * u)
      }
      .frame(width: width, height: width * 96 / 100)
    }
    .onAppear {
      if Self.assemblyStart == nil { Self.assemblyStart = .now }
      if reduceMotion {
        finished = true
        return
      }
      Task { @MainActor in
        try? await Task.sleep(for: .seconds(0.78))
        finished = true
      }
    }
    .accessibilityLabel("Memora")
  }

  private func piece(_ name: String) -> some View {
    Image(name)
      .renderingMode(.original)
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: width * 96 / 100)
  }

  private func minimumJerk(_ t: Double) -> Double {
    let x = min(1, max(0, t))
    return x * x * x * (10 + x * (-15 + 6 * x))
  }
}

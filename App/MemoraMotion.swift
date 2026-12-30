import SwiftUI

/// Shared motion, so movement feels like one app and can be toned down for
/// Reduce Motion in a single place.
enum MemoraMotion {
  /// Shared duration tokens (seconds). These are starting points verified on
  /// the simulator; Reduce Motion uses immediate or short crossfades.
  enum Duration {
    static let micro = 0.10
    static let fast = 0.16
    static let standard = 0.22
    static let entrance = 0.24
    static let reading = 0.18
    static let emptyState = 0.20
    static let completion = 0.22
    static let drawer = 0.30
    static let screen = 0.32
    static let tab = 0.20
    static let group = 0.05
  }

  /// Whole screens and sheets changing. Kept for the existing native
  /// transitions; new entrances use the shorter tokens below.
  static let screen = Animation.smooth(duration: Duration.screen)
  static let drawer = Animation.smooth(duration: Duration.drawer)
  /// Controls responding to a tap.
  static let control = Animation.snappy(duration: Duration.standard)
  static let press = Animation.easeOut(duration: 0.08)
  /// Letting go of a button: it comes back a little past its size.
  static let release = Animation.spring(duration: 0.32, bounce: 0.42)
  /// Moments worth celebrating, such as finishing a recording.
  static let emphasis = Animation.smooth(duration: Duration.screen)
  /// App/content entrance: ease-out fade with at most a 4 pt lift.
  static let entrance = Animation.easeOut(duration: Duration.entrance)
  /// Tab content crossfade: opacity only, no movement or scale.
  static let tabFade = Animation.easeOut(duration: Duration.tab)
  /// Reading surfaces entering for the first time: opacity only.
  static let reading = Animation.easeOut(duration: Duration.reading)
  static let emptyState = Animation.easeOut(duration: Duration.emptyState)
  static let completion = Animation.easeOut(duration: Duration.completion)
  static let standard = Animation.easeInOut(duration: Duration.standard)
  /// Native interactive spring for gestures that follow the finger.
  static let interactive = Animation.spring(duration: 0.25, bounce: 0.15)
  /// Fluid collapse for chrome and floating controls yielding to reading.
  static let tabCollapse = Animation.spring(duration: 0.42, bounce: 0.12)
}

extension View {
  /// Fades and lifts a view into place once on first appearance (4 pt max).
  func memoraAppear(delay: Double = 0) -> some View {
    modifier(MemoraAppear(delay: delay))
  }

  /// Fades the large parts of one screen in from top to bottom, 50 ms apart.
  /// Give it to at most four parts; never to the rows of a list.
  func memoraAppear(order: Int) -> some View {
    modifier(MemoraAppear(delay: Double(min(max(order, 0), 3)) * MemoraMotion.Duration.group))
  }

  /// Fades content whose place stays the same while its subject changes: a
  /// segment, a filter, loading giving way to the result. The view keeps its
  /// identity, so scroll position and state survive.
  func memoraSwitchFade<Value: Equatable>(on value: Value) -> some View {
    modifier(MemoraSwitchFade(value: value))
  }

  /// Fades the selected tab's content with opacity only. The tab bar, glass
  /// lens, toolbar and composer stay outside this modifier.
  func memoraTabContent(isSelected: Bool) -> some View {
    modifier(MemoraTabContentFade(isSelected: isSelected))
  }

  /// First appearance of a detail/reading surface: 180 ms opacity fade.
  func memoraReadingAppear() -> some View {
    modifier(MemoraReadingAppear())
  }

  /// First appearance of a top-level empty state: 200 ms opacity fade.
  func memoraEmptyStateAppear() -> some View {
    modifier(MemoraEmptyStateAppear())
  }

  /// Reveals a completed summary generation with a 220 ms fade and 4 pt lift.
  func memoraCompletionReveal(revision: UUID?) -> some View {
    modifier(MemoraCompletionReveal(revision: revision))
  }

  /// Lets important language resolve into place without turning reading into
  /// a visual effect. Reduce Motion shows the complete text immediately.
  func memoraTextReveal(enabled: Bool = true, delay: Double = 0) -> some View {
    modifier(MemoraTextReveal(enabled: enabled, delay: delay))
  }
}

extension EnvironmentValues {
  /// True inside a container that already fades, so a screen fades only once.
  @Entry var memoraIsInsideAppear = false
}

private struct MemoraAppear: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraIsInsideAppear) private var isInsideAppear
  var delay: Double
  @State private var hasAppeared = false

  func body(content: Content) -> some View {
    let isVisible = hasAppeared || isInsideAppear
    content
      .environment(\.memoraIsInsideAppear, true)
      .opacity(isVisible ? 1 : 0)
      .offset(y: isVisible || reduceMotion ? 0 : 4)
      .onAppear {
        guard !hasAppeared else { return }
        withAnimation(animation) {
          hasAppeared = true
        }
      }
      .onChange(of: reduceMotion) { _, reduced in
        if reduced { hasAppeared = true }
      }
  }

  private var animation: Animation {
    reduceMotion
      ? .linear(duration: 0.12).delay(delay)
      : MemoraMotion.entrance.delay(delay)
  }
}

/// Plays once per change and then does no work. Opacity is the only thing that
/// moves, so the content is not laid out again.
private struct MemoraSwitchFade<Value: Equatable>: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var value: Value

  func body(content: Content) -> some View {
    content.keyframeAnimator(initialValue: 1.0, trigger: value) { view, opacity in
      view.opacity(opacity)
    } keyframes: { _ in
      MoveKeyframe(reduceMotion ? 1 : 0)
      CubicKeyframe(1, duration: MemoraMotion.Duration.tab)
    }
  }
}

private struct MemoraTabContentFade: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var isSelected: Bool
  @State private var opacity: Double

  init(isSelected: Bool) {
    self.isSelected = isSelected
    _opacity = State(initialValue: isSelected ? 1 : 0)
  }

  func body(content: Content) -> some View {
    content
      .opacity(reduceMotion ? 1 : opacity)
      .onChange(of: isSelected) { _, selected in
        guard !reduceMotion else { opacity = 1; return }
        if selected {
          withAnimation(MemoraMotion.tabFade) { opacity = 1 }
        } else {
          withTransaction(Transaction(animation: nil)) { opacity = 0 }
        }
      }
      .onChange(of: reduceMotion) { _, reduced in
        withTransaction(Transaction(animation: nil)) {
          opacity = reduced ? 1 : (isSelected ? 1 : 0)
        }
      }
  }
}

private struct MemoraReadingAppear: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isVisible = false

  func body(content: Content) -> some View {
    content
      .opacity(isVisible ? 1 : 0)
      .onAppear {
        guard !isVisible else { return }
        if reduceMotion {
          isVisible = true
        } else {
          withAnimation(MemoraMotion.reading) { isVisible = true }
        }
      }
      .onChange(of: reduceMotion) { _, reduced in
        if reduced { isVisible = true }
      }
  }
}

private struct MemoraEmptyStateAppear: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isVisible = false

  func body(content: Content) -> some View {
    content
      .opacity(isVisible ? 1 : 0)
      .onAppear {
        guard !isVisible else { return }
        if reduceMotion {
          isVisible = true
        } else {
          withAnimation(MemoraMotion.emptyState) { isVisible = true }
        }
      }
      .onChange(of: reduceMotion) { _, reduced in
        if reduced { isVisible = true }
      }
  }
}

private struct MemoraCompletionReveal: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var revision: UUID?
  @State private var isVisible = true
  @State private var revealTask: Task<Void, Never>?
  @State private var revealGeneration: UUID?

  func body(content: Content) -> some View {
    content
      .opacity(isVisible ? 1 : 0)
      .offset(y: isVisible || reduceMotion ? 0 : 4)
      .onChange(of: revision) { oldValue, newValue in
        guard let newValue, newValue != oldValue else { return }
        revealTask?.cancel()
        guard !reduceMotion else {
          revealTask = nil
          revealGeneration = nil
          isVisible = true
          return
        }
        let generation = UUID()
        revealGeneration = generation
        withTransaction(Transaction(animation: nil)) { isVisible = false }
        revealTask = Task { @MainActor in
          await Task.yield()
          guard !Task.isCancelled, revealGeneration == generation else { return }
          withAnimation(MemoraMotion.completion) { isVisible = true }
          if revealGeneration == generation { revealTask = nil }
        }
      }
      .onChange(of: reduceMotion) { _, reduced in
        if reduced {
          revealTask?.cancel()
          revealTask = nil
          revealGeneration = nil
          isVisible = true
        }
      }
      .onAppear {
        if revealTask == nil { isVisible = true }
      }
      // A tab switch or pop can cancel the deferred task while the navigation
      // stack retains this view. Restore the finished state so returning never
      // reveals an invisible summary.
      .onDisappear {
        revealTask?.cancel()
        revealTask = nil
        revealGeneration = nil
        isVisible = true
      }
  }
}

private struct MemoraTextReveal: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var enabled: Bool
  var delay: Double
  @State private var revealProgress: Double
  @State private var isShown: Bool

  init(enabled: Bool, delay: Double) {
    self.enabled = enabled
    self.delay = delay
    _revealProgress = State(initialValue: enabled ? 0 : 1)
    _isShown = State(initialValue: !enabled)
  }

  func body(content: Content) -> some View {
    content
      .textRenderer(TextRevealRenderer(progress: revealProgress))
      // Symbols and shapes beside the text do not go through the renderer, so
      // they fade in quickly on their own instead of popping in.
      .opacity(isShown ? 1 : 0)
      .onAppear {
        guard revealProgress < 1 else { return }
        if reduceMotion || !enabled {
          revealProgress = 1
          isShown = true
        } else {
          withAnimation(.easeOut(duration: 0.24).delay(delay)) {
            isShown = true
          }
          withAnimation(.smooth(duration: 0.32).delay(delay)) {
            revealProgress = 1
          }
        }
      }
      .onChange(of: reduceMotion) { _, reduced in
        if reduced { revealProgress = 1; isShown = true }
      }
  }
}

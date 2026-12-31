import SwiftUI

/// The colours of a picture. On a cover it uses the cover's own ink; on the
/// page the current answer carries the folder's colour. What is new is bright
/// and large, what is over is pale, small and struck through, so the meaning
/// never rests on colour alone.
struct SummaryViewInk {
  var strong: Color
  var onStrong: Color
  var weak: Color
  var onWeak: Color
  var text: Color
  var sub: Color

  static func cover(_ ink: MemoraToneInk) -> SummaryViewInk {
    SummaryViewInk(strong: ink.text, onStrong: ink.surface, weak: ink.chip, onWeak: ink.text, text: ink.text, sub: ink.sub)
  }

  static func page(_ tone: MemoraTone, isDark: Bool) -> SummaryViewInk {
    let ink = tone.ink(isDark: isDark)
    // A pale folder colour would vanish on the gray page, so black stands in.
    let usesTone = !isDark && ink.hasLightText
    return SummaryViewInk(strong: usesTone ? ink.surface : MemoraPalette.textPrimary,
                          onStrong: usesTone ? ink.text : MemoraPalette.actionLabel,
                          weak: MemoraPalette.selection, onWeak: MemoraPalette.textPrimary,
                          text: MemoraPalette.textPrimary, sub: MemoraPalette.textSecondary)
  }
}

extension EnvironmentValues {
  /// False until a picture has been on screen once, so its parts can arrive.
  @Entry var summaryViewIsShown = true
}

/// One part of a picture arriving: the earlier ones first, the current answer
/// last and with a small bounce.
private struct SummaryPartEntrance: ViewModifier {
  @Environment(\.summaryViewIsShown) private var isShown
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var index: Int
  var isNow: Bool

  func body(content: Content) -> some View {
    let settled = isShown || reduceMotion
    let motion: Animation = isNow ? .spring(duration: 0.5, bounce: 0.3) : MemoraMotion.entrance
    content
      .opacity(settled ? 1 : 0)
      .scaleEffect(settled || !isNow ? 1 : 0.82, anchor: .bottomLeading)
      .offset(y: settled || isNow ? 0 : 8)
      .animation(reduceMotion ? nil : motion.delay(Double(min(index, 8)) * 0.07), value: isShown)
  }
}

/// A bar that grows from where it starts.
private struct SummaryBarGrowth: ViewModifier {
  @Environment(\.summaryViewIsShown) private var isShown
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var index: Int
  var isVertical: Bool

  func body(content: Content) -> some View {
    let settled = isShown || reduceMotion
    content
      .scaleEffect(x: settled || isVertical ? 1 : 0.02, y: settled || !isVertical ? 1 : 0.02,
                   anchor: isVertical ? .bottom : .leading)
      .animation(reduceMotion ? nil : MemoraMotion.emphasis.delay(0.08 + Double(min(index, 8)) * 0.07), value: isShown)
  }
}

/// Text that is over. The line is drawn after the text has arrived.
private struct SummaryStruckText: ViewModifier {
  @Environment(\.summaryViewIsShown) private var isShown
  var isStruck: Bool

  func body(content: Content) -> some View {
    content.memoraStruck(isStruck && isShown)
  }
}

extension View {
  func summaryPart(_ index: Int, isNow: Bool = false) -> some View {
    modifier(SummaryPartEntrance(index: index, isNow: isNow))
  }

  func summaryBar(_ index: Int, isVertical: Bool = false) -> some View {
    modifier(SummaryBarGrowth(index: index, isVertical: isVertical))
  }

  func summaryStruck(_ isStruck: Bool = true) -> some View {
    modifier(SummaryStruckText(isStruck: isStruck))
  }

  /// The filled, pale or empty box every picture is made of.
  func summaryTile(_ look: SummaryTileLook, ink: SummaryViewInk, radius: CGFloat = MemoraRadius.field) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    return foregroundStyle(look == .strong ? ink.onStrong : ink.onWeak)
      .background {
        switch look {
        case .strong: shape.fill(ink.strong)
        case .weak: shape.fill(ink.weak)
        case .outline: shape.strokeBorder(ink.text, lineWidth: 1.5)
        case .empty: shape.strokeBorder(ink.sub, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        }
      }
  }
}

enum SummaryTileLook { case strong, weak, outline, empty }

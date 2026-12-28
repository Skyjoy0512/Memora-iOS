import SwiftUI

struct RootTabGlassOverlay: View {
  var anchor: Anchor<CGRect>
  var selection: RootTab
  var interaction: RootTabInteraction

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.memoraAuroraActive) private var auroraActive
  @Namespace private var glass
  /// How often each icon has been chosen; a change plays its drawing once.
  @State private var plays: [RootTab: Int] = [:]

  private let tabs = RootTab.allCases

  var body: some View {
    GeometryReader { geometry in
      let bar = geometry[anchor]
      let phase = interaction.phase
      let lens = lensFrame(in: bar, phase: phase)
      let lensTint = lensTint(for: phase)

      ZStack(alignment: .topLeading) {
        GlassEffectContainer(spacing: 0) {
          Capsule()
            .fill(.clear)
            .frame(width: lens.width, height: lens.height)
            .modifier(RootTabGlassSurface(
              isOpaque: reduceTransparency || contrast == .increased,
              lensTint: lensTint
            ))
            .glassEffectID("lens", in: glass)
            .position(x: lens.midX, y: lens.midY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }

        glyphRow(in: bar, filled: false)
          .mask {
            Color.white.overlay {
              lensMask(lens).blendMode(.destinationOut)
            }
            .compositingGroup()
          }
          .allowsHitTesting(false)
          .accessibilityHidden(true)
        glyphRow(in: bar, filled: true)
          .mask { lensMask(lens) }
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
      .animation(reduceMotion ? nil : MemoraMotion.control, value: selection)
      .onChange(of: selection) { _, tab in plays[tab, default: 0] += 1 }
    }
  }

  private func lensFrame(in bar: CGRect, phase: RootTabInteraction.Phase) -> CGRect {
    let pitch = bar.width / CGFloat(tabs.count)
    var centerX = center(of: selection, in: bar)
    let centerY = bar.midY
    var width = max(0, pitch - 16)
    var height: CGFloat = 40

    switch phase {
    case .idle, .touchPending:
      break
    case .holding(let tab):
      centerX = center(of: tab, in: bar)
    case .dragging(let fraction, let stretch):
      let finger = bar.minX + fraction * bar.width
      let index = min(max(Int(fraction * CGFloat(tabs.count)), 0), tabs.count - 1)
      let hovered = center(of: tabs[index], in: bar)
      if !reduceMotion {
        // Keep the tab under the finger inside the lens while the lens follows
        // the finger, so the lens grows across the gap as the system one does.
        centerX = finger
        width = max(width + 6 + stretch, 2 * abs(finger - hovered) + 26)
        width = min(width, 120)
        height -= min(stretch, 8) * 0.27
      } else {
        centerX = hovered
      }
    }

    return CGRect(x: centerX - width / 2, y: centerY - height / 2, width: width, height: height)
  }

  private func center(of tab: RootTab, in bar: CGRect) -> CGFloat {
    let index = tabs.firstIndex(of: tab) ?? 0
    return bar.minX + (CGFloat(index) + 0.5) * bar.width / CGFloat(tabs.count)
  }

  private func lensMask(_ lens: CGRect) -> some View {
    Capsule()
      .frame(width: lens.width, height: lens.height)
      .position(x: lens.midX, y: lens.midY)
  }

  private func lensTint(for phase: RootTabInteraction.Phase) -> Double {
    switch phase {
    case .dragging: 0.18
    default: 0.70
    }
  }

  private func glyphRow(in bar: CGRect, filled: Bool) -> some View {
    ZStack {
      // Both layers cover every tab and share the lens masks: the outline row
      // loses exactly the part the filled row supplies, so no icon disappears
      // where the lens crosses it.
      ForEach(tabs) { tab in
        RootTabGlyph(
          tab: tab, filled: filled, plays: plays[tab, default: 0],
          color: filled || contrast == .increased || auroraActive
            ? MemoraPalette.textPrimary : MemoraPalette.textSecondary
        )
          .position(x: center(of: tab, in: bar), y: bar.midY)
      }
    }
  }
}

private struct RootTabGlyph: View {
  var tab: RootTab
  var filled: Bool
  var plays = 0
  var color: Color

  private static let size: CGFloat = 21

  // Cache hand-drawn paths so dragging the lens only updates positions and masks.
  private static let glyphs = Dictionary(uniqueKeysWithValues: RootTab.allCases.map { tab in
    (tab, GlyphPaths(outline: glyphPath(tab.handGlyphKey),
                     fill: glyphPath(tab.filledHandGlyphKey)))
  })

  private static func glyphPath(_ key: String) -> Path {
    guard let text = MemoraHandGlyphs.table[key] else { return Path() }
    return Path(MemoraHandPath.cgPath(text, scale: size / MemoraHandPath.grid))
  }

  var body: some View {
    let glyph = Self.glyphs[tab, default: GlyphPaths()]
    ZStack {
      if filled {
        MemoraTapDrawing(name: "tab-\(tab.handGlyphKey)", size: Self.size, trigger: plays, delay: 0.08) {
          glyph.fill.fill(color, style: FillStyle(eoFill: true))
        }
      } else {
        glyph.outline.fill(color, style: FillStyle(eoFill: true))
      }
    }
    .frame(width: Self.size, height: Self.size)
    .accessibilityHidden(true)
  }

  private struct GlyphPaths {
    var outline = Path()
    var fill = Path()
  }
}

private struct RootTabGlassSurface: ViewModifier {
  var isOpaque: Bool
  var lensTint: Double = 0.55

  @ViewBuilder
  func body(content: Content) -> some View {
    let shape = Capsule()
    if isOpaque {
      content.background(MemoraPalette.selection, in: shape)
    } else {
      content.glassEffect(.regular.tint(MemoraPalette.selection.opacity(lensTint)), in: shape)
    }
  }
}

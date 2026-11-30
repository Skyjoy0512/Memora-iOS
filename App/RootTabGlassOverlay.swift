import LucideSwift
import SwiftUI

struct RootTabGlassOverlay: View {
  var anchor: Anchor<CGRect>
  var selection: RootTab
  var interaction: RootTabInteraction
  var quickActions: (RootTab) -> [RootTabQuickAction]
  var onQuickAction: (RootTabQuickAction) -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.dynamicTypeSize) private var typeSize
  @Namespace private var glass

  private let tabs = RootTab.allCases

  var body: some View {
    GeometryReader { geometry in
      let bar = geometry[anchor]
      let geometryWidth = geometry.size.width
      let phase = interaction.phase
      let opened = phase.menuTab
      let lens = lensFrame(in: bar, phase: phase)
      let active = activeTab(phase: phase)
      let lensTint = lensTint(for: phase)

      ZStack(alignment: .topLeading) {
        if opened != nil {
          Color.clear
            .background { Color.black.opacity(0.2).ignoresSafeArea().allowsHitTesting(false) }
            .contentShape(OutsideBar(bar: bar), eoFill: true)
            .onTapGesture(perform: interaction.cancel)
            .accessibilityHidden(true)
            .transition(.opacity)
        }

        GlassEffectContainer(spacing: 0) {
          ZStack(alignment: .topLeading) {
            Capsule()
              .fill(.clear)
              .frame(width: lens.width, height: lens.height)
              .modifier(RootTabGlassSurface(
                isOpaque: reduceTransparency || contrast == .increased,
                isLens: true,
                lensTint: lensTint
              ))
              .glassEffectID("lens", in: glass)
              .position(x: lens.midX, y: lens.midY)
              .allowsHitTesting(false)
              .accessibilityHidden(true)

            if let opened {
              let available = max(1, geometryWidth - 2 * MemoraSpacing.screen)
              let width = typeSize.isAccessibilitySize ? available : min(250, available)
              let x = max(MemoraSpacing.screen, min(lens.midX - width / 2, geometryWidth - width - MemoraSpacing.screen))
              let bottom = max(0, lens.minY - MemoraSpacing.sm)
              let attachment = UnitPoint(x: (lens.midX - x) / width, y: 1)
              RootTabQuickMenu(
                actions: quickActions(opened),
                maxHeight: max(0, bottom - MemoraSpacing.sm),
                interaction: interaction,
                onAction: onQuickAction
              )
              .frame(width: width)
              .modifier(RootTabGlassSurface(isOpaque: reduceTransparency || contrast == .increased, isMenu: true))
              .glassEffectID("menu", in: glass)
              .glassEffectTransition(reduceMotion ? .identity : .materialize)
              .transition(reduceMotion ? .identity : .scale(scale: 0.2, anchor: attachment).combined(with: .opacity))
              .scaleEffect(
                x: 1 + 0.0045 * interaction.menuLean.height + 0.0025 * abs(interaction.menuLean.width),
                y: 1 - 0.0025 * interaction.menuLean.height
              )
              .offset(x: x + interaction.menuLean.width, y: interaction.menuLean.height)
              .frame(width: width, height: bottom, alignment: .bottom)
            }
          }
        }

        glyphRow(in: bar, active: active, raised: opened, lens: lens, filled: false)
          .mask {
            Color.white.overlay {
              lensMask(lens).blendMode(.destinationOut)
            }
            .compositingGroup()
          }
          .allowsHitTesting(false)
          .accessibilityHidden(true)
        glyphRow(in: bar, active: active, raised: opened, lens: lens, filled: true)
          .mask { lensMask(lens) }
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .frame(width: geometryWidth, height: geometry.size.height, alignment: .topLeading)
      .animation(reduceMotion ? nil : MemoraMotion.control, value: selection)
    }
  }

  private func lensFrame(in bar: CGRect, phase: RootTabInteraction.Phase) -> CGRect {
    let pitch = bar.width / CGFloat(tabs.count)
    var centerX = center(of: selection, in: bar)
    var centerY = bar.midY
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
    case .menuTracking(let tab), .menuPresented(let tab):
      centerX = center(of: tab, in: bar)
      centerY -= 34
      if !reduceMotion {
        width *= 1.15
        height *= 1.15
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
    case .dragging, .menuTracking, .menuPresented: 0.12
    default: 0.55
    }
  }

  private func activeTab(phase: RootTabInteraction.Phase) -> RootTab {
    switch phase {
    case .idle, .touchPending:
      return selection
    case .holding(let tab), .menuTracking(let tab), .menuPresented(let tab):
      return tab
    case .dragging(let fraction, _):
      let index = min(max(Int(fraction * CGFloat(tabs.count)), 0), tabs.count - 1)
      return tabs[index]
    }
  }

  private func glyphRow(
    in bar: CGRect, active: RootTab, raised: RootTab?, lens: CGRect, filled: Bool
  ) -> some View {
    ZStack {
      // Only the tab under the lens is filled. Everything else stays outlined,
      // including the part of the active glyph that the lens cuts away.
      ForEach(filled ? [active] : tabs) { tab in
        RootTabGlyph(
          tab: tab, filled: filled,
          color: filled || contrast == .increased ? MemoraPalette.textPrimary : MemoraPalette.textSecondary
        )
          .position(x: center(of: tab, in: bar), y: tab == raised ? lens.midY : bar.midY)
      }
    }
  }
}

private struct RootTabGlyph: View {
  var tab: RootTab
  var filled: Bool
  var color: Color

  private static let size: CGFloat = 21
  private static let stroke = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)

  // Cache Lucide paths so dragging the lens only updates positions and masks.
  private static let glyphs = Dictionary(uniqueKeysWithValues: RootTab.allCases.map { tab in
    let shape = tab.symbol.lucideName.shape
    let bounds = CGRect(x: 0, y: 0, width: size, height: size)
    return (tab, GlyphPaths(outline: shape.path(in: bounds), fill: shape.closedPath(in: bounds), detail: shape.openPath(in: bounds)))
  })

  var body: some View {
    let glyph = Self.glyphs[tab, default: GlyphPaths()]
    ZStack {
      if filled {
        glyph.fill.fill(color, style: FillStyle(eoFill: true))
        glyph.detail.stroke(color, style: Self.stroke)
      } else {
        glyph.outline.stroke(color, style: Self.stroke)
      }
    }
    .frame(width: Self.size, height: Self.size)
    .overlay(alignment: .top) {
      if tab == .home, filled {
        Capsule()
          .fill(MemoraPalette.selection)
          .frame(width: 12, height: 1.4)
          .padding(.top, 7)
      }
    }
    .accessibilityHidden(true)
  }

  private struct GlyphPaths {
    var outline = Path()
    var fill = Path()
    var detail = Path()
  }
}

private struct RootTabGlassSurface: ViewModifier {
  var isOpaque: Bool
  var isLens = false
  var isMenu = false
  var lensTint: Double = 0.55

  func body(content: Content) -> some View {
    if isMenu {
      surface(content, in: .rect(cornerRadius: 28))
    } else {
      surface(content, in: Capsule())
    }
  }

  @ViewBuilder
  private func surface(_ content: Content, in shape: some Shape) -> some View {
    if isOpaque {
      content.background(isLens ? MemoraPalette.selection : MemoraPalette.background, in: shape)
    } else {
      content.glassEffect(isLens ? .regular.tint(MemoraPalette.selection.opacity(lensTint)) : .regular, in: shape)
    }
  }
}

private struct OutsideBar: Shape {
  var bar: CGRect

  func path(in rect: CGRect) -> Path {
    var path = Path(rect)
    path.addRect(bar)
    return path
  }
}

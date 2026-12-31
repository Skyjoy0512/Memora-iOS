import SwiftUI

extension EnvironmentValues {
  /// Set inside a coloured surface; nil on the ordinary page.
  @Entry var memoraInk: MemoraToneInk?
  /// The screen's real light or dark mode. A dark brown surface shows its
  /// contents in dark mode even on a light screen, so tones read this instead.
  @Entry var memoraPageScheme: ColorScheme?
}

/// Quiet text that follows the surface it sits on.
struct MemoraQuietInk: ShapeStyle {
  func resolve(in environment: EnvironmentValues) -> Color {
    environment.memoraInk?.sub ?? MemoraPalette.textSecondary
  }
}

/// A chip, a tile or a secondary button that follows its surface.
struct MemoraChipInk: ShapeStyle {
  func resolve(in environment: EnvironmentValues) -> Color {
    environment.memoraInk?.chip ?? MemoraPalette.selection
  }
}

extension ShapeStyle where Self == MemoraQuietInk {
  static var memoraQuiet: MemoraQuietInk { MemoraQuietInk() }
}

extension ShapeStyle where Self == MemoraChipInk {
  static var memoraChip: MemoraChipInk { MemoraChipInk() }
}

/// Puts content on a tone. Everything inside turns light or dark with the
/// surface, so existing text, icons, drawings and buttons stay readable.
private struct MemoraToneModifier<S: Shape>: ViewModifier {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.memoraPageScheme) private var pageScheme
  var tone: MemoraTone
  var shape: S
  /// Covers continue under the navigation bar and past the pull-down space.
  var topBleed: CGFloat = 0
  var drawsSurface = true

  func body(content: Content) -> some View {
    let page = pageScheme ?? colorScheme
    let ink = tone.ink(isDark: page == .dark, increasedContrast: contrast == .increased)
    content
      .foregroundStyle(ink.text)
      .tint(ink.text)
      .environment(\.memoraInk, ink)
      .environment(\.memoraPageScheme, page)
      .environment(\.colorScheme, ink.hasLightText ? .dark : .light)
      .background {
        if drawsSurface {
          shape
            .fill(ink.surface)
            .padding(.top, -topBleed)
            .allowsHitTesting(false)
        }
      }
  }
}

extension View {
  /// A coloured card. The default corner matches the white cards.
  func memoraTone(_ tone: MemoraTone, radius: CGFloat = MemoraRadius.card) -> some View {
    modifier(MemoraToneModifier(tone: tone, shape: RoundedRectangle(cornerRadius: radius, style: .continuous)))
  }

  /// The top of a folder, a record or a review: full width, under the
  /// navigation bar, with rounded bottom corners.
  func memoraCover(_ tone: MemoraTone) -> some View {
    modifier(MemoraToneModifier(
      tone: tone,
      shape: UnevenRoundedRectangle(bottomLeadingRadius: MemoraRadius.cover,
                                    bottomTrailingRadius: MemoraRadius.cover, style: .continuous),
      topBleed: 1_200
    ))
  }

  /// A whole sheet or screen in one tone. The caller draws the surface with
  /// `MemoraToneFill`, because a sheet background lives outside its content.
  func memoraToneContents(_ tone: MemoraTone) -> some View {
    modifier(MemoraToneModifier(tone: tone, shape: Rectangle(), drawsSurface: false))
  }

  /// Tells whether a cover is still behind the navigation bar. It follows the
  /// distance scrolled, not the cover itself: a lazy list drops the cover once
  /// it is far above the screen, and a dropped view reports nothing, which left
  /// white letters on the light page.
  func memoraTracksCover(height: Binding<CGFloat>, isVisible: Binding<Bool>) -> some View {
    modifier(MemoraCoverTracker(height: height, isVisible: isVisible))
  }

  /// Colours the navigation bar, its buttons and the status bar while a cover
  /// is behind them. Apply it outside every other toolbar modifier.
  func memoraCoverBar(_ tone: MemoraTone?) -> some View {
    modifier(MemoraCoverBarModifier(tone: tone))
  }
}

/// Tracks whether a cover is still under the navigation bar. The scroll
/// offset lives in state rather than inside the geometry closure, because the
/// cover height arrives after the first layout.
private struct MemoraCoverTracker: ViewModifier {
  @Binding var height: CGFloat
  @Binding var isVisible: Bool
  @State private var offset: CGFloat = 0

  func body(content: Content) -> some View {
    content
      .onScrollGeometryChange(for: CGFloat.self) { geometry in
        geometry.contentOffset.y + geometry.contentInsets.top
      } action: { _, value in
        offset = value
        update(value)
      }
      .onChange(of: height) { _, _ in update(offset) }
  }

  private func update(_ current: CGFloat) {
    let visible = height <= 0 || current < height
    if isVisible != visible { isVisible = visible }
  }
}

/// A plain fill of one tone that follows the page's light or dark mode, for
/// swatches and for backgrounds that sit outside their content.
struct MemoraToneFill: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.memoraPageScheme) private var pageScheme
  var tone: MemoraTone

  var body: some View {
    tone.ink(isDark: (pageScheme ?? colorScheme) == .dark).surface
  }
}

private struct MemoraCoverBarModifier: ViewModifier {
  @Environment(\.colorScheme) private var colorScheme
  var tone: MemoraTone?

  func body(content: Content) -> some View {
    let ink = tone?.ink(isDark: colorScheme == .dark)
    // Keep one view identity while the bar switches, so the page below is
    // never rebuilt and sent back to the top mid-scroll.
    return content
      .toolbarBackground(MemoraPalette.background, for: .navigationBar)
      // The cover itself runs under the navigation bar, so an opaque bar
      // would paint its colour before the zoom has expanded the surface.
      .toolbarBackgroundVisibility(ink == nil ? .visible : .hidden, for: .navigationBar)
      .toolbarColorScheme(ink.map { $0.hasLightText ? .dark : .light } ?? colorScheme, for: .navigationBar)
  }
}

/// The bar of screens that draw their own top controls. It takes the cover's
/// colour while the cover is behind it and the page colour afterwards.
struct MemoraHandBarSurface: ViewModifier {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var contrast
  var tone: MemoraTone?

  func body(content: Content) -> some View {
    let ink = tone?.ink(isDark: colorScheme == .dark, increasedContrast: contrast == .increased)
    content
      .environment(\.memoraInk, ink)
      .environment(\.memoraPageScheme, ink == nil ? nil : colorScheme)
      .environment(\.colorScheme, ink.map { $0.hasLightText ? ColorScheme.dark : ColorScheme.light } ?? colorScheme)
      .background {
        if let ink {
          ink.surface.ignoresSafeArea(edges: .top)
        } else {
          MemoraHeaderCover()
        }
      }
  }
}

/// The small coloured square and the folder name in a metadata line.
struct MemoraFolderLabel: View {
  var name: String
  var tone: MemoraTone

  var body: some View {
    HStack(spacing: MemoraSpacing.xs) {
      MemoraToneDot(tone: tone)
      Text(name)
        .lineLimit(1)
    }
    .font(MemoraTypography.metadata)
    .foregroundStyle(.memoraQuiet)
    .accessibilityElement(children: .combine)
  }
}

struct MemoraToneDot: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.memoraPageScheme) private var pageScheme
  @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 9
  var tone: MemoraTone

  var body: some View {
    RoundedRectangle(cornerRadius: size / 3, style: .continuous)
      .fill(tone.ink(isDark: (pageScheme ?? colorScheme) == .dark).mark)
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}

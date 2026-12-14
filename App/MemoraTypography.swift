import SwiftUI

/// Roles scale with the system; the point sizes documented in DESIGN are defaults.
enum MemoraTypography {
  static let display: Font = .largeTitle.weight(.semibold)
  static let screenTitle: Font = .title.weight(.semibold)
  static let sectionHeading: Font = .title3.weight(.semibold)
  static let body: Font = .body
  static let readingBody: Font = .body
  /// Editorial reading only: journal headings and prose. Functional surfaces
  /// (Ask AI, minutes, controls) stay on the system sans above.
  static let editorialTitle: Font = .system(.title2, design: .serif)
  static let editorialBody: Font = .system(.body, design: .serif)
  static let editorialLineSpacing: CGFloat = 8
  static let secondary: Font = .subheadline
  static let caption: Font = .caption
  static let metadata: Font = .footnote
  static let readingLineSpacing: CGFloat = 6
  static let paragraphSpacing = MemoraSpacing.lg
  static let listIndent = MemoraSpacing.xl

  /// The text style whose scaling curve matches a size. A caption should not
  /// grow like body text, and a 20 pt label should not stay caption-sized.
  static func scaledStyle(for size: CGFloat) -> Font.TextStyle {
    switch size {
    case ..<12: .caption2
    case ..<14: .caption
    case ..<16: .footnote
    case ..<18: .body
    case ..<22: .title3
    default: .title2
    }
  }

  static func heading(_ level: Int) -> Font {
    switch level {
    case 1: .title2.weight(.semibold)
    case 2: sectionHeading
    default: .headline
    }
  }
}

/// A precise point size that still follows the person's text size. The default
/// size matches the design; `@ScaledMetric` supplies the scaled value.
private struct MemoraScaledSystemFont: ViewModifier {
  @ScaledMetric private var size: CGFloat
  var weight: Font.Weight

  init(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight) {
    _size = ScaledMetric(wrappedValue: size, relativeTo: style)
    self.weight = weight
  }

  func body(content: Content) -> some View {
    content.font(.system(size: size, weight: weight))
  }
}

extension View {
  /// Use for a design-specified size that is not one of the text-style tokens.
  /// Prefer `MemoraTypography` roles; this keeps an exact design size while
  /// still scaling with Dynamic Type.
  func memoraFont(_ size: CGFloat, relativeTo style: Font.TextStyle? = nil,
                  weight: Font.Weight = .regular) -> some View {
    modifier(MemoraScaledSystemFont(size: size,
                                    relativeTo: style ?? MemoraTypography.scaledStyle(for: size),
                                    weight: weight))
  }
}

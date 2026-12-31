import SwiftUI

/// Roles scale with the system; the point sizes documented in DESIGN are defaults.
/// Everything uses the native system face (SF + Hiragino Sans). The pen belongs
/// to the mark, the icons and the drawings; letters stay quiet. Hierarchy comes
/// from weight, colour and the space around a heading, not from more sizes.
enum MemoraTypography {
  static let display: Font = .largeTitle.weight(.semibold).leading(.tight)
  static let screenTitle: Font = .title.weight(.semibold).leading(.tight)
  static let sectionHeading: Font = .title3.weight(.semibold)
  static let rowTitle: Font = .headline
  static let noteTitle: Font = .title2.weight(.regular)
  static let body: Font = .body
  static let readingBody: Font = .body
  static var editorialTitle: Font { heading(1) }
  static var editorialBody: Font { readingBody }
  static let editorialLineSpacing: CGFloat = 8
  static let secondary: Font = .subheadline
  static let caption: Font = .caption
  static let metadata: Font = .footnote
  /// Who, when and until when. People act on these, so they are never smaller
  /// than 15 pt; counts and origins stay in `metadata`.
  static let fact: Font = .subheadline
  static let readingLineSpacing: CGFloat = 6
  static let paragraphSpacing = MemoraSpacing.lg
  /// A heading sits close to the text it introduces and away from the text
  /// before it, so the pair reads as one group.
  static let headingSpaceAbove: CGFloat = 22
  static let headingSpaceBelow: CGFloat = 6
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
    case 1: .title2.weight(.semibold).leading(.tight)
    case 2: sectionHeading
    default: rowTitle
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

  /// The one title under a drawing: empty, setup, waiting and finished screens.
  func memoraDrawingTitle() -> some View {
    modifier(MemoraScaledSystemFont(size: 24, relativeTo: .title2, weight: .semibold))
  }

  /// The calm, large title on a coloured surface: a cover, a card, a sheet.
  func memoraCalmTitle(_ size: CGFloat = 28) -> some View {
    modifier(MemoraScaledSystemFont(size: size, relativeTo: size < 26 ? .title2 : .largeTitle, weight: .medium))
      .kerning(-0.3)
  }

  /// The recording timer follows the mock's larger size and scales with the
  /// large-title curve, as the renewal typography rules allow for this screen.
  func memoraRecordingTime(_ size: CGFloat, weight: Font.Weight = .regular) -> some View {
    modifier(MemoraScaledSystemFont(size: size, relativeTo: .largeTitle, weight: weight))
  }

  /// Lettering inside a summary's pictures and on the cover of a note.
  func summaryType(_ size: SummaryType, weight: Font.Weight = .regular) -> some View {
    modifier(MemoraScaledSystemFont(size: size.rawValue,
                                    relativeTo: MemoraTypography.scaledStyle(for: size.rawValue), weight: weight))
  }
}

/// Sizes inside a picture. They still follow the person's text size.
enum SummaryType: CGFloat {
  case tiny = 11, small = 13, label = 15, strong = 18, answer = 22, sentence = 27, figure = 40, number = 56, giant = 80
}

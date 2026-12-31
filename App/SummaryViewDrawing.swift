import SwiftUI

/// Draws one checked picture of a summary. The same drawing sits on a cover
/// (`isCompact`), in the text and on the page that follows a subject.
struct SummaryViewDrawing: View {
  @Environment(\.memoraInk) private var coverInk
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraEntranceClock) private var clock
  var view: SummaryView
  var tone: MemoraTone
  var isCompact = false
  /// A page or a picture made for sharing is drawn once, already finished.
  var isStill = false
  @State private var isShown = false

  var body: some View {
    let ink = coverInk.map(SummaryViewInk.cover) ?? SummaryViewInk.page(tone, isDark: colorScheme == .dark)
    Group {
      if typeSize.isAccessibilitySize {
        words(ink)
      } else {
        picture(ink)
      }
    }
    .environment(\.summaryViewIsShown, isShown || isStill)
    .onAppear {
      guard !isShown else { return }
      // Reached by scrolling, a picture is simply there.
      let isOpening = clock?.isOpening ?? true
      var transaction = Transaction()
      transaction.disablesAnimations = !isOpening || reduceMotion
      withTransaction(transaction) { isShown = true }
    }
  }

  /// Very large text cannot share a line with boxes, so it reads as text.
  private func words(_ ink: SummaryViewInk) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      ForEach(Array(SummaryViewText.lines(view).enumerated()), id: \.offset) { _, line in
        // One step to a line, so a date is never cut in the middle.
        Text(line.replacingOccurrences(of: " → ", with: " →\n"))
          .font(MemoraTypography.readingBody)
          .foregroundStyle(ink.text)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder
  private func picture(_ ink: SummaryViewInk) -> some View {
    switch view.kind {
    case .dateMoved, .picked, .stillOpen, .countChanged, .split, .stopped, .returned, .personChanged:
      SummaryChangeDrawing(view: view, ink: ink, isCompact: isCompact)
    case .trend, .breakdown, .outOf, .range, .bigNumber, .remaining, .plannedActual, .timeBars:
      SummaryNumberDrawing(view: view, ink: ink, isCompact: isCompact)
    case .roles, .shares, .wishes, .forAgainst, .peopleDay:
      SummaryPeopleDrawing(view: view, ink: ink)
    case .comparison, .beforeAfter, .prosCons, .ingredients, .dayFlow, .monthDates, .steps, .checkedSpots,
         .documents, .makes, .causeChain, .priority, .flashcards, .quote:
      SummaryListDrawing(view: view, ink: ink)
    }
  }
}

extension SummaryView.Item {
  /// "5人", or the words when there is no figure.
  var amount: String? { number.map { SummaryViewValidator.figure($0) + (unit ?? "") } }
  /// The thing itself, for a kind that names it in `label` or in `value`.
  var name: String { value ?? label ?? amount ?? "" }
  var labelFirst: String { label ?? value ?? amount ?? "" }
}

extension SummaryView {
  /// Items under the same `group`, in the order they were said.
  var groups: [(name: String, items: [Item])] {
    var order: [String] = []
    for item in items where !order.contains(item.group ?? "") { order.append(item.group ?? "") }
    return order.map { name in (name, items.filter { ($0.group ?? "") == name }) }
  }
}

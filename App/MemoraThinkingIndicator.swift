import SwiftUI

/// The Ask AI thinking mark: the pen writes the mark, then the line runs out.
/// The debug comparison keeps the motion names; production thinking uses the
/// same drawing through `ConversationStatusLine`.
struct MemoraThinkingIndicator: View {
  enum Motion: String, CaseIterable, Identifiable {
    case still
    case pulse

    var id: Self { self }

    static var animatedCases: [Self] { [.pulse] }

    var title: String {
      switch self {
      case .still: "静止"
      case .pulse: "線が走る"
      }
    }

    var detail: String {
      switch self {
      case .still: "マークを書いたまま止めます。"
      case .pulse: "線が端からほどけ、また書かれます。"
      }
    }
  }

  var motion: Motion = .still
  var width: CGFloat = 32
  var isAnimating = true

  var body: some View {
    MemoraWritingMark(width: width, isAnimating: isAnimating && motion == .pulse)
      .accessibilityHidden(true)
  }
}

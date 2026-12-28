import SwiftUI

struct ConversationStatusLine: View {
  var label: String
  var since: Date?
  var isWaiting = false
  var animatesWritingMark = true
  @Environment(\.memoraAuroraActive) private var auroraActive

  var body: some View {
    HStack(spacing: MemoraSpacing.sm) {
      MemoraWritingMark(width: MemoraBrandTokens.inlineSymbolWidth,
                        isAnimating: animatesWritingMark && !isWaiting)
      Text(label)
        .foregroundStyle(memoraAuroraSecondary(auroraActive))
      if let since { ElapsedText(since: since).monospacedDigit().foregroundStyle(memoraAuroraSecondary(auroraActive)).accessibilityHidden(true) }
    }
    .font(MemoraTypography.metadata.weight(.medium))
    .padding(.vertical, MemoraSpacing.xs)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(label))
    .accessibilityIdentifier("ai.waitingStatus")
    .task(id: label) { AccessibilityNotification.Announcement(label).post() }
  }
}

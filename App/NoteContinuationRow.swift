import SwiftUI

/// Where this note comes from: a way to the earlier ones, or one question when
/// it only might belong to them.
struct NoteContinuationRow: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meetingID: UUID
  @State private var earlierCount = 0
  @State private var latest: Meeting?
  @State private var question: Meeting?

  var body: some View {
    // A real container, not a transparent Group: the task that finds the
    // earlier note must exist before either branch has content.
    VStack(alignment: .leading, spacing: 0) {
      if let latest {
        Button {
          InteractionFeedback.shared.send(.tap)
          model.push(.noteThread(meetingID))
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text("これまで")
                .font(MemoraTypography.secondary.weight(.semibold))
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("前は\(MinutesDateFormat.shortDate(latest.createdAt)) · 全部で\(earlierCount + 1)回")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            Spacer(minLength: MemoraSpacing.sm)
            MemoraDisclosureArrow()
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: MemoraSpacing.rowMinHeight)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityIdentifier("note.thread.open")
      } else if let question {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text("\(MinutesDateFormat.shortDate(question.createdAt))の「\(question.displayTitle)」の続きですか？")
            .font(MemoraTypography.secondary.weight(.medium))
            .foregroundStyle(MemoraPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
          HStack(spacing: MemoraSpacing.sm) {
            Button("続き") { answer(question, isSame: true) }
              .buttonStyle(MemoraButtonStyle(height: 44, fillsWidth: true))
            Button("ちがう") { answer(question, isSame: false) }
              .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44, fillsWidth: true))
          }
        }
        .padding(MemoraSpacing.lg)
        .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .accessibilityIdentifier("note.thread.question")
      }
    }
    // With nothing to show, the row gives back the gap the page puts around it.
    .padding(.top, latest == nil && question == nil ? -MemoraSpacing.xxl : 0)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: question?.id)
    // Comparing every note is too much work to repeat while scrolling.
    .task(id: model.meeting(id: meetingID).map { [$0.id, $0.continuesMeetingID, $0.activeSummaryVersionID] }) { refresh() }
  }

  private func refresh() {
    guard let record = model.meeting(id: meetingID) else { return }
    let earlier = model.earlierRecords(of: record)
    earlierCount = earlier.count
    latest = earlier.first
    question = earlier.isEmpty ? model.continuationToAsk(for: meetingID) : nil
  }

  private func answer(_ earlier: Meeting, isSame: Bool) {
    let saved = model.answerContinuation(of: meetingID, from: earlier.id, isSame: isSame)
    InteractionFeedback.shared.send(saved ? .selection : .error)
    if saved { refresh() }
  }
}

import SwiftUI

/// 「これは終わりましたか？」: earlier homework that this meeting spoke about.
/// The words that made it ask are shown, and only an answer changes a task.
struct TaskFollowUpSection: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meetingID: UUID
  @Binding var followUps: [TaskFollowUp]

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text("これは終わりましたか？")
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        Text("この会議で話に出た、前からのタスクです")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .fixedSize(horizontal: false, vertical: true)
      ForEach(followUps) { followUp in
        card(followUp)
          .transition(.opacity)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: followUps)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("meeting.followUps")
  }

  private func card(_ followUp: TaskFollowUp) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(followUp.title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text("\(followUp.speaker)「\(followUp.quote)」 \(MinutesDateFormat.clock(followUp.time))")
          .font(MemoraTypography.fact)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .fixedSize(horizontal: false, vertical: true)
      HStack(spacing: MemoraSpacing.sm) {
        Button { answer(followUp, isDone: true) } label: { Text("終わった").frame(maxWidth: .infinity) }
          .buttonStyle(MemoraButtonStyle(emphasis: followUp.soundsDone ? .primary : .secondary, height: 44))
        Button { answer(followUp, isDone: false) } label: { Text("まだ").frame(maxWidth: .infinity) }
          .buttonStyle(MemoraButtonStyle(emphasis: followUp.soundsDone ? .secondary : .primary, height: 44))
      }
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraCard()
  }

  private func answer(_ followUp: TaskFollowUp, isDone: Bool) {
    InteractionFeedback.shared.send(isDone ? .success : .tap)
    model.answerTaskFollowUp(followUp, in: meetingID, isDone: isDone)
    followUps.removeAll { $0.id == followUp.id }
  }
}

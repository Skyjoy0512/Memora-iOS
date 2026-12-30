import SwiftUI

/// One piece of homework nobody clearly took on: what was said, why the app
/// did not decide, and three ways to answer. No answer is chosen beforehand.
struct TaskOwnerQuestion: View {
  @Environment(MemoraModel.self) private var model
  var task: MemoraTask
  /// Off under the task's own row, where the title is already read.
  var showsTitle = true
  var player: AudioPlayerService?
  @State private var stopTask: Task<Void, Never>?

  var body: some View {
    let meeting = task.meetingID.flatMap { model.meeting(id: $0) }
    let segment = task.trail?.segmentID.flatMap { id in meeting?.transcript.first { $0.id == id } }
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      HStack(alignment: .center, spacing: MemoraSpacing.md) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          if showsTitle {
            Text(task.title)
              .font(MemoraTypography.rowTitle)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
          if let segment {
            Text("「\(TranscriptReadability.cleaned(segment.text))」")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineLimit(4)
          }
          Text(note(meeting: meeting, segment: segment))
            .font(MemoraTypography.metadata)
            .foregroundStyle(.memoraQuiet)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        if let player, let segment, let input = meeting?.audioPlaybackInput {
          playButton(player, segment: segment, input: input)
        }
      }
      FlowLayout(spacing: MemoraSpacing.sm, lineSpacing: MemoraSpacing.sm) {
        choice("自分") {
          guard model.confirmTaskOwner(task.id, isMine: true) else { return false }
          if let id = task.meetingID { model.prepareTaskDrafts(meetingID: id) }
          return true
        }
        ForEach(names(in: meeting), id: \.self) { name in
          choice(name) { model.confirmTaskOwner(task.id, isMine: false, name: name) }
        }
        choice("だれでもない") { model.confirmTaskOwner(task.id, isMine: false) }
      }
    }
    .onDisappear { stopTask?.cancel() }
  }

  private func choice(_ title: String, answer: @escaping () -> Bool) -> some View {
    Button(title) {
      InteractionFeedback.shared.send(answer() ? .selection : .error)
    }
    .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44))
    .accessibilityLabel("\(task.title)は、\(title)")
  }

  private func playButton(_ player: AudioPlayerService, segment: TranscriptSegment, input: AudioPlaybackInput) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      stopTask?.cancel()
      player.load(input: input, title: task.title)
      player.seek(to: max(0, segment.timestamp - 1))
      player.play()
      // Long enough to hear the answer that may follow.
      let length = max(2, (segment.endTime ?? segment.timestamp + 6) - segment.timestamp) + 7
      stopTask = Task { @MainActor in
        try? await Task.sleep(for: .seconds(length))
        if !Task.isCancelled { player.pause() }
      }
    } label: {
      Image(icon: .playFill, size: 18)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .background(.memoraChip, in: Circle())
    }
    .buttonStyle(.plain)
    .disabled(model.isRecording)
    .accessibilityLabel("この発言を聞く")
  }

  private func note(meeting: Meeting?, segment: TranscriptSegment?) -> String {
    var parts = [TaskIntake.Reason(rawValue: task.trail?.reason ?? "")?.question ?? "だれの宿題か分からない"]
    if let meeting { parts.append([meeting.displayTitle, segment.map { MemoraFormat.duration($0.timestamp) }].compactMap(\.self).joined(separator: " ")) }
    return parts.joined(separator: " · ")
  }

  /// Only people the record really names.
  private func names(in meeting: Meeting?) -> [String] {
    guard let meeting else { return [] }
    let mine = Set((model.ownerNames + ["自分"]).map(TaskIntake.bare))
    var seen = mine
    let spoken = meeting.transcript.filter(\.speakerIsCertain).map(\.speaker)
    return (model.participants(in: meeting.id).map(\.name) + spoken)
      .filter { !TaskIntake.bare($0).isEmpty && seen.insert(TaskIntake.bare($0)).inserted }
      .prefix(4).map(\.self)
  }
}

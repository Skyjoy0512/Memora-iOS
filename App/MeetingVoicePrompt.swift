import SwiftUI

/// Under the person's own homework: voices that still have no name, or, once,
/// whether to tell voices apart at all. Nothing shows when neither helps.
struct MeetingVoicePrompt: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meetingID: UUID
  @State private var isNaming = false
  @State private var isPreparing = false
  @State private var declinedSplit = SpeakerNamingPreferences.declinedSplit
  @State private var progress = 0.0
  @State private var errorMessage: String?
  @State private var work: Task<Void, Never>?

  var body: some View {
    let meeting = model.meeting(id: meetingID)
    let voices = SpeakerVoice.inRecord(meeting?.transcript ?? [])
    let unnamed = voices.filter { $0.name == nil }.count
    Group {
      if isPreparing || model.speakerAnalysisIDs.contains(meetingID) {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Text(isPreparing ? "声を分ける準備をしています" : "声を分けています")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
          if isPreparing { MemoraJarProgress(value: progress, label: "モデルの取得") }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      } else if unnamed > 0 {
        Button {
          InteractionFeedback.shared.send(.tap)
          isNaming = true
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Text("声に名前を付ける")
              .font(MemoraTypography.secondary.weight(.medium))
            Spacer(minLength: MemoraSpacing.sm)
            Text("\(unnamed)人")
              .font(MemoraTypography.metadata)
              .foregroundStyle(.memoraQuiet)
            MemoraDisclosureArrow()
          }
          .foregroundStyle(MemoraPalette.textPrimary)
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: MemoraSpacing.rowMinHeight)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityIdentifier("meeting.voices.name")
      } else if offersSplit(meeting, voices: voices) {
        offer
      }
    }
    .animation(reduceMotion ? nil : MemoraMotion.control, value: unnamed)
    .sheet(isPresented: $isNaming) { SpeakerNamingSheet(meetingID: meetingID) }
    .task(id: unnamed) {
      // Shown by itself once per record, after the page has settled.
      guard unnamed >= 2, !SpeakerNamingPreferences.wasOffered(meetingID), !model.isRecording else { return }
      try? await Task.sleep(for: .milliseconds(900))
      guard !Task.isCancelled, !model.speakerAnalysisIDs.contains(meetingID) else { return }
      SpeakerNamingPreferences.markOffered(meetingID)
      isNaming = true
    }
    .onDisappear { work?.cancel() }
  }

  /// Only where not knowing the voice left homework undecided.
  private func offersSplit(_ meeting: Meeting?, voices: [SpeakerVoice]) -> Bool {
    guard let meeting, voices.isEmpty, !declinedSplit, !model.isRecording, meeting.hasPlaybackAudio,
          meeting.transcript.contains(where: { $0.endTime != nil }) else { return false }
    return model.tasksToConfirm(in: meetingID).contains { $0.trail?.reason == TaskIntake.Reason.voiceUnknown.rawValue }
  }

  private var offer: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text("だれの声かで分けますか？")
          .font(MemoraTypography.rowTitle)
        Text(SpeakerModelAssets.isInstalled
          ? "自分の宿題だけを選べるようになります。このiPhoneの中で分けます。"
          : "自分の宿題だけを選べるようになります。最初に22MBを受け取り、このiPhoneの中で分けます。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
        if let errorMessage {
          Text(errorMessage).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.danger)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      HStack(spacing: MemoraSpacing.sm) {
        Button("分ける") { split() }
          .buttonStyle(MemoraButtonStyle(height: 44))
        Button("いらない") {
          SpeakerNamingPreferences.declinedSplit = true
          declinedSplit = true
          InteractionFeedback.shared.send(.tap)
        }
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44))
      }
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraTone(.suna)
  }

  private func split() {
    guard work == nil else { return }
    errorMessage = nil
    InteractionFeedback.shared.send(.tap)
    work = Task {
      defer { work = nil; isPreparing = false }
      do {
        if !SpeakerModelAssets.isInstalled {
          isPreparing = true
          try await SpeakerModelAssets.shared.install { completed, total in
            await MainActor.run { progress = total > 0 ? Double(completed) / Double(total) : 0 }
          }
          isPreparing = false
        }
        model.automaticallyAnalyzesSpeakers = true
        await model.analyzeSpeakers(meetingID)
      } catch is CancellationError {
      } catch {
        errorMessage = "受け取れませんでした。通信できる所で、もう一度お試しください。"
      }
    }
  }
}

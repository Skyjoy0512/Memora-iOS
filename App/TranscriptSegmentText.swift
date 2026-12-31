import SwiftUI
import UIKit

/// One transcript line whose body can be corrected in place. The face and the
/// speaker/time line sit above the quote, and only the line being played gets
/// a surface behind it. A quoted line is marked in the text instead.
struct TranscriptSegmentText: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  var meetingID: UUID
  var segment: TranscriptSegment
  var showsSpeaker: Bool
  var showsTime = true
  /// Highlighted only while the recording is playing this line.
  var isActive = false
  /// Opened from a quote or source reference; the body is marked once.
  var isQuoted = false
  /// All speaker names in this record, so anonymous faces stay distinct.
  var speakerNames: [String] = []
  /// Set when the line's time can be played from.
  var onSeek: ((TimeInterval) -> Void)?
  var onEditSpeaker: (() -> Void)?
  var renamePulse: SpeakerRenamePulse?
  /// Called when an edit replaced exactly one word.
  var onWordChange: ((TranscriptWordChange) -> Void)?
  var onVisible: (() -> Void)?
  var onHidden: (() -> Void)?
  /// The playing record, so the active line's surface follows the audio position.
  var playbackPlayer: AudioPlayerService?
  /// Where this line's speech ends on the recording timeline.
  var playbackEnd: TimeInterval?

  @State private var isOnScreen = true
  @State private var displayedSpeaker = ""
  @State private var nameAngle: Double = 0
  @State private var renameTask: Task<Void, Never>?

  var body: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm))
    HStack(alignment: .top, spacing: MemoraSpacing.sm) {
      if showsSpeaker {
        speakerFace
      }
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        if showsSpeaker || showsTime {
          layout {
            if showsSpeaker { speakerSlot }
            if showsTime { timeSlot }
          }
        }

        InlineMarkdownEditor(
          text: segment.text,
          placeholder: "タップして入力",
          font: MemoraTypography.readingBody,
          minHeight: 44,
          draftKey: "meeting.\(meetingID).transcript.\(segment.id)",
          allowsStructure: false,
          displayText: TranscriptReadability.cleaned(segment.text),
          onCommit: { text in
            let change = TranscriptWordChange.between(segment.text, text, segmentID: segment.id)
            let stored = await model.updateTranscriptSegment(meetingID: meetingID, segmentID: segment.id, text: text)
            if stored, let change { onWordChange?(change) }
            return stored
          }
        )
        .memoraMarked(isQuoted)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, MemoraSpacing.md)
    .padding(.vertical, MemoraSpacing.md)
    .background {
      if isActive, let playbackPlayer, let playbackEnd, playbackEnd > segment.timestamp {
        TranscriptSegmentPlaybackFill(player: playbackPlayer, start: segment.timestamp,
          end: playbackEnd, reduceMotion: reduceMotion)
          .foregroundStyle(MemoraPalette.selection)
          .clipShape(RoundedRectangle(cornerRadius: MinutesLayout.selectionCardRadius, style: .continuous))
      } else if isActive {
        RoundedRectangle(cornerRadius: MinutesLayout.selectionCardRadius, style: .continuous)
          .fill(MemoraPalette.selection)
      }
    }
    .padding(.horizontal, -MemoraSpacing.md)
    .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: isActive)
    .onAppear {
      displayedSpeaker = segment.speaker
      if isOnScreen { onVisible?() }
    }
    .onChange(of: segment.speaker) { _, newValue in
      if renameTask == nil { displayedSpeaker = newValue }
    }
    .onChange(of: renamePulse) { _, pulse in
      handleRenamePulse(pulse)
    }
    .onScrollVisibilityChange(threshold: 0.05) { visible in
      guard isOnScreen != visible else { return }
      isOnScreen = visible
      if visible { onVisible?() } else { onHidden?() }
    }
  }

  private var speakerFace: some View {
    let person = MeetingSpeakerLookup.person(
      for: segment.speaker,
      speakerID: segment.speakerID,
      in: model.people
    )
    return Group {
      if let photoData = person?.photoData, let image = UIImage(data: photoData) {
        Image(uiImage: image)
          .resizable()
          .scaledToFill()
          .frame(width: MinutesLayout.segmentFace, height: MinutesLayout.segmentFace)
          .clipShape(Circle())
      } else {
        MemoraFaceView(
          face: MemoraFaceBook.shared.face(for: segment.speaker, among: speakerNames),
          size: MinutesLayout.segmentFace,
          isSpeaking: isActive
        )
      }
    }
    .frame(width: MinutesLayout.segmentFace, height: MinutesLayout.segmentFace)
    .scaleEffect(isActive ? 1.08 : 1)
    .animation(reduceMotion ? nil : .interpolatingSpring(stiffness: 190, damping: 14), value: isActive)
    .padding(.top, MemoraSpacing.xs)
    .accessibilityHidden(true)
  }

  private func handleRenamePulse(_ pulse: SpeakerRenamePulse?) {
    guard let pulse else { return }
    let sameSpeaker: Bool = {
      if let oldID = pulse.speakerID, let newID = segment.speakerID { return oldID == newID }
      return segment.speaker == pulse.newName || segment.speaker == pulse.oldName
    }()
    guard sameSpeaker else { return }
    renameTask?.cancel()
    guard let delay = pulse.delays[segment.id], !reduceMotion else {
      displayedSpeaker = segment.speaker
      nameAngle = 0
      return
    }
    displayedSpeaker = pulse.oldName
    nameAngle = 0
    renameTask = Task { @MainActor in
      try? await Task.sleep(for: .seconds(delay + 0.02))
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : .easeIn(duration: 0.15)) {
        nameAngle = 90
      }
      try? await Task.sleep(for: .seconds(0.15))
      guard !Task.isCancelled else { return }
      var transaction = Transaction(animation: nil)
      transaction.disablesAnimations = true
      withTransaction(transaction) {
        displayedSpeaker = segment.speaker
        nameAngle = -90
      }
      withAnimation(reduceMotion ? nil : .easeOut(duration: 0.26)) {
        nameAngle = 0
      }
      try? await Task.sleep(for: .seconds(0.26))
      if !Task.isCancelled { renameTask = nil }
    }
  }

  /// The time is tappable only when the recording can actually play from it.
  /// Keep the 44 pt target while placing it beside the speaker label.
  @ViewBuilder
  private var timeSlot: some View {
    if let onSeek {
      Button {
        InteractionFeedback.shared.send(.tap)
        onSeek(segment.timestamp)
      } label: {
        timeText
          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(MinutesDateFormat.clock(segment.timestamp)) から再生")
    } else {
      timeText
        .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
    }
  }

  private var timeText: some View {
    Text(MinutesDateFormat.clock(segment.timestamp))
      .font(MemoraTypography.metadata.monospacedDigit().weight(isActive ? .bold : .regular))
      .foregroundStyle(isActive ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
      .lineLimit(1)
      .fixedSize(horizontal: true, vertical: false)
  }

  @ViewBuilder
  private var speakerSlot: some View {
    if let onEditSpeaker {
      Button(action: onEditSpeaker) {
        speakerLabel
          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint("話者名を編集します")
    } else {
      speakerLabel
        .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
    }
  }

  private var speakerLabel: some View {
    HStack(spacing: MemoraSpacing.xs) {
      Text(displayedSpeaker)
        .font(MemoraTypography.secondary.weight(.semibold))
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)
      if !segment.speakerIsCertain {
        Image(icon: .questionmark, size: MemoraIconMetrics.accessory)
          .accessibilityHidden(true)
      }
    }
    .foregroundStyle(MemoraPalette.textPrimary)
    .rotation3DEffect(.degrees(nameAngle), axis: (x: 1, y: 0, z: 0), perspective: 0.2)
  }
}

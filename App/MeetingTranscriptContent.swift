import SwiftUI

struct MeetingTranscriptContent: View {
  @Environment(MemoraModel.self) private var model
  var meeting: Meeting
  /// The recording's playback, when there is one to follow.
  var player: AudioPlayerService?
  /// A line to highlight even when nothing is playing, e.g. an AI source time.
  var focusedSegmentID: UUID?
  @State private var wordChange: TranscriptWordChange?
  @State private var editingSpeakerSegment: TranscriptSegment?
  /// The line being played. Kept here and set by `ActiveSegmentTracker`, so
  /// the list redraws when playback moves to another line, not on every tick.
  @State private var activeSegmentID: UUID?
  @State private var activeIndexCache = TranscriptActiveSegmentIndexCache()
  /// Computed only when the transcript changes, never on every redraw.
  @State private var talkLanes: [MemoraTalkLane] = []
  @State private var visibleSegmentIDs: Set<UUID> = []
  @State private var renamePulse: SpeakerRenamePulse?
  @State private var pendingRename: PendingSpeakerRename?

  private struct PendingSpeakerRename {
    var oldName: String
    var newName: String
    var speakerID: String?
  }

  var body: some View {
    // Each of these scans the transcript. Read once here rather than per line,
    // which made a long transcript quadratic on every playback tick.
    let showsSpeaker = !meeting.transcript.isEmpty
    let playbackPlayer = meeting.hasPlaybackAudio ? player : nil
    let hasTimeline = self.hasTimeline
    let seekAction = playbackPlayer == nil ? nil : (hasTimeline ? self.seekAction : nil)
    let isPlaying = playbackPlayer?.isPlaying ?? false
    let activeIndex = activeIndexCache.index(
      for: meeting.transcript,
      isEnabled: hasTimeline && playbackPlayer != nil
    )
    let speakerNames = orderedSpeakerNames
    let isAnalyzing = model.speakerAnalysisIDs.contains(meeting.id)
    let segmentEnds = playbackEnds(for: meeting)

    VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
      if isAnalyzing {
        VStack(spacing: MemoraSpacing.sm) {
          MemoraVoicesApart()
          if let message = model.speakerAnalysisMessages[meeting.id] {
            Text(message).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .frame(maxWidth: .infinity)
        .memoraEnter()
      } else if let message = model.speakerAnalysisMessages[meeting.id] {
        Text(message).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
      }

      if !talkLanes.isEmpty {
        MemoraTalkMap(
          lanes: talkLanes,
          duration: meeting.duration,
          player: playbackPlayer,
          onSeek: seekAction,
          tone: meeting.spaceID == nil ? nil : model.tone(for: meeting)
        ) { speaker in
          let person = MeetingSpeakerLookup.person(
            for: speaker,
            speakerID: meeting.transcript.first { $0.speaker == speaker }?.speakerID,
            in: model.people
          )
          MeetingSpeakerFace(
            name: speaker,
            among: speakerNames,
            size: MinutesLayout.mapFace,
            photoData: person?.photoData
          )
        }
        .memoraEnter()
      }

      if meeting.transcript.isEmpty {
        switch meeting.status {
        case .waitingForTranscription:
          NoteWaitingStateView(
            drawing: "stt-ready",
            title: "文字起こし前",
            message: "だれが何を話したか、読めるようにします",
            primaryTitle: "文字起こしする",
            primaryAction: { model.startTranscription(meeting.id) }
          )
          .padding(.top, MemoraSpacing.xl)
        case .importing, .transcribing:
          if let progress = model.transcriptionProgress[meeting.id], progress.heard > 0 {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
              TranscriptionProgressBar(progress: progress)
              TranscriptionProgressLines(progress: progress)
            }
          } else {
            ProcessingOverview(meeting: meeting)
          }
        case .failed(let message):
          FailureOverview(message: message, retry: { model.retryProcessing(meeting.id) },
            showsRecordingRemains: meeting.hasAudioFiles || meeting.hasPlaybackAudio,
            hasAudio: meeting.hasPlaybackAudio, isPlaying: playbackPlayer?.isPlaying ?? false,
            onPlayAudio: meeting.hasPlaybackAudio && player != nil ? { player?.toggle() } : nil)
        default:
          MemoraEmptyState(illustration: .tape, title: "文字起こしはありません")
        }
      } else {
        LazyVStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          ForEach(meeting.transcript) { segment in
            TranscriptSegmentText(
              meetingID: meeting.id,
              segment: segment,
              showsSpeaker: showsSpeaker,
              showsTime: meeting.audioURL != nil || meeting.duration > 0,
              isActive: isPlaying && segment.id == activeSegmentID,
              isQuoted: segment.id == focusedSegmentID,
              speakerNames: speakerNames,
              onSeek: seekAction,
              onEditSpeaker: showsSpeaker
                ? { editingSpeakerSegment = segment }
                : nil,
              renamePulse: renamePulse,
              onWordChange: { if $0.isWorthAsking(in: meeting.transcript) { wordChange = $0 } },
              onVisible: { visibleSegmentIDs.insert(segment.id) },
              onHidden: { visibleSegmentIDs.remove(segment.id) },
              playbackPlayer: playbackPlayer,
              playbackEnd: playbackPlayer == nil ? nil : segmentEnds[segment.id]
            )
            .id(segment.id)
          }
        }
        .memoraEnter()
      }
    }
    .background {
      if hasTimeline, let playbackPlayer {
        ActiveSegmentTracker(
          player: playbackPlayer,
          index: activeIndex,
          activeSegmentID: $activeSegmentID
        )
      }
    }
    .task(id: meeting.transcript) {
      talkLanes = MemoraTalkLane.lanes(for: meeting.transcript, duration: meeting.duration)
    }
    .sheet(item: $wordChange) { TranscriptCorrectionSheet(meetingID: meeting.id, change: $0) }
    .sheet(item: $editingSpeakerSegment, onDismiss: applyPendingRename) { segment in
      SpeakerEditSheet(meetingID: meeting.id, segment: segment) { oldName, newName in
        pendingRename = PendingSpeakerRename(oldName: oldName, newName: newName, speakerID: segment.speakerID)
      }
    }
  }

  private var orderedSpeakerNames: [String] {
    var seen = Set<String>()
    var names: [String] = []
    for segment in meeting.transcript {
      let name = segment.speaker.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !name.isEmpty, seen.insert(name).inserted else { continue }
      names.append(name)
    }
    return names
  }

  private func applyPendingRename() {
    guard let rename = pendingRename else { return }
    pendingRename = nil
    let visibleOrder = meeting.transcript.filter { visibleSegmentIDs.contains($0.id) }
    var delays: [UUID: Double] = [:]
    var position = 0
    for segment in visibleOrder {
      let matches: Bool = {
        if let id = rename.speakerID, let newID = segment.speakerID { return id == newID }
        return segment.speaker == rename.newName
      }()
      guard matches else { continue }
      delays[segment.id] = Double(position) * 0.085
      position += 1
    }
    renamePulse = SpeakerRenamePulse(
      oldName: rename.oldName,
      newName: rename.newName,
      speakerID: rename.speakerID,
      delays: delays
    )
  }

  /// Seeking is only offered when the transcript actually carries times.
  private var seekAction: ((TimeInterval) -> Void)? {
    guard hasTimeline, let player, meeting.hasPlaybackAudio else { return nil }
    return { time in
      player.seek(to: time)
      player.play()
    }
  }

  private var hasTimeline: Bool {
    meeting.transcript.contains { $0.timestamp > 0 || ($0.endTime ?? 0) > $0.timestamp }
  }

  /// How far along the recording each line lasts, from its own end time or
  /// the start of the next line, falling back to the record duration.
  private func playbackEnds(for meeting: Meeting) -> [UUID: TimeInterval] {
    let transcript = meeting.transcript
    var ends: [UUID: TimeInterval] = [:]
    for (index, segment) in transcript.enumerated() {
      let next = index + 1 < transcript.count ? transcript[index + 1].timestamp : meeting.duration
      var end: TimeInterval?
      if let explicit = segment.endTime, explicit > segment.timestamp { end = explicit }
      if end == nil, next > segment.timestamp { end = next }
      if end == nil, meeting.duration > segment.timestamp { end = meeting.duration }
      ends[segment.id] = end ?? segment.timestamp + 5
    }
    return ends
  }
}

/// Reads the fast-ticking playback position in a view of its own, and passes
/// on only the line it falls in.
private struct ActiveSegmentTracker: View {
  var player: AudioPlayerService
  var index: TranscriptActiveSegmentIndex
  @Binding var activeSegmentID: UUID?

  var body: some View {
    let current = index.activeSegmentID(at: player.currentTime)
    Color.clear
      .onChange(of: current, initial: true) { _, newValue in
        activeSegmentID = newValue
      }
  }
}

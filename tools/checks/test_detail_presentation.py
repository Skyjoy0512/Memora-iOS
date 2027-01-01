"""Structural guards for the detail reading surface and metadata alignment."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"


def read_app(name):
    path = APP / name
    value = path.read_text()
    if "+" not in path.stem:
        for extra in sorted(APP.glob(path.stem + "+*.swift")):
            value += "\n" + extra.read_text()
    return value


class DetailPresentationChecks(unittest.TestCase):
    def test_transcript_time_and_speaker_share_one_slot_contract(self):
        segment = (APP / "TranscriptSegmentText.swift").read_text()
        transcript = (APP / "MeetingTranscriptContent.swift").read_text()
        # The speaker and time share one line above the quote; at accessibility
        # sizes they stack so neither is squeezed. The body stays below them.
        self.assertIn("HStackLayout(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm)", segment)
        self.assertIn("VStackLayout(alignment: .leading, spacing: 0)", segment)
        self.assertIn("if showsSpeaker || showsTime", segment)
        self.assertIn("if showsSpeaker { speakerSlot }", segment)
        self.assertIn("if showsTime { timeSlot }", segment)
        self.assertLess(segment.index("if showsSpeaker { speakerSlot }"),
                        segment.index("InlineMarkdownEditor("))
        self.assertIn("VStack(alignment: .leading, spacing: MemoraSpacing.xxs)", segment)
        self.assertIn("private var timeSlot", segment)
        self.assertIn("private var speakerSlot", segment)
        self.assertIn("if let onSeek {\n      Button {\n        InteractionFeedback.shared.send(.tap)\n        onSeek(segment.timestamp)", segment)
        time_block = segment[segment.index("private var timeSlot"):segment.index("private var timeText")]
        speaker_block = segment[segment.index("private var speakerSlot"):segment.index("private var speakerLabel")]
        for block in (time_block, speaker_block):
            self.assertIn("minHeight: MemoraSpacing.touchTarget, alignment: .leading", block)
        # The time never wraps; both seekable and plain states reserve a 44pt target.
        self.assertIn(".lineLimit(1)", segment)
        self.assertIn(".fixedSize(horizontal: true, vertical: false)", segment)
        self.assertIn("timeText\n          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)", time_block)
        self.assertIn(".contentShape(Rectangle())", time_block)
        self.assertIn("@State private var displayedSpeaker", segment)
        self.assertIn("Text(displayedSpeaker)\n        .font(MemoraTypography.secondary.weight(.semibold))", segment)
        self.assertIn("handleRenamePulse", segment)
        self.assertIn(".rotation3DEffect(.degrees(nameAngle)", segment)
        self.assertIn(".fixedSize(horizontal: false, vertical: true)", segment)
        self.assertIn(".frame(maxWidth: .infinity, alignment: .leading)", segment)
        # Only the active playback line receives a surface; the playing line
        # grows its selection fill with the audio position.
        self.assertIn("if isActive, let playbackPlayer, let playbackEnd, playbackEnd > segment.timestamp {", segment)
        self.assertIn("TranscriptSegmentPlaybackFill(player: playbackPlayer, start: segment.timestamp,", segment)
        self.assertIn("end: playbackEnd, reduceMotion: reduceMotion)", segment)
        self.assertIn(".clipShape(RoundedRectangle(cornerRadius: MinutesLayout.selectionCardRadius, style: .continuous))", segment)
        self.assertNotIn("timeWidth", transcript)
        self.assertNotIn("TranscriptTimeMetrics", transcript)
        self.assertIn("var focusedSegmentID: UUID?", transcript)
        self.assertIn("isQuoted: segment.id == focusedSegmentID", transcript)
        self.assertNotIn("focusedWhileStopped", transcript)

    def test_detail_tabs_scroll_with_content_and_top_stays_translucent(self):
        detail = read_app("MeetingDetailView.swift")
        self.assertNotIn("pinnedViews:", detail)
        self.assertIn("MemoraSectionPicker(", detail)
        self.assertIn("items: MeetingDetailSection.allCases", detail)
        self.assertIn("title: \\.label", detail)
        self.assertNotIn(".fill(.bar)", detail)
        self.assertIn('.navigationTitle("記録")', detail)
        # Ask AI suggestions wait for a real generated summary, not a
        # processing notice stored in the summary field.
        suggestion_index = detail.index("MeetingQuestionSuggestionsView(meetingID: meeting.id)")
        condition = detail[max(0, suggestion_index - 500):suggestion_index]
        self.assertIn("meeting.status == .ready", condition)
        self.assertIn("!meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty", condition)
        # The root no longer paints an opaque status-bar strip over the system
        # navigation material: every top bar and its status-bar area share one
        # translucent surface.
        root = (APP / "RootTabView.swift").read_text()
        sidebar = (APP / "SidebarContainer.swift").read_text()
        self.assertNotIn("protectsStatusBar", root)
        self.assertNotIn("protectsStatusBar", sidebar)
        self.assertNotIn("proxy.safeAreaInsets.top", sidebar)
        # Remove trailing chevrons from the combined metadata row (folder and
        # participants share one line, stacking at accessibility sizes).
        identity = detail[detail.index("func identityRow"):detail.index("func copyLink")]
        participants = detail[detail.index("func participantsRow"):detail.index("func copyLink")]
        folder = detail[detail.index("func folderRow"):detail.index("func insightContent")]
        self.assertIn("folderRow(meeting)", identity)
        self.assertIn("participantsRow(meeting)", identity)
        self.assertIn("HStackLayout(alignment: .center, spacing: MemoraSpacing.lg)", identity)
        self.assertNotIn("chevronRight", identity)
        self.assertNotIn("chevronRight", participants)
        self.assertNotIn("chevronRight", folder)
        # Both the summary and transcript tabs show the waiting state with its
        # drawing, title, explanation and real action.
        transcript = (APP / "MeetingTranscriptContent.swift").read_text()
        for source in (detail, transcript):
            self.assertIn("NoteWaitingStateView(", source)
            self.assertIn('drawing: "stt-ready"', source)
            self.assertIn('title: "文字起こし前"', source)
            self.assertIn("だれが何を話したか、読めるようにします", source)
            self.assertIn("startTranscription(meeting.id)", source)
        # Record toolbar controls each render their own circular glass shape.
        # AI edit moved into the overflow menu so playback, share and more stay
        # within three independent circles.
        self.assertEqual(detail.count("ToolbarMenuActionItem {"), 1)
        self.assertNotIn("ToolbarActionItem(usesSystemBackground: false)", detail)
        self.assertNotIn("ToolbarActionItem(usesSystemBackground: true)", detail)
        self.assertIn('Button("AIに編集を指示", icon: .pencil)', detail)
        actions = (APP / "MeetingDetailToolbarActions.swift").read_text()
        self.assertNotIn("ToolbarItemGroup", actions)
        self.assertEqual(actions.count("usesSystemBackground: false, placement: .topBarTrailing"), 2)
        # Sibling detail screens have no pinned strip; they use the native bar
        # over one opaque reading background and keep their reading entrance.
        for name in ("DocumentDetailView.swift", "ProjectSourceDetailView.swift"):
            source = (APP / name).read_text()
            self.assertIn(".memoraReadingAppear()", source)
            self.assertIn(".background(MemoraPalette.background)", source)
            self.assertNotIn("pinnedViews:", source)

    def test_transcript_controls_are_removed_and_speaker_label_is_larger(self):
        transcript = (APP / "MeetingTranscriptContent.swift").read_text()
        segment = (APP / "TranscriptSegmentText.swift").read_text()
        # The playback-line index is cached across body re-evaluations and only
        # rebuilt when the transcript identity/timestamps change.
        self.assertIn("activeIndexCache.index(", transcript)
        self.assertIn("for: meeting.transcript,", transcript)
        self.assertNotIn("TranscriptActiveSegmentIndex(meeting.transcript)", transcript)
        self.assertIn("@State private var activeIndexCache = TranscriptActiveSegmentIndexCache()", transcript)
        cache = (APP / "TranscriptActiveSegmentIndexCache.swift").read_text()
        for contract in ("segment.id != cachedIDs[position]",
                         "segment.timestamp.bitPattern != cachedTimestamps[position].bitPattern",
                         "cachedIndex = TranscriptActiveSegmentIndex(segments)"):
            self.assertIn(contract, cache)
        self.assertNotIn("TranscriptSearchControls", transcript)
        self.assertNotIn("usesReadableText", transcript)
        self.assertNotIn("usesReadableText", segment)
        self.assertIn("ForEach(meeting.transcript)", transcript)
        self.assertIn("displayText: TranscriptReadability.cleaned(segment.text)", segment)
        self.assertIn("Text(displayedSpeaker)\n        .font(MemoraTypography.secondary.weight(.semibold))", segment)
        self.assertIn("@State private var displayedSpeaker", segment)
        self.assertFalse((APP / "TranscriptSearchControls.swift").exists())
        self.assertFalse((APP / "TranscriptReadingOptions.swift").exists())
        processing = (APP / "RecordProcessingStateView.swift").read_text()
        self.assertIn("if !title.isEmpty {", processing)

    def test_completion_reveal_restores_visibility_after_cancellation(self):
        motion = (APP / "MemoraMotion.swift").read_text()
        block = motion[motion.index("private struct MemoraCompletionReveal"):
                       motion.index("private struct MemoraTextReveal")]
        self.assertIn("revealGeneration", block)
        self.assertIn("revealGeneration == generation", block)
        self.assertIn("onAppear", block)
        self.assertIn("if revealTask == nil { isVisible = true }", block)
        self.assertIn("onDisappear", block)
        self.assertIn("isVisible = true", block[block.index(".onDisappear"):])
        self.assertIn("accessibilityReduceMotion", block)
        content = (APP / "ContentView.swift").read_text()
        self.assertNotIn("isRootRevealed", content)
        self.assertIn(".accessibilityHidden(model.isImporting || appLock.isLocked || appLock.isCovered)",
                      content)


if __name__ == "__main__":
    unittest.main()

"""Structural guards for the detail reading surface and metadata alignment."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"


class DetailPresentationChecks(unittest.TestCase):
    def test_transcript_time_and_speaker_share_one_slot_contract(self):
        segment = (APP / "TranscriptSegmentText.swift").read_text()
        transcript = (APP / "MeetingTranscriptContent.swift").read_text()
        # Both text slots reserve the same 44 pt height and center their label;
        # the time follows the first speaker line's baseline so a wrapped name
        # cannot drag the timestamp down. The body and speaker live in one
        # remaining-width column.
        self.assertIn("HStackLayout(alignment: .firstTextBaseline, spacing: MemoraSpacing.md)", segment)
        self.assertIn("VStackLayout(alignment: .leading, spacing: MemoraSpacing.xs)", segment)
        self.assertIn("if let onSeek {\n      Button {\n        onSeek(segment.timestamp)", segment)
        self.assertIn("timeText\n          .frame(width: typeSize.isAccessibilitySize ? nil : timeWidth, alignment: .leading)\n          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)", segment)
        self.assertIn("if showsTime { timeSlot }", segment)
        self.assertIn("if showsSpeaker { speakerSlot }", segment)
        self.assertIn("VStack(alignment: .leading, spacing: 0)", segment)
        self.assertIn("private var timeSlot", segment)
        self.assertIn("private var speakerSlot", segment)
        time_block = segment[segment.index("private var timeSlot"):segment.index("private var timeText")]
        speaker_block = segment[segment.index("private var speakerSlot"):segment.index("private var speakerLabel")]
        for block in (time_block, speaker_block):
            self.assertIn("minHeight: MemoraSpacing.touchTarget, alignment: .leading", block)
        # The time never wraps; both seekable and plain states reserve its width.
        self.assertIn(".lineLimit(1)", segment)
        self.assertIn(".fixedSize(horizontal: true, vertical: false)", segment)
        self.assertIn(".contentShape(Rectangle())", time_block)
        self.assertIn("Text(segment.speaker)", segment)
        self.assertIn(".fixedSize(horizontal: false, vertical: true)", segment)
        self.assertIn(".frame(maxWidth: .infinity, alignment: .leading)", segment)
        self.assertNotIn("timeWidth: 42", transcript)
        self.assertIn("TranscriptTimeMetrics.usesExtendedColumn", transcript)
        self.assertIn("@ScaledMetric(relativeTo: .caption)", transcript)
        metrics = (APP / "TranscriptTimeMetrics.swift").read_text()
        self.assertIn("compactColumnWidth: CGFloat = 44", metrics)
        self.assertIn("extendedColumnWidth: CGFloat = 60", metrics)
        self.assertIn("segment.timestamp >= 3_600", metrics)
        self.assertIn("segment.endTime ?? 0", metrics)

    def test_detail_tabs_scroll_with_content_and_top_stays_translucent(self):
        detail = (APP / "MeetingDetailView.swift").read_text()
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
        # Remove trailing chevrons from the participants and folder rows.
        participants = detail[detail.index("private func participantsRow"):detail.index("private func copyLink")]
        folder = detail[detail.index("private func folderRow"):detail.index("private func insightContent")]
        self.assertNotIn("chevronRight", participants)
        self.assertNotIn("chevronRight", folder)
        # The waiting label is gone; only the real action remains.
        self.assertNotIn('title: "文字起こし前"', detail)
        self.assertNotIn('title: "文字起こし前"', (APP / "MeetingTranscriptContent.swift").read_text())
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
        self.assertIn("Text(segment.speaker)\n        .font(MemoraTypography.secondary.weight(.semibold))", segment)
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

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

    def test_pinned_detail_tabs_use_system_bar_material(self):
        detail = (APP / "MeetingDetailView.swift").read_text()
        self.assertIn("pinnedViews: [.sectionHeaders]", detail)
        header_start = detail.index("pinnedViews: [.sectionHeaders]")
        header = detail[header_start:detail.index(".frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)", header_start)]
        self.assertIn("MemoraSectionPicker(", header)
        self.assertIn("Rectangle()", header)
        self.assertIn(".fill(.bar)", header)
        self.assertIn(".padding(.horizontal, -MemoraSpacing.screen)", header)
        self.assertNotIn("MemoraPalette.background", header)
        self.assertIn('.navigationTitle("記録")', detail)
        # Sibling detail screens have no pinned strip; they use the native bar
        # over one opaque reading background and keep their reading entrance.
        for name in ("DocumentDetailView.swift", "ProjectSourceDetailView.swift"):
            source = (APP / name).read_text()
            self.assertIn(".memoraReadingAppear()", source)
            self.assertIn(".background(MemoraPalette.background)", source)
            self.assertNotIn("pinnedViews:", source)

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
        self.assertIn(".accessibilityHidden(!isRootRevealed ||", content)


if __name__ == "__main__":
    unittest.main()

#!/usr/bin/env python3
"""Check and measure the record row archive with production Swift and SQLite."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--counts", nargs="+", type=int, choices=[100, 1000, 10000, 50000],
                        default=[100, 1000, 10000, 50000])
    args = parser.parse_args()
    os.chdir(Path(__file__).resolve().parents[2])
    sources = [
        "LibraryVisibility", "Meeting", "MeetingSource", "MeetingStatus", "RecordingMarker", "TranscriptSegment",
        "RecordingAudioPart", "RecordingAudioManifest", "SpeakerIdentificationStatus", "RecordPrivacy",
        "SummarySensitivity", "SummaryKnowledge", "SummaryModeClassifier", "SummaryModeBreadcrumb",
        "TemplateSummary", "SummaryPresentation", "SummaryView", "SummaryViewKind", "SummarySection", "SummaryEvidence", "SummaryEvidenceLink",
        "GeneratedSummaryEvidence", "SummaryLength", "SummaryPreferences", "SummaryProcessingMode",
        "SummaryPreviewCache", "MarkdownBlockParser", "MarkdownBlock", "SourcedMarkdownBlock", "MarkdownFence",
        "MeetingRowStaging", "MeetingArchive",
        "TaskProgress",
        "TaskRelationships",
        "TaskTrail",
        "MemoraTask",
        "RecordPrivacy",
        "SummarySensitivity",
        "Person",
        "LifeLogSource",
        "LifeLogKind",
        "LifeLogOrigin",
        "LifeLogEntry",
        "LibraryVisibility",
        "MemoraSpace",
        "ProjectSource",
        "SummaryLength",
        "SummaryProcessingMode",
        "SummaryPreferences",
        "SummaryKnowledge",
        "SourceSummaryOptions",
        "SummaryEngineChoice",
        "TokenEstimate",
        "MemoraDocumentKind",
        "SlideArchetype",
        "SlideContent",
        "DocumentSlide",
        "PresentationPlan",
        "PresentationEvidencePack",
        "RecordPrivacyTarget",
        "AIRecordReference",
        "ArtifactProjectSourceReference",
        "ArtifactProvenance",
        "DocumentArtifactRevision",
        "DocumentPageRevision",
        "MemoraDocument",
        "ProjectCitation",
        "ProjectChatTurn",
        "ProjectChatThread",
        "RecordPayloadEquivalence",
    ]
    sources = list(dict.fromkeys(sources))
    check_root = os.environ.get("MEMORA_CHECK_TMPDIR") or os.environ.get("MEMORA_CHECK_ROOT")
    with tempfile.TemporaryDirectory(prefix="memora-meeting-archive-", dir=check_root) as directory:
        binary = str(Path(directory) / "meeting-archive")
        # The production store reads LocalStore.shared. Compile a copy whose
        # singleton points into this temporary directory, so the check never
        # touches the host app's database.
        local_store = Path("App/LocalStore.swift").read_text()
        shared = "static let shared = LocalStore()"
        if local_store.count(shared) != 1:
            raise SystemExit("LocalStore.shared is not in the expected form")
        local_store = local_store.replace(
            shared,
            'static let shared = LocalStore(\n'
            '    fileURL: URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)\n'
            '      .appendingPathComponent("memora-check-shared.sqlite")\n'
            '  )',
        )
        local_store_copy = Path(directory) / "LocalStore.swift"
        local_store_copy.write_text(local_store)
        subprocess.run(["swiftc", "-O", "-DDEBUG", "Shared/MemoraIcon.swift",
                        str(local_store_copy),
                        *[f"App/{name}.swift" for name in sources],
                        "App/RecordStore.swift", "App/RecordStore+Meetings.swift",
                        "App/RecordKind.swift", "App/RecordJSONArray.swift", "App/RecordLedger.swift",
                        "App/RecordRowArchive.swift", "App/RecordStore+RecordArchives.swift",
                        "tools/checks/MeetingArchiveChecks.swift",
                        "-lsqlite3", "-o", binary], check=True, timeout=300)
        for scenario in ["contract", *map(str, args.counts)]:
            subprocess.run([binary, directory, scenario], check=True, timeout=600,
                           env={**os.environ, "SWIFT_BACKTRACE": "enable=no"})


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Compile and run the deterministic pre-release dataset host check."""
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
SOURCES = [
    "Shared/MemoraIcon.swift",
    "App/LibraryVisibility.swift",
    "App/RecordPrivacy.swift",
    "App/SummarySensitivity.swift",
    "App/SummaryKnowledge.swift",
    "App/SummaryLength.swift",
    "App/SummaryEngineChoice.swift",
    "App/SourceSummaryOptions.swift",
    "App/ProjectSource.swift",
    "App/MeetingSource.swift",
    "App/MeetingStatus.swift",
    "App/RecordingMarker.swift",
    "App/TranscriptSegment.swift",
    "App/SpeakerIdentificationStatus.swift",
    "App/RecordingAudioPart.swift",
    "App/RecordingAudioManifest.swift",
    "App/SummaryModeClassifier.swift",
    "App/SummaryModeBreadcrumb.swift",
    "App/TemplateSummary.swift", "App/SummaryPresentation.swift", "App/SummaryView.swift", "App/SummaryViewKind.swift",
    "App/SummarySection.swift",
    "App/SummaryEvidence.swift",
    "App/SummaryEvidenceLink.swift",
    "App/GeneratedSummaryEvidence.swift",
    "App/SummaryPreferences.swift",
    "App/SummaryProcessingMode.swift",
    "App/SummaryPreviewCache.swift",
    "App/MarkdownBlockParser.swift",
    "App/MarkdownBlock.swift",
    "App/SourcedMarkdownBlock.swift",
    "App/MarkdownFence.swift",
    "App/Meeting.swift",
    "App/MemoraSpace.swift",
    "App/Person.swift",
    "App/TaskProgress.swift",
    "App/TaskRelationships.swift",
    "App/MemoraTask.swift", "App/TaskTrail.swift",
    "App/GroundedTaskContext.swift",
    "App/HomeMinutes.swift",
    "App/MeetingRanking.swift",
    "App/CollectionSearch.swift",
    "App/MemoryRetrievalItem.swift",
    "App/MemoryRetrievalOrchestrator.swift",
]
FILES = ROOT / "tools/checks/PreReleaseDatasetChecks.swift"
check_root = os.environ.get("MEMORA_CHECK_TMPDIR") or os.environ.get("MEMORA_CHECK_ROOT")
with tempfile.TemporaryDirectory(prefix="memora-pre-release-dataset-", dir=check_root) as directory:
    binary = str(Path(directory) / "pre-release-dataset")
    command = ["swiftc", "-O", *[str(ROOT / source) for source in SOURCES],
               str(FILES), "-lsqlite3", "-o", binary]
    subprocess.run(command, check=True, cwd=ROOT, timeout=600)
    subprocess.run([binary], check=True, cwd=ROOT, timeout=600,
                   env={**os.environ, "SWIFT_BACKTRACE": "enable=no"})

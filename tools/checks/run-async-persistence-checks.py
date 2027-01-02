#!/usr/bin/env python3
"""Exercise the production persistence extension against a deterministic save race."""
import os
from pathlib import Path
import subprocess
import tempfile

os.chdir(Path(__file__).resolve().parents[2])
sources = [
    "Shared/MemoraIcon.swift", "App/LibraryVisibility.swift", "App/Meeting.swift", "App/MeetingSource.swift",
    "App/MeetingStatus.swift", "App/RecordingMarker.swift", "App/TranscriptSegment.swift",
    "App/RecordingAudioPart.swift", "App/RecordingAudioManifest.swift", "App/SpeakerIdentificationStatus.swift",
    "App/RecordPrivacy.swift", "App/SummarySensitivity.swift", "App/SummaryKnowledge.swift",
    "App/SummaryModeClassifier.swift", "App/SummaryModeBreadcrumb.swift", "App/TemplateSummary.swift", "App/SummaryPresentation.swift", "App/SummaryView.swift", "App/SummaryViewKind.swift",
    "App/SummarySection.swift", "App/SummaryEvidence.swift", "App/SummaryEvidenceLink.swift",
    "App/GeneratedSummaryEvidence.swift", "App/SummaryLength.swift", "App/SummaryPreferences.swift",
    "App/SummaryProcessingMode.swift", "App/SummaryPreviewCache.swift", "App/MarkdownBlockParser.swift",
    "App/MarkdownBlock.swift", "App/SourcedMarkdownBlock.swift", "App/MarkdownFence.swift",
    "App/MeetingRowStaging.swift", "App/MeetingArchive.swift", "App/LifeLogEntry.swift", "App/LifeLogKind.swift",
    "App/LifeLogOrigin.swift", "App/LifeLogSource.swift", "App/PersistenceFailurePresentation.swift",
    "App/RecordStore.swift", "App/RecordStore+Meetings.swift", "App/MemoraModel+Persistence.swift",
    "App/RecordKind.swift", "App/RecordJSONArray.swift", "App/RecordLedger.swift",
    "App/RecordRowArchive.swift", "App/RecordStore+RecordArchives.swift",
    "Shared/MemoraIcon.swift",
    "App/TaskProgress.swift",
    "App/TaskRelationships.swift",
    "App/TaskTrail.swift",
    "App/MemoraTask.swift",
    "App/RecordPrivacy.swift",
    "App/SummarySensitivity.swift",
    "App/Person.swift",
    "App/LifeLogSource.swift",
    "App/LifeLogKind.swift",
    "App/LifeLogOrigin.swift",
    "App/LifeLogEntry.swift",
    "App/LibraryVisibility.swift",
    "App/MemoraSpace.swift",
    "App/ProjectSource.swift",
    "App/SummaryLength.swift",
    "App/SummaryProcessingMode.swift",
    "App/SummaryPreferences.swift",
    "App/SummaryKnowledge.swift",
    "App/SourceSummaryOptions.swift",
    "App/SummaryEngineChoice.swift",
    "App/TokenEstimate.swift",
    "App/MemoraDocumentKind.swift",
    "App/SlideArchetype.swift",
    "App/SlideContent.swift",
    "App/DocumentSlide.swift",
    "App/PresentationPlan.swift",
    "App/PresentationEvidencePack.swift",
    "App/RecordPrivacyTarget.swift",
    "App/AIRecordReference.swift",
    "App/ArtifactProjectSourceReference.swift",
    "App/ArtifactProvenance.swift",
    "App/DocumentArtifactRevision.swift",
    "App/DocumentPageRevision.swift",
    "App/MemoraDocument.swift",
    "App/ProjectCitation.swift",
    "App/ProjectChatTurn.swift",
    "App/ProjectChatThread.swift",
    "App/RecordPayloadEquivalence.swift",
]
sources = list(dict.fromkeys(sources))
with tempfile.TemporaryDirectory(prefix="memora-async-persistence-",
                                 dir=os.environ.get("MEMORA_CHECK_TMPDIR") or os.environ.get("MEMORA_CHECK_ROOT")) as directory:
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
    store_copy = Path(directory) / "LocalStore.swift"
    store_copy.write_text(local_store)
    binary = Path(directory) / "async-persistence"
    subprocess.run([
        "swiftc", "-DDEBUG", str(store_copy),
        *[f"{source}" if not source.startswith("App/") else source for source in sources],
        "tools/checks/AsyncPersistenceOrderingChecks.swift", "-lsqlite3", "-o", str(binary),
    ], check=True, timeout=300)
    subprocess.run([str(binary), directory], check=True, timeout=120,
                   env={**os.environ, "SWIFT_BACKTRACE": "enable=no"})

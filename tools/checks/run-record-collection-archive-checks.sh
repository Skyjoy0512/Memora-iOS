#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_TMPDIR:-${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}}
check_dir=$(mktemp -d "$check_root/memora-record-archive.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
python3 - "$check_dir/LocalStore.swift" <<'PY'
from pathlib import Path
import sys
source = Path('App/LocalStore.swift').read_text()
shared = 'static let shared = LocalStore()'
if source.count(shared) != 1:
    raise SystemExit('LocalStore.shared is not in the expected form')
source = source.replace(shared,
    'static let shared = LocalStore(fileURL: URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true).appendingPathComponent("memora-check-shared.sqlite"))')
Path(sys.argv[1]).write_text(source)
PY
swiftc -DDEBUG "$check_dir/LocalStore.swift" \
  App/RecordKind.swift \
  App/RecordJSONArray.swift \
  App/RecordLedger.swift \
  App/RecordRowArchive.swift \
  App/RecordStore.swift \
  App/RecordStore+RecordArchives.swift \
  Shared/MemoraIcon.swift \
  App/TaskProgress.swift \
  App/TaskRelationships.swift \
  App/TaskTrail.swift \
  App/MemoraTask.swift \
  App/RecordPrivacy.swift \
  App/SummarySensitivity.swift \
  App/Person.swift \
  App/LifeLogSource.swift \
  App/LifeLogKind.swift \
  App/LifeLogOrigin.swift \
  App/LifeLogEntry.swift \
  App/LibraryVisibility.swift \
  App/MemoraSpace.swift \
  App/ProjectSource.swift \
  App/SummaryLength.swift \
  App/SummaryProcessingMode.swift \
  App/SummaryPreferences.swift \
  App/SummaryKnowledge.swift \
  App/SourceSummaryOptions.swift \
  App/SummaryEngineChoice.swift \
  App/TokenEstimate.swift \
  App/MemoraDocumentKind.swift \
  App/SlideArchetype.swift \
  App/SlideContent.swift \
  App/DocumentSlide.swift \
  App/PresentationPlan.swift \
  App/PresentationEvidencePack.swift \
  App/RecordPrivacyTarget.swift \
  App/AIRecordReference.swift \
  App/ArtifactProjectSourceReference.swift \
  App/ArtifactProvenance.swift \
  App/DocumentArtifactRevision.swift \
  App/DocumentPageRevision.swift \
  App/MemoraDocument.swift \
  App/ProjectCitation.swift \
  App/ProjectChatTurn.swift \
  App/ProjectChatThread.swift \
  App/RecordPayloadEquivalence.swift \
  tools/checks/RecordCollectionArchiveChecks.swift \
  -lsqlite3 -o "$check_dir/record-archive"
"$check_dir/record-archive" "$check_dir"

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-transcript-word.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/SummaryFolderTemplate.swift App/TranscriptWordChange.swift App/TranscriptCorrections.swift App/TranscriptSearch.swift App/TaskFollowUp.swift \
  App/SourceMediaChunk.swift App/SourceMediaFailure.swift App/TranscriptionProgress.swift App/TranscriptSegment.swift App/SpeakerIdentificationStatus.swift tools/checks/TranscriptWordChecks.swift -o "$check_dir/checks"
"$check_dir/checks"

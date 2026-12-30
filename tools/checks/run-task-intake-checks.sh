#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-task-intake.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc -enable-bare-slash-regex -parse-as-library \
  App/TaskIntake.swift App/TaskIntakePlan.swift App/TaskTrail.swift App/MemoraTask.swift App/TaskRelationships.swift App/TaskProgress.swift \
  App/TaskOwnership.swift App/ActionSpeakerMatch.swift App/TranscriptSegment.swift App/SpeakerIdentificationStatus.swift \
  App/SummaryActionItem.swift App/RecordPrivacy.swift App/SummarySensitivity.swift \
  tools/checks/TaskIntakeChecks.swift -o "$check_dir/task-intake"
"$check_dir/task-intake"

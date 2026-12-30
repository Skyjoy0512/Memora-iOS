#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${TMPDIR:-/tmp}/memora-journal-answer.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/JournalAnswerContext.swift App/JournalQueryPeriod.swift App/JournalMode.swift \
  App/JournalPreferences.swift App/JournalKeptQuote.swift App/JournalCalendarEvent.swift \
  App/LifeLogEntry.swift App/LifeLogKind.swift App/LifeLogOrigin.swift App/LifeLogSource.swift \
  App/RecordPrivacy.swift App/SummarySensitivity.swift App/MemoraTask.swift App/TaskTrail.swift \
  App/TaskRelationships.swift App/TaskProgress.swift App/CalendarSharePrompt.swift \
  tools/checks/JournalAnswerChecks.swift -o "$check_dir/journal-answer"
"$check_dir/journal-answer"

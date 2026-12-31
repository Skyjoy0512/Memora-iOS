#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-daily-flow.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/DailyNotice.swift App/SpeakerInvitation.swift App/Person.swift App/RecordPrivacy.swift App/SummarySensitivity.swift \
  tools/checks/DailyFlowChecks.swift -o "$check_dir/checks"
"$check_dir/checks"

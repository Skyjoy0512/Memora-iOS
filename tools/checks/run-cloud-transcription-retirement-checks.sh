#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-cloud-retirement.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
# The migration only helps if it still runs at launch and after unlocking.
for caller in App/MemoraModel.swift App/MemoraModel+UnlockResume.swift; do
  grep -Eq '^[[:space:]]*CloudTranscriptionRetirement\.migrate\(\)' "$caller" \
    || { echo "$caller no longer runs CloudTranscriptionRetirement.migrate()" >&2; exit 1; }
done
swiftc App/CloudTranscriptionRetirement.swift App/CloudAIConsent.swift \
  tools/checks/CloudTranscriptionRetirementChecks.swift -o "$check_dir/checks"
"$check_dir/checks"

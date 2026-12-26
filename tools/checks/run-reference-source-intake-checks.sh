#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-reference-source-intake.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
export SWIFT_BACKTRACE=enable=no
python3 - "$check_dir/ProjectSourcePreparation.swift" <<'PY'
from pathlib import Path
import sys

source = Path('App/MemoraModel+ProjectSources.swift').read_text()
marker = '  func performProjectSourcePreparation'
start = source.index(marker)
opening = source.index('{', start)
depth = 0
end = None
for index in range(opening, len(source)):
    character = source[index]
    if character == '{':
        depth += 1
    elif character == '}':
        depth -= 1
        if depth == 0:
            end = index + 1
            break
if end is None:
    raise SystemExit('performProjectSourcePreparation method was not closed')
method = source[start:end]
Path(sys.argv[1]).write_text(
    'import Foundation\n\n@MainActor\nextension MemoraModel {\n' + method + '\n}\n')
PY
swiftc -D MEMORA_HOST_CHECKS \
  App/SummaryKnowledge.swift App/SummaryPreferences.swift App/SummaryProcessingMode.swift App/SourceSummaryOptions.swift App/SummaryLength.swift App/SummaryEngineChoice.swift \
  App/RecordPrivacy.swift App/SummarySensitivity.swift App/LibraryVisibility.swift App/ProjectSource.swift \
  App/ProjectSourceText.swift App/ProjectSourceExtractionResult.swift \
  "$check_dir/ProjectSourcePreparation.swift" tools/checks/ReferenceSourceIntakeChecks.swift \
  -o "$check_dir/checks"
"$check_dir/checks" "$check_dir"

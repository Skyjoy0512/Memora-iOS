#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${TMPDIR:-/tmp}/memora-person-page.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/NoteContinuation.swift App/MinutesDateFormat.swift App/PersonPage.swift tools/checks/PersonPageChecks.swift -o "$check_dir/page"
"$check_dir/page" "$@"

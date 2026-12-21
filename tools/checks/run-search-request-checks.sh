#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-search-request.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc -O App/CollectionSearch.swift App/SourceSearchRequest.swift tools/checks/SearchRequestChecks.swift -o "$check_dir/checks"
"$check_dir/checks"

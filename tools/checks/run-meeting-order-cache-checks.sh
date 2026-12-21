#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-meeting-order-cache.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc -O App/MeetingOrderCache.swift tools/checks/MeetingOrderCacheChecks.swift -o "$check_dir/checks"
"$check_dir/checks"

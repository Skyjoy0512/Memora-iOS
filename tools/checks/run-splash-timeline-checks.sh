#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-splash.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/MemoraSplashTimeline.swift tools/checks/SplashTimelineChecks.swift -o "$check_dir/splash"
"$check_dir/splash"

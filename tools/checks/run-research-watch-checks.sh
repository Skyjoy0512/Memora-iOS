#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-research-watch.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/ResearchWatch.swift tools/checks/ResearchWatchChecks.swift -o "$check_dir/research-watch"
"$check_dir/research-watch"

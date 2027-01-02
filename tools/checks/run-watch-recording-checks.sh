#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-watch-recording.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
export SWIFT_BACKTRACE=enable=no
swiftc Watch/WatchAudioFile.swift Watch/WatchRecordingStore.swift Watch/WatchRecordingEngine.swift Watch/WatchTransferPlan.swift WatchShared/WatchRecordingProtocol.swift WatchShared/WatchTransferProtocol.swift tools/checks/WatchRecordingChecks.swift -framework AVFoundation -o "$check_dir/checks"
"$check_dir/checks" "$check_dir"

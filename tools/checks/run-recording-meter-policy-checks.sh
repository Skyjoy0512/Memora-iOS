#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-recording-meter.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/RecordingMeterPolicy.swift tools/checks/RecordingMeterPolicyChecks.swift -o "$check_dir/meter"
"$check_dir/meter"

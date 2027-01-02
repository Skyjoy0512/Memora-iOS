#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_TMPDIR:-${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}}
check_dir=$(mktemp -d "$check_root/memora-speech-input.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
export SWIFT_BACKTRACE=enable=no
swiftc App/SpeechInputPolicy.swift tools/checks/SpeechInputChecks.swift -o "$check_dir/checks"
"$check_dir/checks"

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_TMPDIR:-${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}}
check_dir=$(mktemp -d "$check_root/memora-protected-storage.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
export MEMORA_AUDIO_INBOX_DIRECTORY="$check_dir/Inbox"
export SWIFT_BACKTRACE=enable=no
swiftc App/ProjectSourceFiles.swift App/AIAttachmentFiles.swift App/AudioInbox.swift \
  App/ProtectedFileMigration.swift Shared/ShareInbox/ShareInboxConfiguration.swift \
  Shared/ShareInbox/ShareInboxProtection.swift tools/checks/ProtectedStorageChecks.swift \
  -o "$check_dir/checks"
"$check_dir/checks" "$check_dir"

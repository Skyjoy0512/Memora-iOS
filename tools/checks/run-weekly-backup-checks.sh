#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${TMPDIR:-/tmp}/memora-weekly-backup.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc -D MEMORA_HOST_CHECKS App/MemoraErrorMessage.swift App/LocalStore.swift App/BackupPreferences.swift \
  App/BackupSchedulePolicy.swift App/WeeklyBackupLedger.swift App/BackupSecureStorage.swift App/BackupEncryption.swift \
  App/BackupLockFailure.swift App/BackupStatus.swift App/BackgroundTaskCompletion.swift \
  tools/checks/WeeklyBackupServiceChecks.swift -lsqlite3 -o "$check_dir/weekly"
"$check_dir/weekly"

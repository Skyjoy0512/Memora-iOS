from pathlib import Path

view = Path('App/SettingsBackupView.swift').read_text()
assert view.index('url.startAccessingSecurityScopedResource()') < view.index('BackupPackage.accessKind(at: url)')
assert '.sheet(isPresented: $isRestorePasswordPresented, onDismiss: finishRestoreAccess)' in view
assert '.sheet(isPresented: $isExportOptionsPresented, onDismiss:' in view
assert 'pendingExportRequested' in view
assert 'BackupRestoreFlow.action' in view
assert 'pendingRestoreSuccess = true' in view
assert 'pendingRestoreSuccess = false\n      statusMessage = "バックアップから復元しました。"' in view
password = Path('App/BackupRestorePasswordView.swift').read_text()
assert 'let failure = await onRestore(value)' in password
assert 'if let failure' in password
export = Path('App/BackupExportOptionsView.swift').read_text()
assert 'BackupEncryption.isAcceptableNewPassword' in export
assert 'パスワードは8文字以上' in export
weekly = Path('App/WeeklyBackupPasswordView.swift').read_text()
assert '以前の暗号化していないバックアップは、入れ替わるまで書き出し先に残ります' in weekly
assert 'isAcceptableNewPassword' in weekly
backup = Path('App/BackupPackage.swift').read_text()
assert 'MemoraRestore-' not in backup
assert 'downloadUnavailable' in backup and 'NSFileCoordinator' in backup
workspace = Path('App/ProjectWorkspaceBackup.swift').read_text()
assert 'MemoraWorkspaceRestore-' not in workspace
assert 'BackupSecureStorage.withSession' in workspace
secure = Path('App/BackupSecureStorage.swift').read_text()
assert 'cleanupStale' in secure and 'MemoraRestore-' in secure and 'MemoraWorkspaceRestore-' in secure
idle = Path('App/BackupIdleTimer.swift').read_text()
assert 'UIApplication.shared.isIdleTimerDisabled' in idle
assert 'defer' in idle and 'previousValue' in idle
assert view.count('BackupIdleTimer.run') == 4
assert 'let kind = try await BackupIdleTimer.run' in view
assert 'try await model.restoreBackup(from: url, password: password)' in view
assert 'BackupLockFailure.userMessage' in view
assert 'presentRestorePassword' not in password and 'BackupIdleTimer' not in password
lock = Path('App/BackupLockFailure.swift').read_text()
assert '画面がロックされたため止まりました。ロックを解除して、もう一度お試しください。' in lock
print('Backup UI/flow source checks: PASS (security scope before detection, sheet dismissal sequencing, inline password retry, min length, legacy copy, protected temp locations, idle timer scoped to processing, lock guidance)')

#!/usr/bin/env python3
"""Verify the review-fix wiring that unit fixtures cannot observe on a host."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(relative):
    return (ROOT / relative).read_text()


# C-1: chunk transcription is begun at capture start and cancelled on discard/failure.
chunk = read("App/RecordingChunkTranscription.swift")
assert "guard RecordingChunkTranscriptionFeature.isEnabled" in chunk
assert "memora.recording.transcribeWhileRecording.experimental" in chunk
capture = read("App/MemoraModel+Capture.swift")
assert "RecordingChunkTranscription.shared.begin(recordingID: recordingID" in capture
assert capture.count("RecordingChunkTranscription.shared.cancel(recordingID:") >= 2
finalization = read("App/MemoraModel+RecordingFinalization.swift")
assert "RecordingChunkTranscription.shared.finish(" in finalization
assert "chunkSessionHandedOff = true" in finalization

# C-2: reserve the automatic summary before speaker analysis and skip it while analysis runs.
processing = read("App/MemoraModel+Processing.swift")
start = processing.index("if automaticallyAnalyzesSpeakers, SpeakerModelAssets.isInstalled {")
end = processing.index("} else {", start)
block = processing[start:end]
assert block.index("enqueueAutomaticSummaryIfNeeded") < block.index("await self.analyzeSpeakers(id)")
assert "resumePendingSummariesIfNeeded()" in block[block.index("await self.analyzeSpeakers(id)"):]
background = read("App/MemoraModel+BackgroundSummary.swift")
assert "speakerAnalysisIDs.contains(job.meetingID)" in background

# C-4: one confirmation (the existing approval card); no preflight sheet remains.
assert not (ROOT / "App/PresentationPreflight.swift").exists()
assert "requestPresentationPreflight" not in read("App/MemoraModel+AgentTools.swift")
assert "PresentationPreflight" not in read("App/ContentView.swift")
tools = read("App/MemoraModel+AgentTools.swift")
assert 'lines.append("目的: ' in tools and 'lines.append("対象: ' in tools

# C-5: imported, restored and recovered audio explicitly use complete protection.
import_source = read("App/MemoraModel+Import.swift")
backup = read("App/BackupPackage.swift")
recovery = read("App/MemoraModel+RecordingRecovery.swift")
media = read("App/MediaFiles.swift")
assert "MediaFiles.protectFinalizedRecordings" in import_source
assert "MediaFiles.protectFinalizedRecordings" in backup
assert "MediaFiles.protectFinalizedRecordings" in recovery
helper = media[media.index("static func protectFinalizedRecordings"):media.index("static func prepareProtectedDirectory")]
assert "FileProtectionType.complete]" in helper
assert "completeUntilFirstUserAuthentication" not in helper

# C-6: weekly export copies off the main actor, coalesces runs, rebuilds stale bookmarks and backs off.
status = read("App/BackupStatus.swift")
policy = read("App/BackupSchedulePolicy.swift")
for token in ["activeExport", "Task.detached", "bookmarkDataIsStale", "WeeklyBackupFiles.copyAndPrune", "lastAutoExportFailureAtKey", "failureRetryInterval"]:
    assert token in status, token
assert "enum WeeklyBackupFiles" in policy and "static func prune" in policy

# C-7: Home hides the reminder for an empty store and opens the destination directly.
home = read("App/HomeView.swift")
assert "hasRecords: !model.isEmpty" in home
assert "model.openBackupSettings()" in home
assert "model.openSettings(.aiModel)" in home
navigation = read("App/MemoraModel+SystemNavigation.swift")
assert "settingsPath = [.category(.data), .backup]" in navigation
settings = read("App/SettingsView.swift")
assert "NavigationStack(path: $model.settingsPath)" in settings
assert "case .backup:" in settings

# C-8: a recording-notification tap with no live/unsaved recording just opens Home.
notification = read("App/RecordingNotificationScheduler.swift")
function = notification[notification.index("func openRecordingFromNotification()"):]
assert function.count("isCapturePresented = true") == 1
assert "selectedTab = .home" in function

# C-9: interactive hidden input, key never in argv, and app guidance names the env fallback.
claude_key = read("bridge/src/claudeKey.js")
assert "export function promptHiddenKey" in claude_key
assert 'spawnSync("security", ["-i"]' in claude_key
assert "-X ${hex}" in claude_key
assert '"-w", key' not in claude_key and '"-w", key,' not in claude_key
assert "await saveClaudeKey()" in read("bridge/src/main.js")
assert "ANTHROPIC_API_KEY" in read("App/BridgeStore.swift")
assert "ANTHROPIC_API_KEY" in read("App/BridgeSettingsView.swift")
readme = read("bridge/README.md")
assert "node src/main.js claude-key set" in readme and "ANTHROPIC_API_KEY" in readme

# D: measured footer travel, smooth top restore and capture fade before overlap.
root = read("App/RootTabView.swift")
assert "tabBarTravel" in root and "RootTabCollapsingFrost(state: rootTabScroll, travel: tabBarTravel)" in root
assert "onGeometryChange(for: CGFloat.self) { $0.size.height }" in root
chrome = read("App/RootTabCollapseChrome.swift")
assert "var travel: CGFloat = RootTabBar.layoutHeight" in chrome
assert "progress * travel" in chrome
assert "captureOpacity(progress: progress, extensionWidth: extensionWidth, gap: MemoraSpacing.sm)" in chrome
state = read("App/RootTabScrollState.swift")
assert "restoreToExpanded()" in state and "startSettle(to: 0)" in state
assert "collapseProgress = 0" not in state[state.index("func scrollChanged"):state.index("func reset()")]
assert "captureOpacity" in read("App/RootTabScrollCollapse.swift")

print("check-review-fixes: PASS; C-1..C-9 and D-1..D-3 wiring, single approval confirmation, complete protection calls, off-main backup copy/backoff/bookmark, direct Settings routes, notification fallback, stdin-only Claude key storage and measured footer travel")

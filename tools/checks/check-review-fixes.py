#!/usr/bin/env python3
"""Verify the review-fix wiring that unit fixtures cannot observe on a host."""
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[2]


def read(relative):
    path = ROOT / relative
    text = path.read_text()
    if "+" not in path.stem:
        for extra in sorted(path.parent.glob(path.stem + "+*.swift")):
            text += "\n" + extra.read_text()
    return text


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

# Review #2 item 1: speaker alignment/body edits refresh only an unstarted
# automatic reservation, atomically with the transcript.
speakers = read("App/MemoraModel+Speakers.swift")
assert "refreshAutomaticSummaryReservationAfterSpeakerAnalysis" in speakers
assert "saveMeetingRefreshingAutomaticSummary" in speakers
assert "originalTranscript" in speakers
assert "isStoreWritable()" in speakers
for token in [
    "automaticSummaryReservationRefresh",
    "cloudDisclosureConfirmed",
    "requiresUserRetry",
    "attemptStartedAt",
    "StorageKey.pendingSummaryJobs",
    "RecordAccessPolicy.allows(meeting.effectivePrivacy, purpose: .cloudAI)",
    "SummaryJobFingerprint.make(withoutTranscriptChange) == oldFingerprint",
]:
    assert token in background, token

# Review #2 item 2: OpenCode V2 API limits, V1 multiline parsing and
# summary-bounded output reservation.
opencode = read("bridge/src/agents/opencode.js")
for token in [
    'API_MODEL_PATH = "/api/model"',
    '"api"',
    '"--server"',
    "OPENCODE_SERVER_PASSWORD",
    "limit.input",
    "parseOpenCodeApiModels",
    "filterOpenCodeLimits",
    "stopChildProcess",
    "parseOpenCodeModels",
]:
    assert token in opencode, token
_fixture = json.loads(read("bridge/test/fixtures/opencode-models-v2.6.5.json"))
assert "source" in _fixture and len(_fixture["data"]) == 39
assert all(set(item) <= {"id", "providerID", "enabled", "limit"} for item in _fixture["data"])
assert any("input" in item["limit"] for item in _fixture["data"])
registry = read("App/ModelCapabilityRegistry.swift")
assert "summaryOutputReservationLimit = 16_384" in registry
assert "128_000" not in registry
assert "min(capability.maximumOutputTokens, summaryOutputReservationLimit)" in registry

# Review #2 item 3: streaming rechecks authorization and the deadline, then
# cancels the remote job with the explicit reason.
runner = read("App/BridgeJobRunner.swift")
_stream = runner[runner.index("private static func streamJobEvents"):runner.index("private static func handleCancellation")]
for token in ["authorize", "deadline", "session.invalidateAndCancel()", "cancelRemote(reason: .contextRevoked", "cancelRemote(reason: .timeout"]:
    assert token in _stream, token
assert "defaultDeadline: TimeInterval = 17 * 60" in runner

# Review #2 item 4: macOS-only Bridge tests skip with a reason elsewhere.
bridge_tests = read("bridge/test/bridge.test.js")
assert bridge_tests.count('process.platform !== "darwin"') >= 2
assert bridge_tests.count("t.skip(") >= 2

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
assert 'emptyHomeOption("AIを設定"' not in home
assert "Task { await model.performCaptureMenuAction(.recording" in home
navigation = read("App/MemoraModel+SystemNavigation.swift")
assert "settingsPath = [.category(.data)]" in navigation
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
assert "tabBarTravel" in root and "RootTabCollapsingFrost(state: rootTabScroll, travel: tabBarTravel," in root and "lettingColorThrough:" in root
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

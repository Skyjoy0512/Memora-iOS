# Memora — open improvements and deliberate deferrals

Updated 2026-12-19. Historical daily progress was removed from the working tree
and remains in Git history. This file records only current open items, deliberate
deferrals and pointers to the canonical decision documents.

## Current implementation status

- Product quality refinement and B — Flow intelligence motion are enabled and
  verified on the host/simulator evidence recorded in `docs/native-polish/`.
- Native Quality standard is now consolidated in `docs/NATIVE_QUALITY.md`.
  Architectural/security boundaries are in `docs/ARCHITECTURE.md`.
- Autonomous QA environment (2026-12-19): Bitrig Simulator Use operates the
  built-in simulator (AX tree, touch/drag/scroll/type, screenshots/recording,
  appearance/text/accessibility settings, run logs); the existing `tests/` E2E
  runner works on a dedicated Xcode simulator with a Bitrig-built app after the
  CoreSimulator version match was restored; `tools/checks/run-qa-mode.py` and
  `tools/checks/visual_regression.py` provide Quick/Standard/Full planning,
  evidence output and reviewed-baseline screenshot comparison. Details and
  limits are in `docs/QUALITY_TESTING.md`.
- Ask AI 2.0, adaptive structured summaries, workspace/project photos with OCR,
  recording recovery/originals, on-device transcription, Gmail/Notion read/export,
  calendar preview, resident agents, Marketplace discovery, Bridge/MCP hardening
  and security findings fixes are implemented as described in their domain docs
  and `docs/ARCHITECTURE.md`. They are not claims of real-account or device
  verification.

## Deliberate deferrals

- **Journal**: no main tab, daily timeline, recap, health review, location
  logging or calendar display. Stored `LifeLogEntry` data stays readable,
  editable, backed up and restored in `JournalArchiveView`; automatic location
  collection stays off.
- **Live voice conversation**: hidden normally
  (`FeatureFlags.isLiveConversationEnabled` false); retained behind
  `DEBUG && MEMORA_ENABLE_LIVE_CONVERSATION` with local Japanese model,
  SpeechAnalyzer recognition and PCM TTS. See `docs/LIVE_CONVERSATION.md`.
- **Calling**: hidden (`FeatureFlags.isCallingEnabled` false); provider/TURN token
  server not connected. Keep `UnconfiguredCallingService` honest.
- **Unconnected services**: cloud storage, ChatGPT MCP screen, Google Drive,
  on-device Whisper, StoreKit purchase, Google/e-mail sign-in, team cloud backend,
  media sync and community Marketplace until configured/deployed. The UI says
  unavailable; never create a placeholder success.
- **Intelligence Layer**: no model extraction path and not read by Ask AI,
  Meeting Brief, Person context or agents. Folder overview/detail is on-device;
  do not assign an LLM quality score. See `docs/ARCHITECTURE.md`.
- **Project workspace photo search**: local Vision OCR up to 30 unread photos on
  open; failed photos stay unread. CLIP embeddings, tags/location indexing and
  real-time CRDT editing are intentionally deferred; shared editing remains
  CloudKit-style snapshots/manual packages.
- **Summary performance**: area preparation/first-part pipeline candidates are
  behind flags/research; no claim of 60-second summary or real API token/cost
  reduction until measured. See `docs/AUDIO_CLOUD_OPERATIONS.md` and Git history.
- **Bridge scale**: 5,000-item cap is verified; 10k/50k remote benchmarks and live
  second-Mac offline reconnect are not run.

## Proposals awaiting approval

- **Transcript search and original-text access (menu-based proposal)**:
  transcript search and the `読みやすく表示` toggle were removed from the normal
  record screen on 2026-12-16 at the user's explicit request (commit `12566659`);
  rows now show `TranscriptReadability.cleaned` by default and editing opens the
  original text. Do not restore visible tab controls without approval. To keep
  the normal surface quiet while recovering those capabilities, the proposed
  next step is to add two conditional entries to the record detail's existing
  `その他` menu when the transcript is non-empty: (1) `文字起こしを検索…` opens a
  native search sheet with query, match count, next/previous navigation and
  scroll/highlight to the matching transcript line; (2) `原文を表示` opens a
  read-only original-text view (selectable/copyable, with optional transient
  line reveal) so cleaned speech remains the default without losing raw access.
  The menu state is ephemeral, does not add a permanent header/toolbar control,
  preserves edit-original behavior and requires explicit UI approval before
  implementation.

## Verification gaps / follow-ups

- **Resolved 2026-12-19**: the previous Xcode 27.3/CoreSimulator `1174.21`
  mismatch (`simctl` timed out) was cleared without OS/Xcode/runtime/signing or
  admin changes; CoreSimulator now reports `1215.3` matching `simctl`.
  `xcrun simctl` and `xctrace` work and the existing deterministic `tests/` E2E
  runner operates on a dedicated iPhone 18 Pro Max simulator. `idb` remains
  absent and `Project.json` has no XCTest target, so native XCUITest/
  `performAccessibilityAudit` are still not a supported runner path; see
  `docs/QUALITY_TESTING.md` for commands, environment limits and artifacts.
- **Device Pending** (no test-dedicated iPhone assumed; physical device
  operations require the user's explicit permission): real recording/audio
  session/background recovery, microphone and speech recognition quality, Live
  Activity/widget, QR camera and Omi Bluetooth, HealthKit/permissions,
  VoiceOver speech/rotor, real keyboard/IME, Dynamic Type on device, Reduce
  Motion/Transparency/Increase Contrast on device, GPU/thermal/battery/FPS
  measurements, on-device transcription performance and StoreKit/sign-in.
- **Simulator E2E limits (2026-12-19)**: `tests/capture-audio-picker.e2e.ts` is
  `Blocked` in the Xcode simulator runner — after the out-of-process document
  picker Cancel, the e2e accessibility bridge returns only an empty 3-node app
  scene; an `app.open()` reattach fallback was tried and still failed (partial
  sheet tree led to a microphone alert). The same cancel flow was verified
  manually in the built-in simulator (returns to Home with menu/plus visible).
  This test is not counted as a pass. Only the selected deterministic journeys
  listed in `docs/QUALITY_TESTING.md` were rerun; legacy E2E files that still
  encode the pre-Home-default IA, old Omi pairing copy or retired recording
  controls remain unupdated drift and are not counted as passes.
- Real external services (AI providers, Gmail/Google/Notion/Calendar/CloudKit,
  paid API comparisons) require explicit credentials/permission and are not run
  automatically. Keep fixture/mock-based checks clearly labelled as such.
- Docs cleanup: keep the surviving canonical docs linked and protected;
  historical artifacts live in Git history rather than the working tree.

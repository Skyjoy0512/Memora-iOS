# Memora — open improvements and deliberate deferrals

Updated 2026-12-16. Historical daily progress was removed from the working tree
and remains in Git history. This file records only current open items, deliberate
deferrals and pointers to the canonical decision documents.

## Current implementation status

- Product quality refinement and B — Flow intelligence motion are enabled and
  verified on the host/simulator evidence recorded in `docs/native-polish/`.
- Native Quality standard is now consolidated in `docs/NATIVE_QUALITY.md`.
  Architectural/security boundaries are in `docs/ARCHITECTURE.md`.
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

## Verification gaps / follow-ups

- Local Xcode/CoreSimulator mismatch blocks the touch E2E runner and XCUITest
  audit in this environment; see `docs/QUALITY_TESTING.md` for exact commands and
  the current blocker. Re-verify when the runtime is repaired.
- Physical-device checks remain outstanding for: real recording/audio session/
  background recovery, microphone and speech recognition, Live Activity/widget,
  QR camera and Omi Bluetooth, HealthKit/permissions, VoiceOver, real keyboard/
  IME, Dynamic Type on device, Reduce Motion/Transparency/Increase Contrast,
  GPU/thermal/battery/FPS measurements and StoreKit/sign-in.
- Real external services (AI providers, Gmail/Google/Notion/Calendar/CloudKit,
  paid API comparisons) require explicit credentials/permission and are not run
  automatically. Keep fixture-based checks labelled as fixtures.
- Docs cleanup: keep the surviving canonical docs linked and protected;
  historical artifacts live in Git history rather than the working tree.

# Design review

Date: 2026-12-14
Reviewer: OpenCode (DeepSeek V4.1 Flash 1017) with the Memora design skill.

2026-12-16 follow-up: [Native Experience & Repository Consolidation](NATIVE_EXPERIENCE_CONSOLIDATION_2026_12_16.md).
The canonical quality standard is now [`../NATIVE_QUALITY.md`](../NATIVE_QUALITY.md).

## Priority screens

### Home

Purpose: what is coming up and the minutes already left behind. The calendar
invitation, sample notice, and minute rows are distinct. It is not a dashboard.

- Kept the native inline title, the calendar card, the sample notice, and the
  reading rows.
- The AX XXXL calendar card now stacks its action below the title instead of
  clipping 「連携する」. The date tile is a fixed 42 pt object.
- The section heading stacks the sort label at AX.
- The floating composer still covers the bottom of the scrolling list; the last
  item can scroll above it. No extra card or hero was added.

Evidence: `after/home-375.png`, `after/home-440.png`,
`after/home-ax-dark-375.png`.

### Library

Purpose: find a folder or file and open it. It is a folder browser, not a
project dashboard.

- Kept the folder list, other views, search, selection, and the composer.
- No new segment or card was added. The folder row's knowledge line now says
  「決定事項と未解決 / 決定1件・確認待ち7件」.
- The sidebar account row is the only new visual; it removes a competing CTA.

Evidence: `after/library-375.png`, `after/library-440.png`,
`after/folder-375.png`.

### Ask AI

Purpose: ask across records and act on the answer. The answer is the content,
not the AI.

- The knowledge suggestion uses a history glyph, not a brain.
- The empty state keeps the static faint mark and the suggestions. At AX, only
  two suggestions show and the gap is fixed so no row is half-hidden.
- The composer, model sheet, attachment sheet, citations, and streaming surface
  were not restructured.

Evidence: `after/askai-375.png`, `after/askai-ax-dark-375.png`.

### Record detail, note and transcript

Purpose: read the summary, transcript and evidence; edit where it is read.

- The floating 「AIに編集を指示」 capsule covered the summary and transcript text.
  It is now a pencil action in the record toolbar. It is shown only for the
  summary (when editable) and notes, never for the transcript.
- The notes tab no longer repeats a body heading 「ノート」 below the tab label.
- The reading surface is unobstructed; the composer remains the only floating
  control.
- The AI edit composer still opens from the pencil and returns to the same
  record; cancel restores the composer.

Evidence: `after/record-375.png`, `after/note-375.png`,
`after/transcript-375.png`, `after/summary-375.png`.

### Marketplace

- The top leading glass held both an X and a hamburger. Only the X remains;
  the sidebar is one action away after closing, and the header no longer asks
  the person to choose between two navigation controls.
- The connector rows, official logos, plus actions and bottom search are
  unchanged.

Evidence: `after/marketplace-375.png`.

### Tasks

- The incomplete/completed picker, filter menu, plus action, completion circle
  and task rows are native and readable. No layout change.
- The completion circle is an independent 44 pt control; the text opens editing.

Evidence: `after/tasks-375.png`.

### Journal archive

- Rows now show a chevron and an accessibility hint, so the stored entry reads
  as openable rather than static text.
- The settings footer and archive explanation no longer narrate that the tab
  was removed; they state what is readable, what ended, and that the data is
  kept and backed up.

Evidence: `after/journal-archive-375.png`, `after/journal-settings-375.png`.

### Documents and People

- Documents is a native list: title, kind/date/folder metadata, optional
  preview, chevron. No cards or extra explanation.
- People is a native list: initial avatar, name, record count and latest date.
  The add and search actions are in the toolbar. No redesign was needed.

Evidence: `after/documents-375.png`, `after/people-375.png`.

### Auth

- The local continue capsule, Apple button, blocked Google button, legal links
  and close control remain readable. No new provider is implied.

Evidence: `after/auth-375.png`.

### Record detail and note

Purpose: read the summary, transcript, and evidence; edit where it is read.

- No visual change in this pass. Existing reading width, line spacing, and
  inline editing are preserved.
- AX and VoiceOver for this surface are Not Run.

### Knowledge

Purpose: see what was decided, what is unresolved, and the evidence.

- The abstract 「知識」 heading became 「決定事項と未解決」.
- The brain glyph became a checklist; the change-history suggestion uses a
  history glyph.
- Row metadata no longer says both 「確認待ち」 and 「要確認」. A disputed item
  says 「要確認」; an ordinary unreviewed item says 「未確認」; a confirmed item
  says 「確認済み」.
- The detail title is the item kind, so the kind is not repeated in a section
  header.
- Evidence rows, audio citations, status, and review state remain.

Evidence: `after/knowledge-375.png`.

### Bridge

Purpose: connect a Mac-side agent, then see what is shared and what can run.

- Pairing: QR is the primary action; manual fields are behind a disclosure.
- Connected: 接続先 / 状態 / 最終接続 / 共有データ / 最終同期, with URL and
  version under 接続情報.
- Offline: `未確認` or `応答なし`, a plain explanation, and a statement that
  local records remain.
- 「エージェントとモデル」 shows the registered count when capabilities are
  unavailable, instead of a misleading 0.
- Security text remains: certificate pinning, short-lived code, no HTTP.

Evidence: `after/bridge-pairing-393.png`,
`after/bridge-connected-offline-375.png`,
`after/bridge-sharing-on-375.png`, `after/bridge-sharing-off-375.png`.
Sharing off keeps a visible 削除待ち state, the offline caveat and the retry;
it never claims the Mac copy is physically erased.

### Settings

Purpose: find a setting, native Form rows, no implementation console.

- Root duplicate 「アカウント / アカウント」 became 「アカウント /
  サインインと同期」.
- The sidebar footer now leads to Settings with a full-row target.
- 「0件オン」 and 「BYOKのみ」 were replaced with 「オン・0件」 and 「未設定」.
- The settings topic list and native Form sections are unchanged.

Evidence: `after/settings-375.png`.

### Marketplace

- Detail screens use the native back control when pushed; the custom close
  remains for the sheet presentation.
- No card grid or AI-SaaS template was introduced.

## Cross-screen findings

| Finding | Severity | Action |
|---|---|---|
| Brain icon for decisions/memory | Warning | Replaced with checklist/history/note |
| Abstract 「知識」 heading | Warning | Replaced with concrete wording |
| Sidebar CTA competing with Settings | Blocker for IA | Removed; Ask AI header keeps new chat |
| Offline Bridge showed 「確認中…」 forever | Blocker (false state) | Added explicit offline state |
| Fixed UI text at AX | Blocker (a11y) | `memoraFont`/text styles; tile exception |
| Clipped calendar CTA at AX | Blocker | Vertical layout at accessibility sizes |
| Hidden back on pushed screens | Blocker (gesture) | Conditional/system back |
| Half-hidden third suggestion at AX | Warning | Two suggestions at AX |
| Task board / journal plain VStack | Warning | Changed to lazy stacks |
| Floating AI edit capsule covered reading text | Blocker | Moved to the record toolbar |
| Duplicate 「ノート」 heading | Warning | Removed |
| Marketplace had X and hamburger together | Warning | X only |
| Journal archive rows had no open affordance | Warning | Chevron + hint |
| Library folder title squeezed at AX | Blocker | Cover above text at AX |
| Home folder metadata truncated at AX | Warning | Wraps at AX |

## Protected and unchanged

- Monochrome symbol, wordmark, app icon, and palette.
- Three tabs and the Liquid Glass lens.
- Recording start/stop, live meter, and sheet.
- Ask AI composer, model/attachment sheets, citations, streaming.
- Approved Figma sheet geometry.
- Knowledge/evidence model and access policy.
- Bridge TLS, token, sharing, MCP boundaries.

## 2026-12-19 Autonomous QA follow-up

Reviewer: OpenCode (configured `opencode-go/deepseek-v4.1-flash`) with the
Memora design skill.

- Capture sheet action buttons had lost explicit accessible labels/hints after
  the sheet redesign; VoiceOver read title and subtitle as one long button name
  and existing accessible-name journeys broke. Restored
  `.accessibilityLabel(action.title)` and
  `.accessibilityHint(action.subtitle ?? "")`; visual layout is unchanged.
  Verified with `tests/capture-menu-layout.e2e.ts` and the built-in simulator.
- Ask AI new-chat suggestion rows could take taps or VoiceOver focus while still
  transparent. Added `allowsHitTesting(isRevealed)` and
  `accessibilityHidden(!isRevealed)`; normal-motion reveal frames show the rows
  arriving from the bottom upward, Reduce Motion reveals immediately, and the
  Ask AI suggestion E2E passed.
- `MeetingTranscriptContent` now gets its playback index from
  `TranscriptActiveSegmentIndexCache`, which compares segment ids/timestamps
  (including NaN bit patterns) and rebuilds only on change. Host checks cover
  reuse, speaker/text edits, timestamp/id/reorder/remove/append and disabled
  mutation with no stale active segment.
- Status-bar/transparency audit: scrolled Home, record detail summary and
  transcript, Tasks, Documents, People, Marketplace, Settings and dark detail
  captures show navigation material continuous through the status bar with no
  text overlap or unreadable contrast. The 375/393/440 pt Light/Dark visual
  baselines cover the primary empty Library, Ask AI and Settings surfaces. No
  visual change was required.
- E2E sync: Skip uses the semantic control with a retry; unpinned detail tabs
  scroll back into view at accessibility sizes; archive checks use
  `readMeetings`; sample/archive flows navigate the current folder browser and
  Home timeline. `summary-polish` now writes through `writeMeetings`, and
  `summary-recovery` taps the readable stored row after relaunch (the draft is
  restored when the editor opens), matching the archive and readable-transcript
  behavior. The existing E2E suite now runs on a dedicated Xcode simulator
  with the Bitrig-built app. Native document-picker cancellation was verified
  manually in the built-in simulator after the XCTest driver detached on close;
  `capture-audio-picker.e2e.ts` remains Blocked there after two attempts
  (empty 3-node AX scene, then an `app.open()` reattach that exposed only a
  partial tree and a microphone alert) and is not counted as a pass.
- QA tooling found during the actual Standard run: `run-qa-mode.py` now parses
  the Bitrig JSON block with `raw_decode` (it had rejected valid output that
  appended log lines after the JSON), and the visual manifest ignores the
  OS-drawn bottom home-indicator strip (440/393) without changing baselines.
  Standard exited 0 with 8 Verified / 0 Failed / 0 Blocked / 1 Device Pending;
  all 11 Full-mode E2E files (28 tests) plus the Quick smoke passed on the
  final Debug build. A monolithic `--mode full` run then exited 0 with
  11 Verified / 0 Failed / 0 Blocked / 1 Device Pending: 12/12 host suites,
  Debug and Release simulator builds, Quick smoke 1 + Full E2E 28 tests,
  18/18 visual baselines across 375/393/440 pt and a clean leak scan.
- Remaining: physical-device checks (recording/Audio Session, Bluetooth, Live
  Activity, haptics, Face ID, thermal/battery/GPU/FPS, on-device transcription),
  real VoiceOver speech/IME, and real external services are `Device Pending` or
  `Not Run`; no paid API or model calls were used.

## 2026-12-19/20 Pre-release QA follow-up

Reviewer: OpenCode (configured `opencode-go/deepseek-v4.1-flash`) with the
Memora design skill.

- Visual regression expanded from 3 empty surfaces / 18 baselines to 16
  surfaces / 96 reviewed baselines (375/393/440 pt × Light/Dark):
  Library empty and populated, folder detail, meeting summary, transcript,
  notes, search results, tasks, documents, people, marketplace, auth screen,
  Ask History and capture menu. Captures use real navigation and the explicit
  DEBUG screen-review sample set. Sample dates are fixed to 2026-11-20 so the
  review surfaces do not change with today's calendar; no visual hierarchy or
  copy changed. All 96 captured surfaces were inspected at each width; no
  clipped text, unintentional truncation, overlapping chrome or unreadable
  contrast was found. Dynamic states (live recording, streaming, keyboard,
  processing failures) remain covered by interaction E2E and manual QA rather
  than pixel baselines.
- **Fixed P1 UX**: opening sign-in from Settings (`showsClose: false`) hid both
  the close X and the local 「このiPhoneで続ける」 control, leaving swipe-down as
  the only exit. `AuthView` now always shows the on-device continuation control;
  `screen-polish`'s old copy expectation is stale, the current flow and the
  visual baselines cover visibility and dismissal, and the presentation check
  guards the overlay contract.
- Release hygiene (no visual change): DEBUG screen-review sample injection and
  debug reset helpers are excluded from Release-active code; the new
  `release-readiness` host suite scans Release-active Swift and configuration.
- Tooling: auto QA mode now resolves changes from explicit base / last verified
  / CI / parent and promotes high-risk production edits; visual comparison fails
  closed when a width is missing; one XCTest runner-preparation timeout is
  retried and recorded without retrying assertion failures.

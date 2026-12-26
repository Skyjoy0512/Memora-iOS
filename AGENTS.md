# AGENTS.md — Memora

SwiftUI app for iPhone (iOS 26 deployment target, built against the iOS 27 SDK).
App sources live in `App/`, configuration in `Project.json`, and the canonical
docs are listed below.

## Git workflow (mandatory)

- `main` is the only long-lived branch and the only one that is pushed. Outside
  the parallel plan below, develop directly on it and create no other branches.
- **Parallel lanes (permitted by the user on 2026-12-26 for the renewal in
  `docs/renewal/`)**: one Bitrig conversation per lane, each in its own Git
  worktree and simulator, starting from the base commit on `main`. A lane may
  commit locally in its worktree. It edits only files its row in
  `docs/renewal/owners.json` owns (`python3 -B docs/renewal/check_owner.py
  --lane <name>`), never pushes, never touches another worktree, and removes
  nothing that belongs to someone else.
- Lanes return to `main` one at a time, in the closing step: integrate, build,
  run that lane's checks, commit, then the next one. When `docs/renewal/` is
  deleted this permission ends with it.
- Never force-push, rewrite history or run a destructive reset. Keep
  `origin/main` and `github/main` consistent with local `main`. Use an existing
  commit or tag as a restore point.
- Preserve uncommitted user changes. If `main` diverges from a remote, inspect
  the difference and resolve it safely before committing or pushing.
- Before committing, verify the checkout: `main`, or your own lane's worktree.

## Shared agent rules

- When a repository contains `AGENTS.md`, read it before making changes and
  follow it as the repository-specific source of truth.
- Keep credentials, tokens, and private keys out of chat, logs, commits, and
  generated files.
- Preserve unrelated user changes and verify relevant changes before reporting
  completion.
- Use the currently configured OpenCode/DeepSeek model unless the user asks for
  another; never fabricate a model ID, validation result or external fetch.

## Canonical documents

Read only what the task needs; do not duplicate these rules in new files.

| Topic | Source |
| --- | --- |
| Current IA, visual system, copy and approved layouts | `DESIGN.md` |
| Native UI, Liquid Glass, interaction, motion, haptics, reading, accessibility, performance, anti-slop, UI DoD | `docs/NATIVE_QUALITY.md` |
| Local data, privacy/security, AI/Bridge/MCP, feature flags and known gaps | `docs/ARCHITECTURE.md` |
| Host/simulator/device checks, execution modes, evidence levels, artifact policy and environment limits | `docs/QUALITY_TESTING.md` |
| Current open items and deliberate deferrals | `docs/IMPROVEMENT_BACKLOG.md` |
| Workflow/phase status | `docs/OPENCODE_IMPLEMENTATION.md` |
| Codex/OpenCode supervisor workflow | `docs/CODEX_OPENCODE_WORKFLOW.md` |
| Figma MCP workflow | `docs/FIGMA_FIDELITY_WORKFLOW.md` |
| Security audit findings to preserve | `docs/security/SECURITY_MEMORY_FINDINGS.md` |
| Brand assets/contracts | `docs/BRANDING.md`, `docs/brand/` |
| Third-party licences/attribution | `docs/THIRD_PARTY.md`, `App/Resources/` |
| Design review evidence and decisions | `docs/native-polish/` |

Feature-specific contracts remain in their domain docs: Ask AI (`docs/ASK_AI_2_IMPLEMENTATION.md`,
`docs/ASK_AI_PLUGINS.md`, `docs/ASK_AI_CALENDAR_PREVIEW.md`, `docs/ASK_AI_JSON_RENDER.md`),
MCP (`MCP.md`, `docs/AI_PLUGIN_MCP.md`, `docs/MCP_OAUTH.md`), live voice
(`docs/LIVE_CONVERSATION.md`), adaptive summaries
(`docs/adaptive-summary/IMPLEMENTATION.md`, `PROFILES.md`, `REPORT.md`), pricing
(`docs/PRICING.md`), icons (`docs/LUCIDE_ICONS.md`), connectors
(`docs/CONNECTOR_LOGOS.md`), screen samples (`docs/SCREEN_REVIEW_SAMPLES.md`),
audio cloud (`docs/AUDIO_CLOUD_OPERATIONS.md`), Figma mapping
(`docs/UI_FIGMA_MAPPING.md`, `docs/design-refresh/`), presentation audit
(`docs/UI_PRESENTATION_AUDIT.md`).

## Working agreement

- Before changing a screen, shared component, design token, UI copy, navigation,
  motion or an AI writing prompt, load the `memora-design-review` skill and
  follow its priority order. Run `bash tools/checks/run-native-polish-checks.sh`;
  a blocker stops the change, a warning needs a recorded decision, and
  compilation alone is not visual or device validation.
- Change UI, layout or copy only when the request asks for it; otherwise
  optimise/refactor without altering what is on screen.
- Build after every change with `bitrig build` (Debug/Release as appropriate).
  Show app-affecting changes with `bitrig preview -platform iOS` from the Bitrig
  agent session. Never use xcodebuild or `swift test` to bypass Bitrig; use
  `bitrig test` for Xcode test targets (this project has none in `Project.json`).
- Autonomous QA loop: understand the request and existing spec → identify
  impacted screens/tests → implement → affected host/static checks → `bitrig
  build` → install/launch in a dedicated simulator → operate the real UI →
  capture screenshots/logs and evaluate visual/native quality → run related
  regression journeys → fix and re-verify within the two-attempt repair budget →
  review the final diff → commit/push `main`. Do not stop at compilation or host
  tests when an app surface changed.
- Simulator-first, device-optional: use Bitrig Simulator Use
  (`tools.bitrig.simulator_exec`) for built-in simulator operation and the
  existing `tests/` E2E runner (`@e2e-dev/mobile` / agent-device) on a dedicated
  Xcode simulator with a Bitrig-built app. Never use external tools to bypass
  the Bitrig build/preview path. Do not assume a test iPhone exists, do not poll
  for a device, and mark real-device-only checks `Device Pending`; operate a
  physical device only with explicit user permission and never inspect the
  personal apps, photos, contacts, notifications, accounts or data on it.
- Choose the execution mode from the change scope and record the rationale:
  Quick (affected static/logic checks, Debug build, targeted smoke), Standard
  (Quick + related E2E and Light/Dark/responsive/accessibility checks), or Full
  (all host suites, Debug/Release builds, deterministic journeys, visual matrix,
  performance/security fixtures). Prefer `python3 tools/checks/run-qa-mode.py
  --mode auto` or the mode definitions in `docs/QUALITY_TESTING.md`. Fix a
  failed implementation; never delete, disable, skip or weaken a failing test
  to make a run pass. If the same cause fails twice, stop retrying, record the
  cause/attempts/remaining gap, and continue independent work.
- Full host regression: `bash tools/checks/run-quality-checks.sh --output-dir
  <external-new-directory>`. Test logs, screenshots and videos belong in
  external or git-ignored output (never commit user data or credentials); keep
  only minimal reviewed visual baselines/fixtures in Git and never auto-update
  baselines. Follow the retention/cap rules in `docs/QUALITY_TESTING.md`. Keep
  host suites, simulator, device and real-service claims separate with
  `Verified`, `Implemented`, `Blocked`, `Device Pending`, `Not Run`, `Failed`.
  Do not use paid APIs, device farms or new paid services without permission;
  deterministic mock/fixture results are not real-service success.
- When delegating implementation to OpenCode Go, act as supervisor: inspect
  scope and read `docs/CODEX_OPENCODE_WORKFLOW.md`, then invoke
  `/opt/homebrew/bin/python3.12 tools/supervisor/run.py` with a bounded task and
  exact `--allow-file` paths. Use `--apply` only when integrating the passing
  candidate is requested. Review the diff, run task checks and commit only the
  intended files. Never bypass failed gates or exceed two repair attempts.
- No `#Preview` or `PreviewProvider`. One type per file. Comments explain why,
  not what. Prefer `var` for stored struct properties. Use Lucide icons through
  `MemoraIcon` and shared toolbar/feedback components.
- Keep `MemoraModel.swift` to stored state, loading and derived indexes. Add
  behaviour in `MemoraModel+<Domain>.swift` (Capture, Processing, Import, Meetings,
  Tasks, Journal, Trash, Media, Backup, Persistence, …). Update observed derived
  values only when they change.
- In view bodies, compute a filtered/searched list once and pass it down; never
  re-derive per row. Keep fast-ticking values (recording time, playback position,
  streaming tail) in small leaf views.
- Records live in SQLite (`App/LocalStore.swift`); only settings belong in
  `UserDefaults`. Audio/photos are files referenced by relative name
  (`App/MediaFiles.swift`); never inline bytes again. Preserve stored IDs,
  `ProjectWorkspaceTab` raw values and backup compatibility.
- Read `docs/NATIVE_QUALITY.md` before changing interaction, motion, haptics,
  reading/accessibility, performance or UI tests. Its checklist is the UI
  definition of done. Ordinary tasks may integrate with `Device Pending` items
  explicitly listed, but changes touching recording or data loss risk are not
  release-ready until the required device verification is done.

## Non-negotiable product invariants

Full rules and exceptions are in `DESIGN.md`; this is a quick guard against
accidental reversal.

- The app opens on **Home**. `RootTabBar` has four icon-only tabs in order:
  Home, Library, Journal, Ask AI, each with independent `TabView` stacks, Lucide outlined/
  filled glyphs and one moving Liquid Glass selection lens. The tab bar has no
  long-press shortcut menu. No Projects tab, no library segment.
- Library is a folder browser (folders, favourites, unfiled, shared shortcuts,
  files inside folders); search covers matching files across the Library. Keep
  folder-only visibility separate from privacy/workspace access. Folder cards
  and rows lead with a monochrome `FolderIconTile` from the 18 template symbols
  in `MemoraSpace.symbol` (legacy/unknown values show `folder.folder` without
  rewriting stored data; no per-folder colour or cover UI). List rows hide the
  symbol and read the same name, counts, latest update and pin as grid cards;
  the icon picker uses Japanese VoiceOver names.
- A folder opens on **概要** with the visible order 概要・ファイル・チャット・成果物
  while preserving existing `ProjectWorkspaceTab` raw values. The header shows
  the folder symbol, two-line name and counts; the navigation title is hidden
  while the header name is visible and appears after scroll while VoiceOver
  always receives the screen name. The top plus is gone; unique add actions are
  under その他 › 追加 without duplicating bottom capture recording/note actions.
  概要 shows, in order and omitting empty sections, next meeting (calendar
  allowed + matching past record only), up to three tasks (overdue first,
  completable in place), up to three open questions, up to three current
  decisions with sources, up to three subfolders and up to three recent files.
  Task/question/decision headings show pre-limit totals; subfolder and
  recent-file headings carry no count. Subfolder rows push that folder and
  their すべて link switches to Files; recent source files use
  `ProjectSourceThumbnail`. It is cached per data revision from on-device
  records only and never calls AI or a model.
- Source rows/detail show official YouTube/GitHub/Notion/Figma logos only when
  the service is certain (YouTube kind, or Web exact host/real subdomain; never
  from title); thumbnails win, recordings use the waveform glyph, unknown
  sources keep Lucide and logos are not recolored. Operation/navigation/state
  icons stay Lucide.
- Create controls: Library/folder workspaces have Ask AI + plus; other
  reading/management screens have Ask AI only; Marketplace has search. Plus
  opens `CaptureMenuSheet` with recording / audio import / online meeting / 新規
  ノート (recording first, note last; no title/shortcut strip/close header).
  Attachments use a paperclip; capture uses the separate plus.
- The bottom edge is one measured footer ordering playback, shared composer and
  centered tabs. Root scrolling continuously collapses the tab row and capture
  plus toward the composer (about 90pt, display-link settle to nearer side,
  top 8pt restores programmatic/short content, short lists stay expanded,
  bottom bounce ignored); the composer keeps its identity and field width,
  only its background expands into the former capture slot with all four
  corners at one radius, and the trailing action moves with it. `bottomControlsHeight` and
  `bottomContentClearance` stay fixed during scroll. Interaction/VoiceOver use
  the settled state; Reduce Motion uses a short opacity change; Reduce
  Transparency uses an opaque background at the same height. Search/file
  selection/recording detail routes own the bottom edge; keep editor/importer
  identity across tab changes. Ask AI hides the root capture FAB; its plus stays
  inside `QuickAIComposer` (`ai.composer.addMenu`) with the composer's trailing
  action, not in `RootTabView`.
- Ask AI has one switch at the top: **チャット** answers at once in one conversation
  with explicit new chat, plain-text replies (only person messages use
  `aiBubble`) and bounded SQLite resume; **ワーク** holds jobs that are handed over
  and waited for (deep research, documents, scheduled requests). Writes need an
  approval card, citations/tasks/questions are real, and no answer is invented
  when no engine runs. The free allowance for Web検索 and くわしく調べる stays
  「準備中」 until a server exists; a person's own key works today. Sidebar search
  searches the current destination; Ask AI opens its conversation search sheet.
  The recorder status button opens device pairing directly.
- **Journal** is the third tab: one day as one line (`MemoraDayLine`), with day,
  week and month. It reads recordings, calendar events, tasks and stored
  `LifeLogEntry` values that already exist, never invents an entry, and keeps
  everyday life apart from work sharing and ワーク. Automatic location stays off.
  `memora://journal` and App Intents open the tab. Do not delete or fold stored
  journal data without a request. `TasksView` stays in Library's stack. Settings is reached only from the
  sidebar footer gear. Its root has the profile row first (name/photo, sign-in,
  plan, AI credits, corporate license) followed by five link groups: 録音
  (文字起こし・話者と声・録音デバイス), AI (使うAI・要約のしかた・
  Ask AIの記憶とスキル), つながり (連携サービス・ワークスペースと共有),
  このiPhone (表示と触覚・ロックと外部送信・容量とバックアップ・最近削除した項目)
  and サポート (ヘルプ・規約・ライセンス). Right-side values use already-loaded
  model/settings state only, and wrap below titles at AX XXXL. `PrivacyStorageView`
  is linked only from ロックと外部送信 and Help; DEBUG diagnostics stay last.
- Marketplace preserves the four-server/sixteen-tool/24 KiB schema limits,
  reviewed metadata, read-only presets and honest community availability.
- Recording, transcription and summarisation never fill sample content, never
  auto-re-record, keep failures/audio with retry, and refuse voice input while
  recording owns audio. Interrupted recording drafts recover as their own record.
- Intelligence Layer originals stay the source of truth; derived claims require
  resolvable evidence (`KnowledgeEvidenceValidator`), status and review state stay
  separate, confirmed/user-authored values are protected, and extraction jobs
  are not restored from backup.
- External AI/Bridge/MCP rules, privacy boundaries, disabled features and known
  gaps are in `docs/ARCHITECTURE.md`; preserve feature flags and do not invent
  connected accounts, purchases, data or sync.
- Approved Figma work is a specification only when `node.devStatus.type` was
  read as `READY_FOR_DEV` in a read-only `use_figma` call. Never infer approval
  from a name/layout/old prompt. Follow `docs/FIGMA_FIDELITY_WORKFLOW.md` for
  MCP order and evidence rules.

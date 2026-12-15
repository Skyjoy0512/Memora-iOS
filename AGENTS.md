# AGENTS.md — Memora

SwiftUI app for iPhone (iOS 26 deployment target, built against the iOS 27 SDK).
App sources live in `App/`, configuration in `Project.json`, and the canonical
docs are listed below.

## Git workflow (mandatory)

- Develop directly on `main`. Do not create new branches (`feature`, `fix`,
  `review`, `backup`, `agent`, `design`, etc.) or separate worktrees unless the
  user explicitly permits it.
- Apply the same rule to subagents, OpenCode workers and the supervisor. The
  supervisor may validate a candidate in an isolated detached clone, but it
  must never create a branch, push, or apply anywhere except `main`.
- Commit and push to `main` only. Keep `origin/main` and `github/main`
  consistent with local `main`; never force-push, rewrite history or run a
  destructive reset. Use an existing commit or tag as a restore point.
- Preserve uncommitted user changes. If `main` diverges from a remote, inspect
  the difference and resolve it safely before committing or pushing.
- Verify the checked-out branch is `main` before committing.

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
| Host checks, evidence levels and environment limits | `docs/QUALITY_TESTING.md` |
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
- Full host regression: `bash tools/checks/run-quality-checks.sh --output-dir
  <external-new-directory>`. Output must stay outside the repository. Keep host
  suites, simulator, device and real-service claims separate (`Verified`,
  `Implemented`, `Blocked`, `Not Run`, `Failed`).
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
  definition of done.

## Non-negotiable product invariants

Full rules and exceptions are in `DESIGN.md`; this is a quick guard against
accidental reversal.

- The app opens on **Home**. `RootTabBar` has three icon-only tabs in order:
  Home, Library, Ask AI, each with independent `TabView` stacks, Lucide outlined/
  filled glyphs, one moving Liquid Glass selection lens and long-press shortcuts
  using the same lens. No Journal tab, no Projects tab, no library segment.
- Library is a folder browser (folders, favourites, unfiled, shared shortcuts,
  files inside folders); search covers matching files across the Library. Keep
  folder-only visibility separate from privacy/workspace access.
- Create controls: Library/folder workspaces have Ask AI + plus; other
  reading/management screens have Ask AI only; Marketplace has search. Plus
  opens `CaptureMenuSheet` with recording / audio import / online meeting / 新規
  ノート (recording first, note last; no title/shortcut strip/close header).
  Attachments use a paperclip; capture uses the separate plus.
- The bottom edge is one measured footer ordering playback, shared composer and
  centered tabs. Scroll clearance matches it. Search/file selection/recording
  detail routes own the bottom edge; keep editor/importer identity across tab
  changes. Ask AI hides the capture FAB and gives the composer full width.
- Ask AI is one assistant with no mode switch, one conversation with explicit new
  chat, plain-text replies (only person messages use `aiBubble`), bounded SQLite
  resume, approval cards for writes, real citations/tasks/questions, and no
  invented answers when no engine runs. Sidebar search searches the current
  destination; Ask AI opens its conversation search sheet. The recorder status
  button opens device pairing directly.
- The journal archive is reached from Library/`memora://journal`/App Intents;
  `TasksView` stays in Library's stack. Settings is reached only from the
  sidebar footer gear; its root has topic links only.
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

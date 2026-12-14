# AGENTS.md — Memora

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

SwiftUI app for iPhone (iOS 26 deployment target, built against the iOS 27 SDK).
App sources live in `App/`, configuration in `Project.json`, design notes in
`DESIGN.md` and `MCP.md`.

## Working agreement

- Before changing a screen, shared component, design token, UI copy,
  navigation, motion, or an AI writing prompt, load the `memora-design-review`
  skill and follow its priority order. Run
  `bash tools/checks/run-native-polish-checks.sh`; a blocker stops the change, a
  warning needs a recorded decision, and compilation alone is not visual or
  device validation. The skill lives in `.agents/skills/memora-design-review/`.
- When asked to delegate implementation to OpenCode Go, act as the supervisor:
  inspect scope and read `docs/CODEX_OPENCODE_WORKFLOW.md`, then invoke
  `/opt/homebrew/bin/python3.12 tools/supervisor/run.py` with a bounded task
  and exact `--allow-file` paths. Use `--apply` when integrating the passing
  candidate is requested. Review the resulting diff, run task-specific checks,
  and commit only the intended files. Never claim visual/device validation from
  compilation alone. Do not bypass failed gates or exceed two repair attempts.
  After applying changes that affect the app, run `bitrig preview -platform iOS`
  from the Bitrig agent session to update the user's preview.

- Change the UI, layout, or copy only when the request asks for it. Otherwise
  optimise and refactor code without altering what is on screen.
- Build after every change and keep the working tree committed.
- Records live in the SQLite store (`App/LocalStore.swift`); only settings belong
  in `UserDefaults`. Audio and photos are files under the app container, referenced
  from a record by name (`App/MediaFiles.swift`); never inline the bytes again.
- One type per file; comments explain why, not what; prefer `var` for stored
  properties in structs; no `#Preview` or `PreviewProvider`.
- `MemoraModel.swift` holds only stored state, loading and the derived indexes.
  Behaviour lives in `MemoraModel+<Domain>.swift` (Capture, Processing, Import,
  Meetings, Tasks, Journal, Trash, Media, Backup, Persistence, …); add new
  model code to the matching extension. Derived values that screens observe
  (aggregates, journal days, the samples flag) are assigned only when they
  change, so an unrelated edit does not redraw every screen reading them.
- In view bodies, compute a filtered or searched list once (`let` at the top of
  `body`) and pass it down; never re-derive it per row. Fast-ticking values
  (recording time, playback position) are read only in small leaf views.

## Known regressions to avoid

- **Navigation**: the app opens on Home. `RootTabBar` shows three icon-only
  tabs in this order: Home, Library, Ask AI (`RootTab`: ホーム / ライブラリ /
  Ask AI). This is the current information architecture; do not restore a
  separate Projects tab, a middle library segment or a Journal tab. Use
  outlined Lucide glyphs and their filled variants for selection. A single
  moving Liquid Glass lens marks the selection and clips the filled glyph at
  its edge; there is no outer bar capsule and no full-width material behind
  the row. Tap, drag, hold, and the long-press quick-action menu all use the
  same lens. Keep button names, stable IDs and the selected trait. The
  underlying `TabView` preserves the independent Home, Library and Ask AI
  stacks and the active Ask AI conversation. Keep `RootTab` raw values and
  restoration aliases compatible: `files`/`library` become Library,
  `projects` now means Library, `journal`/`tasks` mean Home. The side menu
  holds Marketplace, Library, Tasks, Documents, People, scoped search and
  Settings. Keep the wordmark static and secondary routes reachable with
  native back navigation. The journal is not a tab: `memora://journal` and its
  App Intent open the stored-entry archive (`JournalArchiveView`) from the
  Library.
- **Create controls**: Library and project workspaces have Ask AI / plus.
  Other reading/management screens have only Ask AI; Marketplace has search.
  Attachments use a paperclip, capture/creation uses the separate plus.
  The plus opens `CaptureMenuSheet` with recording / audio import / online
  meeting / ノート追加 only. Keep recording first and note creation last; the
  sheet has no title, shortcut strip or close-button header. Native sheet
  dismissal and the grabber remain. Do not restore the top-right ＋ or a separate memo FAB.
  Dispatch after dismissal, rechecking the captured LocalImportContext.
  While composing, give Ask AI the full row; hide capture controls without
  unmounting their file importer. The controls stay in a fixed trailing overlay;
  remove their visual menus without animation while composing, never shrink or
  fade the glass. Empty states reuse the full native dialog.
  The create menu and system memo link use ProjectSourceAddSheet in memo mode,
  with drafts scoped to Library/project.
  Note and URL save settle their drafts in the same transaction. Use DraftStore.read
  before enabling new-source editors; an unreadable draft must not be replaced by empty text.
  Project creation stays in the Library's options menu and empty
  state; a folder's new chat stays in its options and chat empty state.
- **Files screen top chrome**: do not drive the navigation bar's visibility from
  a scroll-offset flag. Hiding and showing the bar from that state re-runs
  layout, which is read back as more scrolling and freezes the screen. The
  Library is a folder browser: folders, favorites, unfiled and shared shortcuts,
  and the files inside a folder. Search lists matching files across the library.
  There is no separate Projects list or library segment.
  Items captured inside a folder (`LibraryVisibility.projectOnly`) stay out of
  the ordinary Library list but remain searchable and available to that
  folder's AI. Items captured in the Library stay visible even after they are
  added to a folder. Deleting a folder returns its folder-only items to the
  Library instead of orphaning them. Do not use library visibility as an
  access rule; privacy still comes from `RecordPrivacy` and the workspace.
  Library records omit source icons and align titles, metadata and previews to
  the row's leading edge. Multiple selection puts its mark at the trailing edge
  of the metadata row. Reserve its space before selection. Keep the collection's
  top controls and surrounding rows in place and disable non-selection actions
  while selecting. Moving the collection during native swipe dismissal leaves
  the swiped row at its old position over the new rows.
  Enter and leave selection in one non-animated transaction, including
  `isFileSelectionActive`; do not defer that flag to an `onChange`. The selection
  actions use a capsule-shaped glass bar.
- **Bottom edge**: one measured footer lays out playback, the shared composer
  and the centered tab row in order. Scroll clearance reserves their combined
  height. The composer floats over the content. At the top of the tab row,
  below the composer, a short fade introduces a frosted background that softens
  scrolling content behind the icons. Reduce Transparency uses the canvas color.
  Keep the editor and capture importer identity across changes in tab visibility.
  Search and file selection hide the tabs, composer and capture controls; the
  results or share / move / delete bar own the bottom edge. Hide tabs during
  keyboard interaction and on reading/editing detail routes.
  Record/transcript, source/PDF and document detail pages show only Ask AI at
  full width; keep the capture importer mounted while hiding its visual plus.
  The Ask AI page also hides the capture FAB and gives its composer full width.
  Reading text uses a brief initial opacity reveal without moving layout.
  Streaming answers animate only their bounded arriving tail; never reanimate
  settled history or add per-row reveal to the Library list.
- **Search**: the side menu's Search action searches the current destination.
  Home, Library, Documents, People and the journal archive open
  `ToolbarSearchField`; Marketplace focuses its bottom search capsule. Ask AI
  opens its existing conversation search sheet. The former root search toolbar
  slot belongs to `RecorderStatusToolbarButton`, which opens the device
  selection screen directly (`OmiPairingView`), not the broader external
  recorder settings screen. Battery values come only from the connected
  recorder, never the phone or a fixture. PLAUD and other audio imports remain
  under Settings › 録音と文字起こし › 外部レコーダー.
  While the toolbar field is open (`isSearchActive`), the composer hides and the screen shows only results,
  never the list behind them. Do not bring back an always-visible `.searchable`
  drawer. Picking files on Files (`isFileSelectionActive`) hides the composer
  the same way, so the share / move / delete bar owns the bottom edge.
  Selection from search keeps the field, query and results in place. Dismiss the
  keyboard, pause search input, and return to the same search on cancellation
  or after a successful move or deletion.
- **Marketplace**: `ToolsView` retains the saved Tools destination and opens
  マーケットプレイス from the side menu. It shows an active-item icon strip and
  skill/template/integration rows. Rows open the existing details; section headings
  open each full catalog. Visible content tabs change category without clearing the query, and the floating
  bottom search spans all three catalogs and custom items on the home view;
  category search stays scoped. Creation/import, template management and MCP
  registration remain reachable through native menus and the Settings editors.
  My tools includes used skills, added templates and connected services, never all enabled skills.
  GitHub/Linear presets bind service mentions to reviewed MCP UUIDs and fixed read-only endpoints.
  Keep the four-server, sixteen-tool and 24KiB external-schema limits. Explicit selections over four
  are refused before clearing the composer. Automatic server choice uses local reviewed metadata.
  Community publishing uses the Firebase REST client and server implementation in
  `backend/marketplace`. Until `MemoraMarketplaceURL` and `MemoraFirebaseAPIKey` are
  configured and deployed, show it as unavailable; never fabricate posts or counts.
  Definitions are reviewed before publication. Only the server changes counts;
  additions require a receipt and confirmed local save. Shared definitions never
  grant tool permissions or include meeting/chat data. Connector setup remains
  reachable through Marketplace and Settings. Ask AI's attachment sheet shows
  camera / photos / files / recent photos and Web search; do not restore the
  sources/skills, connectors or other-attachments row. Typed @ keeps source/skill selection.
  Cancelling the attachment sheet restores the keyboard only if it opened from
  the focused composer in the same workspace/conversation. Keep the expanded
  editor stable while its attachment or model sheet is presented; keyboard
  transitions must not compete with composer or parent layout springs.
- **Tasks**: `TasksView` lives inside the Library's NavigationStack (`.tasks`
  route), reached from the side menu, including notification navigation. Keep
  creation, editing and source links reachable.
- **Shared presentation**: record rows reuse LibraryRecordRow and document rows
  reuse DocumentRow. Native Form sections handle preferences/editing. Article
  screens show their type in navigation and the real title once in the body.
  Marketplace management/share actions belong in its toolbar and options menus;
  the bottom owns the primary use/connect action. Person details lead with
  overview/records and disclose supporting evidence, keeping unconfirmed matches
  separately labelled. AI replies expose copy directly and other actions through
  options; active speech always has a direct stop control.
- **Record reading**: keep the stable 記録 navigation title and one body title.
  Participants are an editable text row; summary history/regeneration live in
  options. Pending/recovery states use RecordProcessingStateView without cards.
  A sample suffix in the title replaces the separate sample tag.
- **Folder context**: capture uses `visibleProjectID` from the active navigation
  path, which is empty on the Library list; a folder detail is the only place
  a new recording or source is filed there. Ask AI uses global scope on its tab,
  folder scope on a folder detail, and record scope on a meeting/transcript.
  Shared folders remain read-only.
- **Journal archive**: the journal no longer has a main tab, a create action,
  daily timeline, recap, health review, location logging or calendar display.
  Its stored `LifeLogEntry` records are kept, backed up, restored and read in
  `JournalArchiveView`, opened by `memora://journal` and its App Intent from
  the Library. Existing entries may still be opened, edited and deleted there.
  Do not delete journal data or fold it into Ask AI/folders without the
  person's explicit consent. Automatic location collection stays off;
  previously written inbox records are still imported and retained.
- **Folder workspace**: open on Files with a visible ファイル / チャット / 成果物
  switcher in that order (`ProjectWorkspaceTab.visibleOrder`). Sources stay one
  unified, date-ordered list of recordings, transcripts, web/YouTube, PDF,
  images, notes and files behind its tab when shown; do not split it into
  large per-kind sections. Preserve stored `ProjectWorkspaceTab` raw values
  (`sources`, `images`) for restored selections.

## Intelligence Layer (knowledge)

The originals (`Meeting`, `ProjectSource`, `MemoraDocument`, `MemoraTask`,
`Person`) stay the only source of truth. Derived knowledge is stored as rows
under `memoraKnowledge.v1.*` (`KnowledgeItem`, `KnowledgeEvidence`,
`KnowledgeEvent`, `KnowledgeRelationship`, `KnowledgeExtractionJob`) and is
never a second copy of a transcript, page or audio.

- Never store a derived claim without evidence that resolves to a real
  original, segment, quote, time or page. `KnowledgeEvidenceValidator` decides;
  do not add a second validator.
- Keep `KnowledgeStatus` (business state) and `KnowledgeReviewState` (the
  person's view) separate. An automatic pass may propose a changed value; it
  may not supersede a current one. A confirmed or user-authored value is
  protected.
- Extraction runs after the summary is stored, one job at a time. It must not
  delay or fail recording, transcription or summary. Home rendering makes no
  LLM call.
- Folder moves and renames do not re-extract. Transcript, summary, document
  body and source replacement do (`KnowledgeSourceRevision`).
- Deleting an original removes only knowledge it alone supported; a shared item
  keeps its remaining evidence.
- Derived data inherits the strictest privacy of its evidence
  (`KnowledgeAccessPolicy`). Do not bypass it with a model or a prompt.
- The folder overview uses `KnowledgeProjection`; do not add a second
  aggregation path or duplicate items per folder.
- `Knowledge` is not a main tab. It is a compact folder line, a detail/sheet,
  and later context for Meeting Brief and Ask AI.
- Backup carries `knowledge.json`; jobs are not restored, and no external
  permission resumes from a package.

## Presentation and Figma fidelity

- Treat a Figma node as an official specification only when its Dev Mode
  Ready-for-dev status has been read from `node.devStatus.type` in a read-only
  `use_figma` call. `getDevStatusAsync` does not exist, `get_metadata` does not
  expose the status, and `get_metadata` may also return only the frame without
  its children. Never infer approval from a name, position or old prompt, and
  never adopt an unapproved or archived frame as final.
- Follow `docs/FIGMA_FIDELITY_WORKFLOW.md` for the MCP order: `create_session`
  → read-only `use_figma` (status/geometry) → `get_metadata` (inventory hint) →
  `get_design_context` (`swift`, `swiftui`) → `get_screenshot` →
  `get_variable_defs` → asset export → `get_motion_context` /
  `get_interaction_context`. The design-context screenshot is the visual target;
  the React/Tailwind output is only a structural reference.
- Download real assets into unique `Assets.xcassets` sets. Never ship a Figma
  MCP URL, never paste the full-frame home screenshot as the app background,
  and use the real home screen behind a sheet.
- Use a native `.sheet` for a bottom sheet. Do not wrap a bottom sheet in
  `.fullScreenCover`, and do not add a full-screen dim layer, a second
  background, or a `move(edge: .bottom)` transition for the sheet surface.
  The system owns the dim, drag, detent snap, keyboard and dismissal.
- Use `presentationDetents`, `presentationDragIndicator`,
  `presentationCornerRadius`, `presentationBackground`,
  `presentationBackgroundInteraction`, `presentationContentInteraction` and
  `interactiveDismissDisabled` rather than rebuilding them.
- A full-screen cover is only for a genuinely full-screen surface (auth,
  camera, call, photo viewer, marketplace detail).
- On iOS 26+ a non-`.large` native sheet is an inset card: 377 pt wide with
  8 pt screen insets on a 393 pt screen, and the system scales its content by
  `377 / 393`. Do not compensate with a content `scaleEffect` or a fixed Figma
  column. Lay the content out at the system width, inset it with padding and
  scroll it when its measured height exceeds the detent. The calendar
  connection card (`84:53`) uses its measured content height (about 535 pt at
  393), 24 pt content padding, a full-width hero and `.large` at accessibility
  sizes. The card top/card height and the 377 vs 371 width are recorded native
  differences, not scaled away. The recording sheet is a native sheet with a
  400 pt card and a live input meter while visible.
- Verify sheet motion with a simulator recording and 50 ms frames, not a still
  image alone. Motion evidence lives in `docs/figma-work/video/` and the
  presentation audit in `UI_PRESENTATION_AUDIT.md`.
- Visual regression passes only when major positions are within ±2 pt (for
  non-font/photo/system-owned rendering) and a like-for-like static region
  reaches SSIM 0.98+. Report whole-screen SSIM separately when backgrounds or
  sample data differ, and record font, asset and native-presentation
  differences instead of claiming pixel identity.

## Responsive layout

- Read Figma Auto Layout semantics (sizing, grow/align, min/max, constraints,
  `textAutoResize`), not just absolute x/y. A Ready frame specifies hierarchy
  and visual values; it is not a device width.
- Cards, list rows, forms, sheets and primary CTAs Fill the available width
  using the parent's margin (16 pt for Home cards, `MemoraSpacing.screen`
  elsewhere, 24 pt inside the calendar sheet). Hug labels, small controls and
  pills. Keep Fixed only for icons, logos, avatars, date tiles and media.
- Never ship an unconditional Figma width (`361`, `323`, `345`, `167`, …), a
  screen-ratio scale, width-based font scaling, `UIScreen.main.bounds`, a
  whole-screen `scaleEffect` or device-model checks. 393 pt is the Figma
  fidelity target; 375 pt and 440 pt adapt with the same layout.
- Long titles wrap with `lineLimit` plus `fixedSize(horizontal: false,
  vertical: true)` and buttons keep a minimum size. Do not clip a title or a
  primary action on a narrower phone. Use `ScrollView` when measured content
  is taller than a sheet detent.
- The composer and capture button are siblings in one `HStack`, never an
  overlay plus trailing padding. The composer takes the remaining width and
  the FAB keeps its 52 pt control. The composer height scales with Dynamic
  Type so its field cannot paint outside the capsule.
- “AIに編集を指示” belongs only to the record detail actually on screen: the
  active tab and the last navigation route must both match its detail entry.
  A stale detail entry must not leave the control on Home, and tab, path,
  compose, capture and sheet transitions clear the edit mode.
- The sidebar is `min(320, 74.5% of the screen)`. Tasks, Documents and People
  use the same full-width rows as Home, Library and Ask AI, not a fixed 64 pt
  icon group.
- Verify 375, 393 and 440 pt (320 pt if the runtime supports it), Light/Dark
  and Large/AX XXXL Dynamic Type. Check that primary actions remain reachable,
  the composer/FAB do not overlap, and a sheet can scroll to its final control.

## External AI agents and Memora MCP

- `bridge/` is a local Node 22 service, not a Memora-hosted inference cloud.
  It exposes an OpenAI-compatible `/v1/chat/completions`, an idempotent job API,
  and a read-only MCP STDIO server. The iPhone reaches it over pinned HTTPS:
  the pairing code is one-time and short-lived, the device token stays in the
  Keychain, and only its hash is stored on the Mac.
- Codex, Claude Code and OpenCode are adapters behind fixed executables and
  argument arrays. Never accept a command or arbitrary argument from iOS, never
  use a shell, and give each job a temporary folder, timeout, output cap and
  cancellation. Codex uses an empty `CODEX_HOME` with only auth linked and a
  read-only sandbox. OpenCode uses `--standalone` and deny-by-default
  permissions. Claude Code requires an explicit Anthropic API key; never reuse
  subscription OAuth tokens for this third-party bridge.
- `BridgeStore` and `BridgeSettingsView` are the iOS control surface. A paired
  agent is registered as a normal `RegisteredLLM` with a custom endpoint and
  the Bridge token account; the existing cloud AI, summary and Ask AI paths
  then use it without a second prompt pipeline. Do not add a parallel summary
  implementation. `FeatureAIModelStore` may override meeting summary, Ask AI
  and source summary independently; every other feature follows those existing
  choices until it has a real mapping and test.
- The pinned Bridge model path uses `BridgeTrustDelegate` in
  `CloudHTTPTransport`. Keep both the session-level and task-level server-trust
  challenge handlers: `URLSession.bytes(for:)` delivers the Bridge pin through
  the task-level callback, while `data(for:)` may use the session callback.
- External AI memory is off by default. `BridgeSharingView` selects data types
  and folders; audio, photos, API keys, conversations, location and
  `sensitive` records are never included. `BridgeMemorySnapshot` builds the
  mirror; the Bridge copy is not a source of truth and edits remain on iPhone.
- External summarizers may return `decisions`, `openQuestions` and `keyPoints`
  as strings or as objects (`title`/`detail`/`question`/`text`).
  `SummaryResponseParser` accepts both shapes, but it must still require a
  closed `<memora-data>` block, reject malformed JSON, and validate every
  source segment ID and quote. Do not use tolerance as a way to bypass
  evidence validation.
- The MCP server is read-only and serves only explicitly mirrored items. It
  must return `not_found` rather than inventing a record, transcript, summary,
  decision, task or evidence. Do not add commands, SQL, path reads, writes,
  account or billing actions to the MCP tool surface.
- The mirror and job ownership are workspace/device scoped. Re-pairing removes
  registered models whose endpoint changed. Do not add unauthenticated HTTP MCP
  or public port exposure; Tailscale is a deployment option only.
- Keep the iOS bridge settings reachable at Settings › AIモデル ›
  `Memora Bridge`. The connection test is a real harmless agent call, not a
  fabricated success. If the Bridge is stopped, the app reports the failure and
  keeps local records intact.
- Auth: Apple sign-in uses `ASAuthorizationController` and stores the returned
  Apple user ID, email or private-relay state and name on this iPhone. It does
  not create a cloud session. Google and e-mail sign-in remain blocked until
  OAuth/Firebase credentials are configured; never create a placeholder account
  or show a successful sign-in for an unconnected provider.

## Known gaps (not bugs to fix silently)

- Screen review samples are explicitly added from Settings › 診断とプレビュー ›
  画面確認用のサンプルを追加. `ScreenReviewSamples` supplies fixed identities for
  eight record states, journal links, tasks, documents and a history entry.
  Preserve existing collections and edits; save the additions in one SQLite
  transaction. Processing states are display fixtures without jobs, audio or
  external requests. See `docs/SCREEN_REVIEW_SAMPLES.md`.
- Cloud storage, the ChatGPT (MCP) server screen, Google Drive, on-device
  Whisper and the ordinary Ask AI local-LLM setting are preferences only; the services behind them are not implemented. The app says
  so rather than returning sample results.
- Recording, transcription and summarization never fill in sample content: when
  no engine can run, the record keeps its audio and shows the failure with a
  retry.
- Text being edited inline keeps a draft (`DraftStore`), restored next time that editor opens.
- A recording in progress keeps a draft; if the app stops, the audio is recovered
  as its own record and is never re-recorded automatically. Voice input is
  refused (with a reason) while a recording owns the audio session.
- Apple sign-in is real but local-only; Google, e-mail and cloud account sync
  are not connected. The screens say so and never create a placeholder account
  for an unconnected provider. Purchase is not connected: the plan screen says
  so. Plans are ライト / Pro / アンリミテッド / チーム (`MemoraPlan`,
  `choosePlan`, a local preference until StoreKit is connected); each caps its
  Memora Intelligence credits and cloud transcription so that, used to the
  full, it costs less than it earns — the numbers and the conditions that keep
  it so are in `docs/PRICING.md`. A company license (`MemoraLicense`) is a code
  signed with Ed25519 (`LicenseCodeVerifier`, public key under the Info.plist
  key `MemoraLicensePublicKey`, codes issued with `tools/memora-license.swift`;
  the private key never enters the repository); it outranks the personal plan
  (`effectivePlan`). Team features need the team plan or a license
  (`hasTeamPlan`). Transcription is on-device only on every plan for now.
  `MemoraAccount` stays in the model for a later phase.
- Memora Intelligence (`AIEngine.memora`, `MemoraIntelligence`) is the
  OpenAI-compatible cloud path pointed at Memora's own server
  (`MemoraIntelligenceURL` in Info.plist) with a server-issued token; the server
  holds the DeepSeek key and meters credits, the app only mirrors the balance
  (`MemoraCreditMeter`) and reports 402 as `outOfCredits`. The server is not
  built: until it is, the app says the service is not connected. Never put a
  provider key in the app for it.
- Workspaces follow a personal / business split: the personal workspace stays
  on the device (the SQLite store); a team workspace keeps its records in the
  cloud for every member to see and edit. The switcher is at the top of the
  side menu (`WorkspaceSwitcher`, `MemoraModel+Workspace`). The cloud is
  reached only through `TeamBackend`; until Firebase is connected
  `UnconfiguredTeamBackend` refuses team creation and joining with a reason.
  Creating a team needs the team plan; joining with an invite code does not.
- Team sharing publishes a project or a single record to CloudKit
  (`CloudSharingService`) and lists what teammates share back, for both units.
  It needs the iCloud capability and a container matching the bundle identifier;
  without them, or without an iCloud account, the app says so instead of
  pretending. Teammates' records appear on Files under チームから共有 and their
  projects in the side menu's チームから共有 section, each marked with the
  owner's name (`SharedOwnerBadge`) and opened read-only (`SharedRecordView`,
  `SharedProjectView`). Shared items are only read in the background once
  CloudKit has answered on this device (`refreshIfConfirmed`), since touching
  an unconfigured container stops the app. Shared items are read-only snapshots on the receiver: merging into
  the local editable store, member management, media (audio/photo) sync, and
  conflict handling are not built. A manual package export
  (`makeTeamSharePackage`) also remains.
- The Ask AI fallback never invents answers; when no engine can run it says so.
- Ask AI is one assistant with no mode switch. New chats show locally prepared
  agent-action suggestions, personalized only from real cloud-permitted personal
  records/tasks and never from sample content. A selection revalidates sources
  and sends the task-candidate suggestion immediately. Other suggestions stage
  an editable draft. Existing drafts and attachments take precedence.
  Keep no random greeting or idle glow. The empty chat has a static, faint Memora
  mark above the suggestion chips. `AskAIHeader` is one compact row:
  sidebar / search / history / new chat buttons. Search uses the same 44pt
  glass control as the others and sits immediately left of history; a person
  scope keeps the person's name in its accessibility label, not a wide title.
  Suggestions carry no trailing chevrons. Pulling the conversation past its
  last message shows a spinner and, at the limit, starts a new chat
  (`ConversationPullToNewChat`).
  Taking a screenshot of the conversation offers the last settled answer as a
  card image (`AIAnswerShareSheet`), with sharing, copying and closing; it has
  no share-link server, so it never claims a link exists. Replies remain plain
  text with no bubble, only the person's messages in `aiBubble`. Tab navigation
  and system Ask AI links preserve the conversation;
  only the explicit new-chat action clears it. A bounded SQLite resume document
  (`AIConversationSnapshot`, `MemoraModel+Conversation`) restores settled messages
  and delivered resident posts per workspace. Interrupted operations never resume
  automatically, and UI write grants are never restored. Exchange history remains
  separate. Routing is the app's, not the
  person's (`shouldRunAsAgent`): a cloud model always runs as the agent and is
  given the records found for the request up front; the on-device model, which
  is unreliable with tools, gets the agent only for requests to do something
  and otherwise answers through the grounded path (`sendGroundedAnswer`). The agent
  (`MemoraModel+Agent`, tools in `MemoraModel+AgentTools`, `AgentTool`) runs
  on the chosen cloud model through `CloudAgentSession` (Anthropic tool use or
  OpenAI-compatible function calling), or with no key on Apple's on-device
  model through `OnDeviceAgentTool` (schemas built from the same `AgentTool`
  definitions, a smaller tool set in `AgentTool.onDeviceTools`, and compact
  tool results). Its focus is the work after a meeting: follow-up email drafts
  (`MailDraftSheet`; Mail's composer, or the share sheet without a Mail
  account — it never sends), calendar events (`CalendarService.addEvent`),
  Notion pages, tasks and documents. Reading tools run straight away; every
  tool that changes data waits for the approval card, and a declined change is
  reported back to the model.
- Live音声対話は通常無効（`FeatureFlags.isLiveConversationEnabled`）。開発用の
  `DEBUG && MEMORA_ENABLE_LIVE_CONVERSATION` でのみ再有効化し、一般設定に出さない。
  録音Live Activity・通常の音声入力/読み上げはこのflagの対象外。
  以下は保持している開発用の実装仕様。Ask AIの波形ボタンは日本語Live (`LiveConversationSession`) を開始する。
  Volocal由来の共有音声エンジン・文分割・割り込み制御を使う。LiveはQwen3.5-2Bの
  ローカル専用。未導入時は約1.33 GBのダウンロード/検証画面を開き、完了するまで開始しない。
  `sendLocalVoiceChat`は会話テキストだけを使い、クラウド選択・API・URL取得・記録検索・
  ツールへフォールバックしない。通常のAsk AIの選択モデルは変えない。
  モデルはApplication Supportへ保存しバックアップから除外、サイズと固定SHA-256で検証する。
  音声認識は日本語オンデバイス、TTSは日本語PCM合成。
  日本語認識はDictationTranscriber / SpeechAnalyzerでモデルを準備してから接続する。
  「聞いています」は認識準備と実際のマイクバッファ受信後に表示する。
  入力レベルは専用の小さなViewだけで更新し、マイク停止や認識無反応を表示する。
  診断ログに発話本文・AI本文・音声を含めない。
  発話の区切りで自動送信するが、既存の下書き/添付/メンションは自動送信しない。
  承認/質問カードでは認識を一時停止し、音声で承認を代行しない。
  会話/ワークスペース変更、バックグラウンド、ストア保護、録音の開始で停止する。
  Volocal原版の英語STT/TTSは採用しない。`docs/LIVE_CONVERSATION.md` を参照。
- While a reply is being formed, `ThinkingTraceView` shows one live status line
  (考えています / 記録を探しています / 回答を書いています / Webを検索しています /
  確認を待っています). Actual `agentSteps` are available in a
  compact disclosure, retained after completion; ordinary answers need no fake
  steps. Show recorded tool events/results only, never private `reasoning` or an
  invented count/progress stage. Ask AI 2.0 follows `docs/ASK_AI_2_IMPLEMENTATION.md`.
- The Intelligence Layer currently has no model extraction and is not read by
  Ask AI, Meeting Brief, Person context or agents. Its folder overview and item
  detail are on-device only. Do not claim an LLM extraction quality score; there
  is no model path to score. See `INTELLIGENCE_PLAN.md` and
  `INTELLIGENCE_VALIDATION.md`.
- The same rule (only what really happened) governs the other AI pieces:
  `WorkingStatus`/`PixelLoader` time long processing from its real start
  (`ProcessingService.startedAt`); answers cite
  records as 【資料n】 and only numbers matching a sent source become links
  (`AnswerCitations`); follow-ups are built from decisions, tasks and open
  questions the cited records hold (`followUps(for:)`); the agent asks the
  person through `ask_user` (`AgentQuestionCard`) only when the records cannot
  tell it; a project is suggested for an unfiled record only from
  evidence — calendar series, meeting name, shared people
  (`projectSuggestions(for:)`, `ProjectSuggestionCard`).
- Personal memory: Ask AI keeps what the person told it (「〇〇を覚えておいて」,
  Settings › AIと要約 › メモリ, or the agent's `save_memory` after approval) in
  `aiMemories`, and sends it with every question together with related past
  exchanges from `aiHistory` (`personalContext`, `MemoraModel+Memory`). Nothing
  is inferred into memory. A history entry can be continued.
- Ask AI's `@` menu uses the existing registry, service catalog and skills
  (`docs/ASK_AI_PLUGINS.md`). Keep its native TextField, cursor/IME protections,
  SQLite draft IDs and tool restrictions. Ordinary questions retain automatic
  tool selection. Unknown-cost external reads, including Gmail, need approval;
  automatic jobs cannot fetch Gmail until their costs are established. Keep MCP
  endpoint, fingerprint, account, permission and cost checks at execution time.
- Gmail is connected read-only (`GmailService`, OAuth with PKCE, refresh token
  in the keychain) and read by the agent through `search_email` / `read_email`,
  offered only while connected. The build needs a Google iOS OAuth client ID
  under the Info.plist key `MemoraGoogleClientID`; without it the settings
  screen says so.
- CalendarPreview binds only transient UUIDs returned by read_calendar to actual
  EventKit event fields. Cloud calendar reads require the approval card before
  fetching; a declined read cannot be requested again in the same reply.
  `CalendarAgentReadContext` binds approval and fetch to the live request,
  workspace generation, thinking message, policy and calendar revision. An
  integration OFF/ON transition invalidates the revision synchronously; it does
  not revive an old read. Old callbacks never settle a replacement's trace.
  EventKit changes and app activation invalidate these grants, including before
  cloud requests and artifact creation. Never restore calendar grants from history
  or replace source dates/titles with model-supplied values. See
  `docs/ASK_AI_CALENDAR_PREVIEW.md` for mock and real-device validation boundaries.
- Business meetings: a glossary (Settings › 録音と文字起こし › 文字起こし › 用語集,
  `glossaryTerms`) plus the people and project names (`transcriptionVocabulary`)
  is given to every transcription engine (the glossary can be filled from
  recent Gmail — names written to, company names, recurring product names —
  picked out on the device by `GlossaryCandidateExtractor`, never sent to an
  AI, and added only after the person confirms) (SpeechAnalyzer `AnalysisContext`,
  Whisper `prompt`, Deepgram `keywords`) and to the summary prompt. Tapping an
  upcoming event shows 前回から (`meetingBrief`, `MeetingBriefSection`): what
  earlier records of the same calendar series, or the same title once dates and
  numbers are set aside, left open. A recording started from a recurring event
  is filed into the project its last occurrence of the same calendar series is
  in (`recurringProjectID`); a title that only looks alike is never used for
  filing.
- Calls are hidden for now (`FeatureFlags.isCallingEnabled = false`): the
  next step is calling between Memora users inside the app (WebRTC with
  Firebase signalling, PushKit/CallKit, a free-tier TURN relay), not a phone
  line. When enabled, the ＋ menu's 電話をかける sets up calling the first time
  (`CallSetupFlow`: intro, consent notice, own number, verification call,
  contacts) and then opens `DialerView`. A call is carried by a calling
  provider (Twilio Voice or similar) through `CallingService`, because iOS
  does not let apps record ordinary calls; the audio passes through the app and
  is transcribed on the device as a 通話 record (`MeetingSource.call`,
  `saveEndedCall`). Until a provider and its token server are connected,
  `UnconfiguredCallingService` refuses with a reason. The screens can be
  previewed from Settings › 診断とプレビュー › 状態と復旧UIを確認.
- People: the side menu's 人物 (`PeopleView`, `PersonDetailView`) shows what
  the records hold about someone (`MemoraModel.memory(of:)`): meetings they
  were tagged on or spoke in under their name, open tasks assigned to them,
  shared decisions, journal mentions. The agent reads it with `read_person`.
- Weekly reviews: `WeeklyReviewBuilder` writes last week's review from the
  records alone (no model) the first time the app opens in a new week
  (`prepareWeeklyReviewIfNeeded`), stored as a `MemoraDocument` with
  `weekStart`. An unopened one is pointed out on the Journal
  (`WeeklyReviewCard`); 資料 can write this week's on demand.
  Documents (`MemoraDocument`, stored under `memoraDocuments` and in backups)
  are listed from the side menu's 資料 and export as PDF (`DocumentPDF`),
  PowerPoint (`PPTXWriter`, stored ZIP via `ZipArchive`) or text. The agent
  can receive bounded, locally prepared attachment excerpts on the global
  BYOK tool-calling path. Attachment content never grants permissions; writes
  still require approval. Project and record agents remain read-only. Slide
  speaker notes are written into standard .pptx notes parts, once on the first
  derived page of each logical slide. SlidePageLayout supplies the same derived
  pages to screen, PDF and standard PowerPoint without changing saved slides.
  Company-template artifacts retain their original formatting.
- Readability: summaries, Ask AI answers and the agent write to
  `ReadabilityGuide` (rules adapted from yomiyasu and k16shikano's guide,
  credited in `docs/THIRD_PARTY.md`): `rules` for general cloud prompts;
  summaries use `compactRules` plus `summaryRules` on cloud and on-device to
  keep factual constraints while avoiding unrelated presentation instructions.
- Resident agents (`ResidentAgent`, `ResidentTrigger`, `ResidentAgentCatalog`,
  `MemoraModel+Residents`, Settings › AIと要約 › 常駐エージェント), after OpenDots' Dots
  (design only; its code is TypeScript): named agents that run every morning,
  every Monday, or after a summary is made, and post to the Ask AI
  conversation under their name. BYOK only (`residentLLM`): never Memora
  Intelligence credits or the on-device model. They get only the reading tools
  (`AgentTool.residentTools`, re-checked per call) and write changes as
  「提案:」 lines that become buttons; sending one runs the normal agent with
  approval. Runs come from `BGAppRefreshTask`
  (`app.memora.residents.refresh`, registered in `MemoraAppDelegate`, which
  owns the model) and from returning to the app; iOS picks the background
  time. `lastRunAt` moves only on a finished run, a cut-short run leaves no
  message, and a run missed by more than `lateWindow` is skipped. A
  notification is posted only if already allowed.
- Ask AI defaults to Auto, which follows the configured `AIEngine` and cloud
  selection. A registered model is chosen in Settings › AIと要約 › AIモデル (saved in
  `RegisteredLLMStore`), and from the expanded Ask AI composer through
  `AIChatModelSheet`. The native sheet preserves the draft and restores focus
  after dismissal; do not use a composer Menu. Both Ask AI paths capture
  `askAIConfiguration` once per question. The summary sheet starts on the model
  Ask AI is using (`defaultSummaryEngineChoice`) and can switch to the settings
  engine, the on-device model, or any registered model for that summary.
- Cloud summaries stream (`CloudAIService.completeStreaming`), so a long answer
  is not cut off by an idle timeout, and an answer stopped at the length limit
  is continued. A failed summary on a record with a transcript retries the
  summary, never the transcription.
- Summaries run through `MeetingSummarizer`, not the Ask AI prompt. Automatic
  composition uses `content.adaptive`; 詳細な概要 keeps its legacy profile ID.
  The cloud writes
  the whole document in one pass (part notes merged when very long); on-device
  reads section by section with guided generation and `SummaryMarkdownBuilder`
  lays the document out. Actions become tasks (existing titles skipped); owners
  and due dates are only set when the meeting said them. Generated summaries
  render with `MarkdownDocumentView`; cards and rows use `summaryPreview`.
  A summary is edited where it is read (`EditableMarkdownDocument`): one block
  or table value at a time, drawn by the same `MarkdownBlockView`, written back
  over only its own lines (`MarkdownBlockWriter`). Do not switch the whole
  summary to its markdown source on tap; the source editor is only offered
  from the long-press menu.
- Summary templates are extraction profiles (`SummaryTemplateChoice.extractionProfile`),
  preserving all 55 marketplace IDs, distinct sections/focus and installed settings.
  Built-in and catalog summaries use adaptive composition; suggested headings are
  optional. Explicit custom prompts/formats keep their intended structure.
  `SummaryResponseParser.generatedMarkdown` runs only at generation boundaries,
  never on saved/edited text. Never fill absent sections with placeholders.
- `TemplateSummary` owns versioned optional `SummaryKnowledge` (six statuses,
  stable fact/topic IDs and validated source references). Legacy/corrupt enrichment
  must not prevent reading a record. `currentSummaryKnowledge` requires matching
  source fingerprint, body and lists. Edited extraction is retained as authored,
  marked for review, and never silently synchronized into prose or tasks.
  The primary reading surface is Markdown; options expose extraction/highlight
  editing and live tasks. Keep task creation/completion and history accessible.
  Re-generation preserves edited facts/lists and completed tasks. See
  `docs/adaptive-summary/IMPLEMENTATION.md` and `REPORT.md` in that directory.
- Integrations: webhooks (Settings › 連携 › Webhook, `WebhookEndpoint`,
  `WebhookDelivery`, `MemoraModel+Webhooks`) send every finished summary as
  JSON or a Slack message to https URLs kept in the keychain. Remote MCP
  servers (`MCPServerConfig`, `MCPClient` over Streamable HTTP,
  `MemoraModel+MCP`) lend their tools to the cloud agent as `mcp_…` tools;
  only tools the server marks `readOnlyHint` run without the approval card.
  The on-device agent does not get MCP tools.
- Icons are Lucide (`Shared/MemoraIcon+Lucide.swift`) behind stored names in
  `MemoraIcon` (`Shared/MemoraIcon.swift`); the exhaustive mapping has no
  SF Symbol fallback. SwiftUI, UIKit and widgets share `MemoraIconRendering`.
  Draw them with `Image(icon:size:)`, `Label(_:icon:)`,
  `Button(_:icon:)` and friends rather than a literal `systemName`/`systemImage`,
  so a stored icon resolves the same everywhere. Pass the point size Lucide
  should rasterize at; `.font` does not resize it. Raw values keep the names
  older builds stored. The mapping is listed in `docs/LUCIDE_ICONS.md`.
- Service/account brand identity uses official bundled logos (`AIPluginIcon.brandAssetName`,
  `AIPluginIconView`, `ProviderLogo`) in original colors. See `docs/CONNECTOR_LOGOS.md`.
  Apple's native `apple.logo` is limited to the sign-in button. Device calendar is
  EventKit and must not use Google Calendar branding. Interface glyphs remain Lucide.
- Settings has one entry point: the gear at the bottom right of the side menu
  (`FileSidebarView` footer). The sidebar wordmark is static; folders live in
  the Library, Documents / People / Tasks have visible sidebar
  rows, and recorder / account / plans remain reachable in Settings.
  Dark mode is a toggle in Settings › 表示と操作, not in the side menu. The editable
  profile picture remains at the top of Settings. The root has topic links only
  (`SettingsCategory`); switches and service connections live inside each topic.
  Settings and sidebar icons use `MemoraInterfaceIcon`: a 20pt regular Lucide
  outline in a 28pt slot; interactive labels remain at least 44pt. Do not restore colored
  tiles, per-item artwork or separate enlarged search icons.
- Backlog and phase status live in `docs/IMPROVEMENT_BACKLOG.md` and
  `docs/OPENCODE_IMPLEMENTATION.md`.

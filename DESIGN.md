# Memora — Native reading and conversation

2026-11-16: Live conversation is temporarily unavailable in ordinary Debug and
Release builds. Hide its idle waveform, panel and setup route; retain the separate
dictation microphone, normal model picker, send and stop controls. Re-enabling
requires an explicit development compile condition, without an experimental
preference. Earlier Live sections describe retained implementation, not normal
availability. Recording Live Activity remains independent.

Updated 2026-12-16. This is the current design specification. Product behavior
and access constraints live in `AGENTS.md`, `docs/ARCHITECTURE.md` and domain
documents under `docs/`. The single canonical standard for native UI, Liquid
Glass, interaction, motion, haptics, reading, accessibility, performance,
testing and anti-slop is [`docs/NATIVE_QUALITY.md`](docs/NATIVE_QUALITY.md);
apply its UI definition of done to every visual change. Historical visual
experiments are superseded.

## Current information architecture (updated 2026-12-23)

This section supersedes the older Journal-tab and Projects-segment descriptions
later in this file.

- The app opens on **Home**. The three icon-only tabs are **Home / Library /
  Ask AI** (`RootTab`), in that order. There is no Journal or Projects tab.
  While the active root surface scrolls, the tab row and capture plus
  continuously collapse toward the composer (progress 0–1 over about 90pt, then
  display-link settle to the nearer side); the composer keeps its identity and
  its background expands only into the former capture-plus slot, without
  changing the field width or its 20pt side margins, with the same corner radius
  on all four corners. A trailing send/action button follows that background by
  the same offset. Scrolling to the top 8pt or shortening the content always
  restores the full footer regardless of how the position changed; short lists
  do not collapse and bottom bounce is ignored. VoiceOver and interaction use
  the settled state, with collapsed tabs and plus removed from accessibility;
  Reduce Motion uses the short fade and Reduce Transparency an opaque background
  at the same height.
- **Library is a folder browser**: folders, favorites, unfiled items, shared
  shortcuts, and the files inside a folder. There is no Files/Projects segment
  and no separate Projects list. The root folder list defaults to a responsive
  two-column grid (one column at accessibility text sizes, more columns on wide
  containers) and switches to a list from the top-right options menu; the
  choice, sort field and direction persist per device. Cards and rows lead with
  a monochrome folder symbol tile (template glyph in `textPrimary` on
  `MemoraPalette.selection`; never a per-folder color) followed by the folder
  name, nonzero counts (議事録 / 資料 / 成果物 / フォルダ) and the latest content
  date; pinned folders appear first with a pin glyph, and no monochrome cover
  image or cover editor is shown. List rows hide the decorative symbol and read
  the same folder name, counts, latest update and pin in VoiceOver as the grid
  card. Long-press/menu keeps rename, pin, favorite, move, rules and
  delete; multiple selection uses the same bottom glass action bar with move
  and delete, and deleting a folder keeps its files.
- A **folder workspace** opens on **概要** with the visible order
  概要・ファイル・チャット・成果物 (existing `ProjectWorkspaceTab` raw values are
  preserved). Its body starts with the folder symbol, name (up to two lines),
  counts and quiet activity line; the navigation title is hidden while that name
  is visible and appears once it scrolls away, while VoiceOver always receives
  the screen name. The top plus is removed: folder-specific add actions live
  under その他 › 追加 without duplicating the bottom capture recording/note
  actions. 概要 lists, in order and omitting empty sections: next meeting (only
  with calendar permission and a matching past record from `meetingBrief`), up
  to three remaining tasks (overdue first, completable in place), up to three
  open questions, up to three recent decisions (current/effective only, with
  sources), up to three subfolders and up to three recent files. Task, open
  question and decision headings show their pre-limit totals; the subfolder
  and recent-file headings carry no count. Section headings use
  `MemoraSectionHeading`'s body-semibold `textPrimary` title with subdued
  metadata counts and `すべて` links, tightened against their first row. A
  subfolder row opens that folder and its `すべて` link switches to the Files
  tab; recent source files use `ProjectSourceThumbnail` so official service
  logos and saved thumbnails match the Files tab. It is computed once per data
  revision from on-device records only and never calls AI or a model; rows
  continue to Tasks, KnowledgeOverviewView and the Files tab. The 概要・ファイル・
  チャット・成果物 switcher stays pinned beneath the navigation bar while content
  scrolls; switching sections returns to the top. Files remain one date-ordered
  list of recordings, transcripts, web/YouTube, PDF, images, notes and files.
- **Folder symbols** are the 18 monochrome template images in
  `App/Assets.xcassets/FolderIcons` stored in `MemoraSpace.symbol` (for example
  `folder.smartphone`). They can be chosen when creating a folder (default
  `folder.folder`) and from その他 › 図柄を変更; unknown names and legacy values
  such as `folder` or `square.stack.3d.up` display `folder.folder` without
  rewriting the stored value. Each symbol has a Japanese VoiceOver name in the
  picker; Library cards/rows and the overview header hide the decorative glyph
  so rows read the folder name. No per-folder color or old cover UI returns.
- **Source logos**: source rows and source detail show the official
  YouTube/GitHub/Notion/Figma logo only when the service is certain — YouTube
  by `ProjectSource.Kind.youtube`, Web by an exact URL host or real subdomain of
  the service (never guessed from the title). Saved thumbnails take priority;
  recordings use the waveform glyph; unknown services keep Lucide; logos keep
  their original color and aspect ratio.
- The **journal is not a tab**. Stored `LifeLogEntry` records remain readable,
  editable and backed up in `JournalArchiveView`, reached from the Library,
  `memora://journal`, App Intents, and Settings › このiPhone › 容量とバックアップ
  only when at least one stored entry exists. There is no daily timeline,
  recap, health review, location logging or calendar.
- **Settings has one entry point**: the account row and gear at the bottom right
  of the sidebar (`SidebarAccountFooter`). The sidebar also holds Marketplace,
  Library, Tasks, Documents, People and scoped search. Settings root shows the
  profile row first (name/photo, sign-in, plan, AI credits, corporate license)
  followed by five link groups: 録音 (文字起こし・話者と声・録音デバイス), AI
  (使うAI・要約のしかた・Ask AIの記憶とスキル), つながり (連携サービス・
  ワークスペースと共有), このiPhone (表示と触覚・ロックと外部送信・容量と
  バックアップ・最近削除した項目) and サポート (ヘルプ・規約・ライセンス).
  Right-hand values come only from already loaded model/settings state; opening
  Settings does not run heavy aggregation or network work. At AX XXXL values
  wrap below titles. `PrivacyStorageView` is reachable only from ロックと外部送信
  and Help; DEBUG diagnostics stay last.
- **Ask AI** keeps one conversation; new chat is in its header. The sidebar does
  not duplicate that action.
- **Knowledge** is not a tab. A folder’s 概要 shows current decisions and open
  questions with their sources; the overview, ledger and item detail are sheets
  from those rows.
- **Bridge** is reached from Settings › 使うAI › Memora Bridge. The QR code is
  the primary pairing path; manual URL/code/fingerprint is secondary.

Onboarding uses three brief pages with one static example each. The primary
action stays at the bottom. The final page offers recording, the sample and local
use. Auth providers carry an unavailable label until connected. Plans use native
Form/Picker, separating future pricing and credits from current on-device/BYOK
features and local settings.
Brand assets follow the supplied canonical artwork in docs/BRANDING.md. Floating Ask AI controls use native Liquid Glass; motion follows the restrained page/text treatment below. See docs/UI_UX_2026_10.md.

## Everyday interactions

- The recording overview centers the elapsed time and current recording state.
  Pause or resume and save stay at the bottom, and the flag marks the current
  audio position. The details action expands the same sheet for the title, notes,
  live transcript and markers. Power saving and discard are in the options menu.
  Closing the sheet leaves recording active.

- The bottom row centers the Home, Library, and Ask AI Lucide icons as three
  floating controls with a single Liquid Glass lens under the selection. There is
  no outer bar capsule or full-width material behind them. Tab centers are up to
  82pt apart. The lens reveals the filled glyph as it moves and clips that glyph
  at its edge. Tap or drag to switch. VoiceOver exposes names and selection. The
  composer floats above the row. `TabView` retains each navigation stack. The sidebar keeps the static
  wordmark, scoped search, Marketplace, Tasks, Documents, People and Settings.
  Secondary collections and detail screens use native back navigation.

- Library and folder workspaces hold Ask AI and one capture plus in
  native Liquid Glass. Ask AI, record/document/source details, Documents, People
  and Tasks show only the composer. Marketplace owns its search field. Attachment
  uses a paperclip; the external plus creates a record. Native toolbar platters
  supply consistent control sizing.
  Plus opens CaptureMenuSheet with recording, audio import, online meeting and
  note creation, in that order. It has no shortcut strip or close-button header;
  use the native sheet grabber/dismissal. The compact sheet is 300pt at standard text sizes.
  There is no separate memo button or top-right create control. Folder creation
  stays in the Library's options menu and empty state.
- AI questions advance only after 次へ/送信. All question controls have at least
  44pt targets and the footer stacks at accessibility text sizes.
- Read-only answer components are included in copy/share/saved documents. Referenced
  tasks, events and other cards resolve through current grants at the action;
  display JSON never supplies their titles, dates or permissions.
- Generated answer UI shares the conversation's scroll and grows with its measured
  content. Closing supporting content shrinks the frame. Dialogs, drawers and
  confirmations fit the currently visible native viewport, including long answers.
- The Library is a folder browser. Folders use the persisted two-column grid
  or flat list with monochrome symbol tiles; files stay in a lazy list. Display,
  sort, filter and selection remain in the adjacent native menu, and Library
  sources continue without a three-item preview or a See All link.
- Multiple selection preserves row identity and text width. Change selection,
  headers and composer visibility together without animating List row heights.
  Share, team, move and delete use a floating glass capsule, with two columns
  at accessibility text sizes.
- A folder opens on 概要 with the 概要 / ファイル / チャット / 成果物 switcher
  pinned beneath the navigation bar: the folder symbol/name/counts header
  scrolls away while the switcher stays visible and tappable, restoring at the
  top. 概要 shows only non-empty next meeting, remaining tasks (up to three),
  open questions (up to three), recent decisions (up to three), subfolders (up to
  three) and recent files (up to three), with pre-limit totals only on the
  task/question/decision headings, computed from cached on-device data without
  AI calls; its その他 › 追加 menu retains folder-specific add actions and
  folder-scoped new chat. Capture uses the shared bottom row and the visible
  folder. A paperclip denotes source-only attachment actions.
- Keep the Ask AI composer compact, using untinted regular Liquid Glass without
  an opaque card backing or a simulated border. The attachment paperclip sits
  directly on that glass in `textPrimary` without an opaque circular card
  behind it. Normal ready states need no badges;
  partial content, failures and recovery actions stay visible. Source metadata
  forms one quiet line; summary, original and source links retain their roles.
- New Ask AI chats show quiet prompt suggestions without a marketing heading,
  repeated generic subtitles or a permanent explanation beneath them. The
  three rows fade in from below sequentially starting at the bottom; Reduce
  Motion shows them immediately. Preserve source titles, draft protection and
  approval at execution time.
- Marketplace follows the supplied catalog reference: visible content category tabs,
  active-item icon strip, and spacious icon/title/description rows with separate
  add and options controls. Search stays in a floating capsule at the bottom,
  with global or category scope. Detail screens use a left-aligned icon and title,
  expandable description, information rows, top share action and bottom primary
  action. Provider logos retain their original colors. Use real availability and
  connection state; do not invent popularity, developer names or versions.
- Show the content and the next useful action first. Avoid repeating titles,
  describing gestures in paragraphs, or showing empty insight groups.
- Use short action labels: 録音する, 音声を取り込む, 要約する. Use 記録 for
  recordings/transcripts, 参考資料 for imported context, and 連携 for services.
  Stored navigation and setting identifiers keep their existing values.
- Summary setup shows AI, format and length. Put use case and processing policy
  in 詳細設定. Native pickers own selection and navigation.
- Keep the actual cloud destination beside the explicit send action. Show errors
  next to the failed control, with an action to resolve them. Generic assurances,
  implementation details and repeated warnings do not belong in the main flow.
- Connect and manage services through controls first. Connection status is visible;
  technical access details expand only when requested.

## Minimal reading hierarchy — 2026-11-14

The record detail uses a stable navigation title (記録) and one body title.
Participants form a short editable text row. Summary history and regeneration
live in the options menu. Waiting, failure and partial failure share one flat
state/action treatment; processing uses the actual import/transcription/summary
state and only a real start time. Do not add icon tiles or full-width action
cards around these states.

Sample notices are compact rows, not cards. A sample title that already contains
（サンプル） needs no additional tag; renamed sample records retain their marker.
Stored titles and sample identities are unchanged. The 要約 / 文字起こし / ノート
tabs scroll away with the record content rather than pinning to the top. Top
navigation bars share one continuous system material through the status bar;
the root paints no opaque status-bar strip. On record detail, participant and
folder rows omit trailing chevrons, toolbar actions (play / share / AI edit /
more) each have their own circular glass shape, and the waiting state shows
only its action button (no redundant 文字起こし前 title). Transcript controls
for readable display and search are omitted; rows display the readable
projection by default, speaker labels use the larger semibold subheadline size,
and editing still opens the original text. Ask AI suggestion rows appear only
after a real summary exists (status ready and non-empty summary), not while
transcription or summarization is pending or failed. New-chat suggestion rows
reveal from the bottom row upward with a short fade/lift; Reduce Motion shows
them immediately.

## Cross-screen reading review — 2026-11-13

Collection rows anchor icons and actions near the title. At accessibility sizes,
documents, reference sources, projects, marketplace items and people place their
artwork above the text so long Japanese labels can use the available width.
Document rows follow the same title / metadata / preview order as Library records.
Library titles, metadata, badges and previews align to the row's leading edge
without an empty source-icon column. Selection keeps its stable row identity
and never animates wrapped heights.

Keep the Marketplace active-count tile intrinsically sized; counts must not turn
into an ellipsis at large text sizes. Show three leading icons at accessibility
sizes, five otherwise, and count the remaining items correctly. The journal is not a tab. Its stored-entry archive opens from the Library and
keeps its date context; there is no timeline, add row, recap or health review.
Times appear once, in the row content; tasks and recent projects have dedicated
collection destinations. All add controls retain at least 44pt targets.
Search fields shorten the visible prompt to 検索 at accessibility sizes, while
their accessibility labels retain the full search scope. Contextual Ask AI fields
use この記録に質問 / このフォルダに質問 (質問する at accessibility sizes), with the
actual record or project name in the field's accessibility hint. Neither the
question scope nor the draft changes. Sample notices stay secondary and their
short 削除 action keeps its full spoken label and confirmation dialog.

Review coverage and validation are recorded in
[UI/UX review](docs/UI_UX_REVIEW_2026_11_13.md).

## Capture and Library refinements — 2026-11-14

The attachment menu sits outside the composer's glass foreground so native menu
presentation keeps the input capsule visible. The editor, draft and attachment
pickers retain their identity. The separate capture sheet contains only its four
main actions, with native drag dismissal.

Upcoming events show only the day number in the left tile; the full date and time
remain beside the title. Library rows omit source glyphs and their column.
Selection marks sit at the trailing edge of the metadata row, preserving title
widths and left alignment during selection.
PLAUD shares the other-recorder/voice-memo import route. The recorder hub omits its
long explanatory footer; import-specific instructions remain on the import screen.
The Omi search button centers its text and provides at least a 44pt touch target.

## Direction and provenance

Put reading, finding and acting on recorded knowledge first: neutral surfaces,
system typography, predictable spacing and familiar native controls. Replies are
documents on the page; only the person's messages have bubbles. New Ask AI chats
show quiet action suggestions above the composer, without an idle logo or glow.

Official sources consulted:
[Apps SDK UI](https://github.com/openai/apps-sdk-ui),
[UI guidelines](https://developers.openai.com/plugins/concepts/ui-guidelines),
[primitive tokens](https://github.com/openai/apps-sdk-ui/blob/0f00143c7a639906f1621fe58e1b6be7b5bea46d/src/styles/variables-primitive.css),
[semantic tokens](https://github.com/openai/apps-sdk-ui/blob/0f00143c7a639906f1621fe58e1b6be7b5bea46d/src/styles/variables-semantic.css).
See [source analysis](docs/design-refresh/PLAN.md). These are web tokens, not
unpublished ChatGPT iOS measurements. The native sizes, reading width, springs
and Japanese text rhythm below are Memora decisions. No React or WebView is used.

Apple foundations: [Typography](https://developer.apple.com/design/human-interface-guidelines/typography),
[Materials](https://developer.apple.com/design/human-interface-guidelines/materials),
[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility).

## Design tokens

Single implementation: MemoraPalette, MemoraTypography, MemoraSpacing,
MemoraRadius and MemoraMotion in App/. Native Form, List, Menu, toolbar, sheet
and alert retain system sizing and focus behavior.

| Color role | Light | Dark | Use |
|---|---|---|---|
| background | F8F8F8 | 212121 | reading/chat canvas |
| secondaryBackground | EEEEEE | 2C2C2C | inset content, sidebar drawer |
| card | FFFFFF | 2C2C2C | content groups |
| elevated | FFFFFF | 333333 | candidate menu/elevated surface |
| textPrimary / action | 141414 | FFFFFF | primary text and solid actions |
| textSecondary | 666666 | B3B3B3 | supporting text and metadata (Increase Contrast: 404040 / DDDDDD) |
| actionLabel | FFFFFF | 000000 | text on solid action |
| selection | E7E7E7 | 404040 | selected tab/row/field, folder symbol tile |
| border | DDDDDD | 404040 | subtle separators (Increase Contrast: 808080 both) |
| focus | 404040 | C7C7C7 | focus outlines and selected icon border |
| danger | A04335 | F0A18E | errors with explanatory text |
| warning | 805900 | EBC670 | warnings with symbol and text |
| success | 466B48 | 9BC79A | verified completion |

The neutral palette is the current `MemoraPalette` implementation. Earlier
Paper/FCFBF8 values in this document are historical and superseded by the
table above. Supporting text and borders strengthen in Increase Contrast.
Essential explanations are never disabled text. Provider/source logos, calendar
categories, profile images and photos keep their content colors. Destructive
actions retain their system role. No decorative content gradient or manual
elevation shadow in reading or settings surfaces. Marketplace catalog artwork
may use category gradients; labels stay on semantic surfaces.

| Type role | Native style | Default iOS size / weight |
|---|---|---|
| Display | largeTitle | 34 / semibold |
| Screen Title | title | 28 / semibold |
| Section Heading | title3 | 20 / semibold |
| Body | body | 17 / regular |
| Reading Body | body | 17 / regular |
| Editorial Journal | body (serif design) | 17 / regular |
| Secondary | subheadline | 15 / regular |
| Caption | caption | 12 / regular |
| Metadata | footnote | 13 / regular |

Every role follows Dynamic Type. SF uses the native Japanese fallback. Reading
adds 6pt scaled line spacing and natural tracking. Journal headings and prose
use the serif design (8pt scaled line spacing); Ask AI, minutes, controls and
metadata stay sans. The pack ships no fonts, so this is the system serif
stand-in until Newsreader / Noto Serif JP are licensed and bundled. Paragraphs are 16pt apart.
Major headings have 16pt additional space above; minor headings 8pt. Bullets use
a scaled 20pt marker column and hanging indentation; deep nesting is bounded on
narrow screens. Reading and UIKit attributed editing share fonts and leading.
Chat/document columns cap at 680pt. Interface glyphs keep a consistent optical
size while their labels follow Dynamic Type; avatars and content artwork are
separate roles.

| Spacing token | pt | Role |
|---|---|---|
| xxs / xs / sm | 2 / 4 / 8 | fine alignment / related labels |
| md / lg / xl / xxl | 12 / 16 / 20 / 24 | rows / padding / inset / groups |
| section / group / page | 32 / 40 / 48 | sections / larger groups / page rhythm |
| screen / card / row | 20 / 16 / 12 | semantic aliases |
| touchTarget | 44 minimum | controls grow with larger text |
| messageWidth | 420 maximum | concise empty/search explanations |
| readingWidth | 680 maximum | long-form content |

Radius: small 8, field 12, card 16, bubble/composer 24pt; actions are capsules.
System sheets/menus own their contours. Group related content sparingly.

Interface icon tokens (`MemoraIconMetrics`): 20pt regular Lucide outline, 28pt
alignment slot in menu/settings rows, at least 44pt actual control label.
Custom disclosure accessories use the separate 12pt accessory role.
`MemoraInterfaceIcon` normalizes paired filled symbols to their existing outline
variant for navigation only; stored `MemoraIcon` values never change. Toolbars,
search and speech controls use the same glyph size. Native system menus own
their symbol layout. Profile avatars are 48pt in navigation, not menu glyphs.
SwiftUI, UIKit editing controls and widgets share `MemoraIconRendering`: a
2/24 proportional stroke on Lucide paths, rendered at an explicit point size.
There is no SF Symbol fallback. `.font` and SF-specific symbol effects do not
resize or animate these template images; use explicit sizes and opacity
transitions. Keep the 15-second transport label visible on rotation glyphs.
Do not reintroduce per-item artwork, scale multipliers or oversized search icons.

## Shared components

| Component | Responsibility |
|---|---|
| MemoraButtonStyle | solid primary / neutral secondary actions, pressed and disabled states |
| MemoraIconButton | explicit 20pt Lucide glyph with an actual 44pt accessible/tappable label, not outer spacing |
| MemoraQuietButtonStyle | brief opacity feedback without another background or decorative movement |
| memoraReadingText | prose uses the same body size and 6pt extra leading as Markdown |
| ToolbarSearchField | Native focused search; 44pt clear/cancel controls; vertical layout at accessibility text sizes |
| ToolbarIconButton / ToolbarActionLabel | native toolbar labels and accessible actions |
| MemoraInterfaceIcon / MemoraIconMetrics | common menu/settings glyph, alignment slot and touch metric |
| SettingsLabel / SettingsValue / MemoraSettingsPage | wrapping row title, secondary value and shared flat page |
| MemoraList / MemoraForm / memoraPlainList | collections, selectors and native editing controls on one flat canvas |
| SettingsCategory / SettingsCategoryView | typed topic navigation; original leaf bindings and permission confirmations |
| AIComposerBar / QuickAIComposer | native input, attachments, speech, submit/stop, scoped selection |
| MemoraTextTabBar / MemoraSectionPicker | flat scrollable content tabs and selection traits |
| RootTabView / RootTabBar / RootNavigation | outline-to-solid bottom icons, contextual footer and per-tab routing |
| ProjectRecordRow / ProjectSourceRow / ProjectDocumentRow | common Library/workspace title and metadata hierarchy |
| MemoraSectionHeading | shared section title and supporting context; stacked at accessibility sizes |
| MemoraActionLabel / MemoraMenuButtonStyle | explanatory action rows, common glyph and pressed feedback |
| memoraCard / MemoraIconBadge | restrained grouping and content glyphs |
| MemoraEmptyState | shared empty/search/filter explanation and an optional real recovery action |
| MemoraLoadingContainer / MemoraSkeleton / WorkingStatus | real loading, static skeleton, cancellation, recovery, elapsed time |
| MarkdownBlockView / MarkdownTableRow | common prose, heading, list, quote and stacked table values |
| AIResponseMarkdownBlock / StreamingMarkdownView | same type, incremental rendering, code copy, comparison tables |
| EditableMarkdownDocument / InlineMarkdownEditor | in-place block/cell edit and durable drafts |
| AIPluginMenu / ComposerMentionStrip | common @/+ candidates and removable selections |
| AIPluginMenuRow / AIPluginMenuCopy | succinct display-only builtin explanations; separate availability/cost, selected and pressed feedback |
| Composer attachment Menu | native anchored attachment actions; mention selection preserves the native input |
| AIReplyActionsRow | common response controls and a real excerpt count; vertical at accessibility sizes |
| SidebarAccountFooter | single settings gear anchored below scrollable destinations |
| MemoraForm / native Menu / sheet / alert | settings, integrations, skill setup, editors and confirmation |

Standard presentation pages use SlidePageLayout for line breaks, fixed 24pt
body type and content-preserving pagination across screen, PDF and PowerPoint.
DocumentSlidesView keeps the white 16:9 page flat, with a separate page count,
native text disclosure and speaker-note disclosure. At accessibility text sizes,
the readable text replaces the scaled page. Saved logical slides remain intact.
Company template artifacts keep their original file and formatting.

GlassSegmentedPicker/Control and arbitrary memoraCard(radius:) are retired.
The old colored SettingsIconStyle tiles and per-section Tint palette are retired;
settings and integration screens share one monochrome glyph implementation.

## Screen composition

Ask AI: compact sidebar/history/new-chat header; no idle decoration. A 32pt
message rhythm and selectable Markdown on the canvas. Keep stable TextField
identity, native composer Glass and 44pt controls. Candidates appear above the
composer and respect keyboard height.
The header centers its title/history menu between equally sized sidebar and
new-chat controls. Only the two icon controls use circular glass. The shared
composer preserves its editor identity when focus and available width change. Idle voice input
is an outline glyph; send, stop and active voice states earn the inverse circle.
Active focus/listening belongs to the composer; a saved draft alone neither focuses
the field nor opens the keyboard. After dismissing the keyboard, a draft can remain
while the side menu becomes available.
While following the latest response, streaming advances by visible lines.
Manual reading stays in place as the answer grows. A single accessible action
returns to the latest answer, and keyboard or footer resizing preserves intent.
Response controls share the 20pt interface glyph; source disclosure has a 44pt
target and moves below the actions at accessibility sizes.
New chats show three flat agent-action suggestions: tasks, follow-up mail and
documents, with an unfinished-task suggestion when an eligible task exists.
Titles come only from real, cloud-permitted personal records/tasks, never sample
content or inferred memory. Without eligible evidence the labels describe generic
starting actions, not personalized results. Selection revalidates the source and
stages an editable draft; it does not send, call a model or approve a tool. An
existing draft/attachment disables the suggestions rather than replacing input.

Historical (superseded): Journal primary ScrollView, flat week selector, minimal timeline glyphs and
hairlines. Neutral recap; expanded summary follows appearance and uses sections,
not nested translucent cards. The selected scenic image remains a small header
and the background-change action remains. Dates, health privacy, source links
and event editing keep their behavior.
The month/year establishes date context. “今日に戻る” appears when viewing
another day. Titles and event metadata wrap at accessibility text sizes. The
daily recap follows the timeline and opens the daily summary.

Home is the opening screen. Library is a folder browser; sort/filter,
selection/share/move/delete and gallery mode remain. Folder cards and rows show
a monochrome symbol tile before the name, with no compact cover artwork. Gallery groups
use 16pt neutral contours. The Today, Ask AI and Project widgets carry the
adopted mark and the neutral canvas background; capture and the recording Live Activity stay
unchanged. Search and list options sit beside the Library title.
At accessibility sizes the list options also include search. Search and
selection own the bottom edge when active.
Empty-query search shows its scope instead of the list behind it. Search counts
include matching saved sources as well as records. Retry actions clear the same
query binding, not a display-only copy.

Workspace: Records / Chat / Reference Sources, with Records selected on entry.
The project name appears in navigation. Flat rows use spacing for separation.
Deep links and row taps use the same navigation routes and contextual footer.
Scoped Ask AI reads active-project evidence only;
privacy and membership are checked at execution and completion.
Source status describes extraction, not permission: 本文解析済み / 一部解析済み /
本文抽出済み · 解析範囲未確認. YouTube title-only results say メタデータのみ;
they do not imply access to audio, subtitles or the complete video. External-AI
permission remains separate. Source memo editors retain both title and body drafts
after failed saves and reopening; failures do not dismiss the editor.
Empty tabs scroll so the action remains reachable with larger text. Tasks,
People and Documents use the same empty-state component, with real add/open
actions. Document and project rows use neutral interface glyphs rather than
decorative tiles; metadata wraps instead of disappearing.
People and Documents open the shared toolbar search rather than a persistent
search drawer. An empty query explains its scope without showing the underlying
list. People match names and notes; documents match locally stored titles,
Markdown, slide text and project names. No file download or external search is
implied. Document rows show a short two-line preview; the toolbar keeps search
and one menu for weekly review, mail drafts and company templates.
The document source editor confirms meaningful unsaved changes, provides a
keyboard Done action and only dismisses after a successful save. An unchanged
save is disabled so it cannot clear a generated file or change its timestamp.
Tasks share the flat list's row margins. Active filters have a short visible
summary and one clear action; empty results retain their existing reset action.
Task progress and planned work dates appear as secondary text only when present,
separate from the due date. Completed rows stay quiet. The long task editor opens
at the large detent so its fields are not hidden in a short initial sheet.
Project renaming focuses the native field, accepts keyboard Done, prevents an
unchanged save and confirms discarding edits. A failed save keeps the entered
name. Empty mail drafts use the shared empty state and a real Ask AI return
action that preserves the conversation draft; Mail remains the sending surface.

Record detail: common reading width/type for summary, transcript, decisions,
tasks and notes. Flat section tabs. Edit one block/cell in place; Markdown source
editing stays a deliberate context-menu action. Tables retain every value.
Audio, timestamps, source navigation and saving retain their existing paths.
The one-page summary image appears inline above the editable summary, even
when the summary text is folded, without a visible title, caption or action row.
Its long-press menu and VoiceOver actions offer enlarge/share and AI generation,
keeping operation labels off the reading canvas. The enlarge/share sheet retains
the accessible full-text alternative and export confirmation. Images are local
excerpts until the person explicitly generates a separate AI interpretation;
edits and access changes invalidate them. AI diagrams use a prominent takeaway
and content-selected metric/flow/comparison/timeline/note panels, not the original
heading order or fixed summary slots. Each claim retains a verified source quote,
with interpretation and model provenance disclosed; the full-text alternative
exposes every claim and quote. A generator sheet explains cloud transfer and cost,
checks the record's policy or a one-run consent, and never starts on opening.
The explicitly fictional, unedited diagnostics sample has a labeled display-only
diagram. No real record receives sample interpretations. Three contextual questions
at the bottom stage a record-scoped draft only, preserving existing input,
attachments and mentions; normal send-time privacy checks still apply.
The image keeps its reading width but fits its content height, without empty
fixed-height columns or a blank page tail. Fallback excerpts follow the saved
document's own headings, hierarchy, lists and table labels, not fixed decision/action slots.
Long images are fitted by removing whole groups before allocating the PNG;
bounded text and omitted material are disclosed, with the untouched full text available.
The task-add action uses the shared quiet capsule with a 44pt minimum target.
The redundant template section/source
disclosure is not shown; the editable summary, transcript tab and history remain.
Decision lists omit the per-item transcript confirmation/source shortcuts;
editing remains on the item, and the transcript stays in its own section tab.
Nested bullet items use a quiet branch glyph. Explicit reason/condition labels
carry the meaning; nesting alone never asserts causation. Real summaries only
use causal structure supported by their transcript. Display samples are labeled
as fictional, contain no audio and can be added individually from Diagnostics
without replacing existing records.
The record header uses its display-title fallback and one wrapping metadata line.
Summary section headings are text-only, retaining the disclosure chevron and
44pt touch target. The Library's section selector sits 12pt below the toolbar;
its sort control uses the same trailing margin as the create button. Month
headings use the shared Japanese formatter.

Settings/sheets: `MemoraForm` keeps native fields, pickers and switches in a
plain List on the same canvas as Library, Ask AI and Tools. No inset grouped
cards or system-grouped page backgrounds. Sections use text headings, quiet
separators, 20pt row margins and 24pt spacing. The shared `memoraPlainList`
also styles secondary collection pages. Editors retain their existing drafts,
save/cancel actions, bindings and permission confirmations.
The root is the profile row followed by five link groups: 録音, AI, つながり,
このiPhone and サポート. Individual switches, AI models, service connections,
storage and DEBUG diagnostics live inside the relevant topic; diagnostics stay
last. Keep promotional plan cards out of this index; plan and credit operations
remain in the profile screen. Services have one canonical list under
つながり › 連携サービス; skills and memory belong under AI › Ask AIの記憶とスキル.
Preserve profile editing, permission explanations, connection setup and the
single sidebar settings entry. No fabricated service state. Right-side values
come from existing model/settings state and wrap below titles at AX XXXL.
Privacy storage is linked only from ロックと外部送信 and Help; the journal archive
row appears in 容量とバックアップ only when stored entries exist.
Workspace selection, team creation, joining and team sharing live under
Settings › つながり › ワークスペースと共有.
Workspace options are visible rows with one checkmark, not a pull-down menu.
They retain storage descriptions, selected accessibility traits and the existing
workspace switch path. An unconfigured backend does not fabricate team options.
The root recorder toolbar opens the same recorder hub as Settings › 録音 › 録音デバイス: Omi direct
pairing/details and one audio-import destination for PLAUD, other recorders and voice memos.
File import is explicitly distinct from Bluetooth pairing and uses the existing
workspace-bound, validated audio/SQLite path. Other vendor protocols are unsupported.

Tools: the side menu's `ToolsView` opens the marketplace for skills, summary
templates and connectors. Installed items and vertical shelves open plain row
catalogs. Details use the shared icon/title hero, description and facts. The
navigation title names the content type once; the body names the actual item.
Share and management actions live in the toolbar; the bottom has one primary
use/connect action. The home options menu preserves creation, import, management,
community browsing and MCP registration. Skill use stages a mention without
sending, and template use preserves the existing summary preference behavior.
Service state comes from the existing catalog; no fabricated connections or authors.
Service entries use official identity images through `AIPluginIcon`; local
calendar and interface actions use Lucide. Logo sources are
recorded in `docs/CONNECTOR_LOGOS.md`. Provider logos and the supplied Memora
brand mark remain identity images, separate from interface glyphs.
Connector details share the marketplace hero, with the service's identity and
connect/manage action, followed by real state, capabilities and enable/setup
controls. Access/cost explanations expand on request.

The composer plus is an unadorned 44pt target. Its system Menu owns anchored
Liquid Glass opening/closing, without a custom popover, navigation zoom, matched
transition namespace or fixed dismissal delay. Mention candidates occupy layout space above the native input,
so the complete candidate surface is inside its hit-test bounds. The field stays
mounted for cursor/IME continuity, and candidate controls use the shared glass.
The composer occupies 94.5% of the available width, capped at the reading width.
Marketplace (the saved Tools destination) is a full-page destination with a sidebar button, not a bottom sheet.
Sidebar selections replace content without a second page-slide animation;
only the drawer closes. Details still use native push/back navigation.
The underlying tab surface stays mounted while Tools is visible, preserving
navigation and conversation state. Its UIKit-backed views sit outside the
viewport and are hidden from interaction while covered by Tools. Settings,
recorder, account and plan sheets
wait for actual drawer-animation completion, not an arbitrary delayed task.
Tools and their details share the canvas background and 44pt circular toolbar
controls, including Menu labels. Tool lists use 16pt section spacing, 12pt/8pt
heading insets and medium-weight titles; summaries use 3pt extra leading.
Management rows share the canvas rather than switching to grouped black cards.
Bottom primary actions use large native Liquid Glass capsules, without adding
another minimum height on top of the native style's padding. Article actions
align with the 20pt content margin and reading-width limit.
The capture menu shows action names and icons in 44pt rows with a 260pt width
that grows with Dynamic Type up to 320pt; explanations remain VoiceOver hints.

Sidebar: Home / Library / Ask AI / Marketplace lead, then Tasks / Documents /
People. Folders live in Library. A static wordmark and scoped search sit above the scrolling rows; the
footer is one account row with a trailing Settings gear. Recorder setup,
account, plan and workspace options remain in Settings. Selected route state uses
a subtle fill and accessibility traits. Rows retain a 28pt icon slot and 52pt
minimum height and grow with larger text. The entire settings circle is tappable.
The drawer uses secondaryBackground, subtly separated from the conversation canvas.
The supplied outlined lower-case `memora` wordmark is displayed at 96pt wide
above Library, aligned with the row icons. It follows the app's brand ink and
keeps its original letterforms; do not redraw or re-space the geometry.
At accessibility sizes, secondary row values move below the title rather than
competing for a narrow horizontal column.

## Interaction and accessibility

Liquid Glass belongs to navigation, the side menu, the floating capture controls
and the composer. While a root surface scrolls, the native tab row and capture
plus continuously move down and fade out while the composer remains and its
background expands into the old plus slot (not the screen edge); the footer
settles to the nearer side on a display link and restores at the top even for
programmatic scrolls or a shorter list. The composer field width and the 20pt
left/right margins stay fixed, all four corners keep the same radius, and a
visible trailing action button shifts with the background.
Anchor the shared control row to the active tab content's bottom safe area, above
the tab bar when visible and above the keyboard or home indicator otherwise;
`bottomControlsHeight` and `bottomContentClearance` do not change mid-scroll.
Keep one composer and one capture importer mounted across tab visibility changes.
Create-menu actions show a stable action name; input explanations are spoken hints.
The create and composer attachment controls delegate presentation to native Menu,
without custom zoom transitions, measured popovers or timed dispatch delays.
Empty-state capture requests reuse the create actions in a native confirmation
dialog. Attachment opening never replaces the input surface.
Native attachment rows preserve all photo, audio, file,
mention and integration actions; no unimplemented camera or new assistant mode is implied.
Memo creation is presented by the root from Library or a folder, not from the
journal archive. Capture destinations reuse the existing
model/import paths; the system coordinates menu dismissal and the next sheet.
Only the active destination responds to the
shared capture request. Inactive TabView toolbars must never present alongside it.
Search lives in the side menu and names the current destination. It opens the
existing local search UI without changing the selected screen; Ask AI retains
its conversation search sheet. The root Library toolbar uses the former search slot for device status and the
recorder hub. Only a connected recorder's
valid standard Bluetooth Battery Service value is shown as a percentage;
unavailable values are not invented or substituted with the phone battery.
Record-detail playback/share actions are native ToolbarItemGroup items, available
immediately without staggered timers or manually drawn glass backgrounds.
Tools search uses the same toolbar field as Home, Library, Documents and People, keeping the
skills/templates/connectors segments in place. It filters local catalog metadata,
not record contents or connected services. Empty results sit above the keyboard
with a short text hint rather than a large decorative icon.
Skill editing explains missing or over-limit fields inline, keeps procedure text
intact and provides a keyboard Done action. Cancel confirms only meaningful
unsaved changes; no confirmation is needed for an unchanged editor.
Purposeful spring motion remains; Reduce Motion suppresses nonessential movement.
Shared timings are 0.32s for screens, 0.30s for the drawer, 0.22s for controls
and 0.14s for press feedback. First-appearance movement is limited to 8pt;
no staggered entrances are added to ordinary lists or reading pages. The drawer
uses a narrow, low-opacity shadow rather than a heavy floating-panel effect.
Loading reflects real operations; never invent progress or expose private reasoning.

Icon-only controls have accessible names. State uses text/traits/symbols as well
as color. Targets are at least 44pt, with background inside the label. Larger
text wraps/reflows; section tabs become a native menu Picker at accessibility sizes. Use leading/trailing layout. Native
cursor, selection, VoiceOver and Japanese marked-text composition take priority.

## Verification

The cross-screen source inventory and its distinction from runtime coverage are
in [UI_SCREEN_AUDIT](docs/UI_SCREEN_AUDIT.md). The sweep includes secondary
lists, editor sheets, account/plan/onboarding, reading pages and presentation
fixtures. Primary actions use action/actionLabel rather than white on adaptive
tint; native toolbar labels use 28pt inside the system's 44pt platter, while
custom glass controls keep their own 44pt label. Media canvases retain native
gestures, and unconnected services continue to say they are unconnected.

[Research and migration plan](docs/design-refresh/PLAN.md),
[before/after review](docs/design-refresh/REVIEW.md), and
[validation results](docs/design-refresh/VALIDATION.md) live under docs/design-refresh/. Tests cover mention
range edits, scoped evidence/tools, persistence, navigation, Markdown and edit
round trips. Compilation is not visual/device proof. Live provider execution,
microphone, CloudKit and hardware require their actual configuration.

[UI polish review](docs/design-refresh/POLISH.md) records the subsequent candidate-menu,
list hierarchy and empty-state refinements without replacing the original audit.
[Settings and icon review](docs/design-refresh/SETTINGS.md) records the topic
hierarchy, relocated controls, icon metrics and follow-up verification.
[Cross-screen experience review](docs/design-refresh/EXPERIENCE.md) records the
subsequent Library, folder workspace, task, people, document and capture refinements.
[Chat surface review](docs/design-refresh/CHAT_SURFACE.md) records the later
conversation-first header, stable composer, draft navigation and sidebar refinement.


## 2026-10-31 usability refinements

Collection search uses the same local, whitespace-separated AND matching across
Library, folders, the journal archive, people, documents and Tools, with case/width/diacritic
folding. An empty or whitespace-only search shows guidance, with the original
collection hidden. Search submission dismisses the keyboard; clearing the field
focuses it again. No-result guidance scrolls and provides a clear-query action.
Marketplace home searches across skills, templates and services, including custom items. Each full catalog searches its own category. See
[coverage and verification](docs/handoffs/UI_UX_POLISH_2026_10.md).

At accessibility text sizes, content selectors use the native menu Picker,
identifying titles wrap fully, metadata reflows, and Library bulk actions use two
columns. While selecting, Library shows selectable local records and the bulk
bar; sample-removal actions, unrelated sources/shared records and normal row
mutation menus step aside. Task text uses a real Button independent of its
completion control. Keep the system back control in pushed screens and standard
push navigation for Library meetings. Edge-swipe behavior still needs physical
device verification; a successful back-button tap is not that evidence.

## Marketplace — 2026-10-31

The sidebar names the destination マーケットプレイス. Its existing Tools state and
root navigation remain intact. The home shows an installed icon strip and vertical
shelves for skills, summary templates and integrations. Section headings open full
catalogs, and every row opens its existing details. The floating search spans all
catalogs on the home and stays scoped within a category. Search is local metadata
only and never queries a service.
There are no fabricated installs, rankings, reviews or public publisher claims.

Artwork is a static Lucide glyph on a category gradient, clipped to its own
thumbnail. Card labels use semantic colors and system type. Accessibility sizes
wrap full labels and expand cards. No autoplay or decorative animation. Native
push/back, search, menu and sheet behavior owns navigation and creation.
The root plus offers skill creation/import, template creation and MCP registration;
each category offers its relevant actions. Management remains reachable from home,
full catalogs and Settings. Existing service status and approval rules are intact.

Full catalogs and cross-category search reuse the same artwork and cards as the
home shelves. Full-width cards wrap their complete title and description. The
column stays single on wider displays, capped at 680pt for reading. Saved templates
appear once under マイテンプレート, rather than repeating in their category. Disabled
skills and the selected default template retain their status. The connector
catalog uses cards; Ask AI's connector hub retains its native connection list.

The bundled catalog has 48 skills and 55 summary templates. Sixteen existing
skills cover preparation, decision history, blockers, risks, requirements, FAQ,
feedback, comparisons, learning, interview questions, indexes, procedures,
handover, estimates, goals and weekly planning. These workflows read permitted
records/tasks and return sourced answers; they do not grant writes or external
reads. Twelve additional templates cover design, incidents, releases, experiments,
partners, onboarding, mentoring, reading groups, workshops, events and family
discussions. Educational and family summaries do not turn suggestions into tasks.

The 2026-11-14 expansion adds sixteen answer-only skills for learning, writing,
creative work and everyday preparation. Optional category, example prompts and
output descriptions survive JSON/Markdown sharing and older imports. Detail pages
lead with the result and examples, with full instructions in a disclosure.
My tools uses actual skill selection history; enabled skills alone do not count.
Visible category tabs preserve the search query. Accessibility sizes use a native picker.

## Community and connectors — 2026-10-31

Community appears directly below the featured marketplace card. Popular/newest
and personal submissions use actual server state, author names and counters; no
fixture fills an unconfigured service. Publishing previews the exact definition
and exposes public-content rules before submission. Personal skill/template
definitions can also be shared locally and reviewed in the existing editors.

Ask AI's plus and marketplace service cards open the same native connector
sheets: actual connected services, recommendations and unavailable services.
Details put identity, connect/manage and human-readable capabilities first;
access details expand on request. Connection and AI-use permission remain
separate. Provider configuration and execution-time approvals stay intact.

## Official service identity — 2026-10-31

External service marks use the bundled official Gmail, Drive, Notion, GitHub and
MCP artwork across connector lists/details, marketplace cards/search, Ask AI
candidates and selected chips. Preserve aspect ratios and original colors;
service marks do not use the tilted artwork treatment. GitHub uses its supplied
light/dark variants. Device calendar keeps the Lucide calendar because it is
EventKit, not a Google Calendar connection. Google sign-in uses the official G
mark; Apple's OS mark appears only for Apple sign-in. Provider logos keep their
original artwork on white plates for legibility. Navigation/action glyphs remain
Lucide. See docs/CONNECTOR_LOGOS.md for provenance.

## Restrained motion — 2026-11-02

Home, Library and Ask AI content, Library destinations and settings forms
fade in briefly on first appearance. Keep navigation chrome, the composer and
scrolling rows stable; do not replay motion on list updates. Source, recording
and generated-document titles and reading bodies use a short line-opacity reveal
with fixed layout, once per mounted reading surface. Editing does not restart it.
Only a new streaming Ask AI reply receives an introduction, once per message;
arriving prose fades over 200ms in fixed arrival ranges of at most eight characters,
bounded to eight ranges and the latest 64 parsed characters. A later token never
changes an earlier range's opacity. Settled prefixes and history stay fully visible.
No per-frame parsing, timers, blur or per-glyph animation. Reduce Motion shows
text immediately and retains only the existing brief page fade.
Marketplace and export renderers keep their existing presentation.

## Split bottom capture controls — 2026-11-02

The latest requested layout supersedes earlier top-right create guidance. The
compact idle Ask AI field omits its voice-input glyph; the independent plus
opens the recording menu. Focusing the field or dictation gives the composer full width; a paused draft
keeps capture available without clearing it. Its expanded controls keep message voice input and sending.
Capture circles are 52pt with 8pt gaps and 12pt outer margins. Keep separate glass
surfaces without a shared container so native menu rows remain tappable. The
controls belong to a fixed trailing overlay, outside the composer's resizing
layout. Remove their visual menus without animation while typing; do not shrink
or fade native glass. Keep the presentation host mounted so a picker's keyboard
cannot remove its importer. Preserve the editor identity while its background
grows into the former plus slot; the field width stays fixed. Only the settled
collapsed state removes the tabs and plus from hit testing and accessibility;
Reduce Motion uses the short fade, and adding a touch during a settle resumes
from the current value without jumping.
Search/selection retain the bottom edge. The collapsing footer uses a smaller
frost that follows the composer upward and fades from clear to the canvas
colour so scrolling text cannot read through the controls; it falls back to an
opaque background at the same height under Reduce Transparency. Tabs and capture
plus use offset/opacity/scale only (no placeholder swap, materialize or glass
merge); their hit testing and VoiceOver exposure switch only after settling,
and Reduce Motion uses a short opacity change instead of following scroll.
Record, transcript, source, PDF and generated-document details show only the
full-width Ask AI composer; the capture presentation host stays mounted with
its visual plus hidden. Shared received
items also hide creation.
The Ask AI page likewise shows its full-width composer without the capture FAB.
Its empty state plays Assembly once when first shown, then settles to the
static mark; the first answer source row gets a brief Retrieval highlight.
Production thinking remains static. Marketplace keeps its existing
presentation.

Library source glyphs and their indent are removed; selection marks sit beside
metadata without changing title width. Avoid animating the list for individual selection toggles.
The create-menu memo uses the existing source editor in memo mode: body, optional
title and current Library/project destination. Drafts are separate from link/file
addition; note commit and draft removal are atomic. The journal archive's dated entries and existing stored memos are preserved.

## Simplification implementation — 2026-11-14

[Review and validation](docs/UI_UX_SIMPLIFICATION_2026_11_14.md) records the approved
cross-screen changes. Collection records share LibraryRecordRow, documents share
DocumentRow, and settings/editing use native Form sections on the flat canvas.
Person details lead with overview and records; tasks, decisions and journal
archive references expand on demand, keeping unconfirmed name matches separately labelled.
Copy stays directly available under AI replies; sharing, reading aloud and other
answer actions live in its options menu. Active speech retains an immediate stop.
Sources expand without changing their live access checks. Technical settings
explanations expand; availability and send/permission information remain visible.


## Ask AI reference refresh — 2026-11-15

The empty conversation centers the existing, faint Memora mark with three
suggestion capsules above the composer. Suggestions still stage revalidated,
editable requests without sending. The idle composer has a plus, native input,
dictation microphone and a separate voice-conversation waveform button.
Focusing it expands the same native editor above a controls row; model selection
uses AIChatModelSheet, preserves the draft and restores keyboard focus.

The plus opens AIChatAttachmentSheet: camera, photos and files first, then recent
photos, sources/skills, connectors, audio import and Web search. Dispatch picker
presentation after sheet dismissal. Revalidate the originating request context
before importing an attachment. Existing permission strings and camera capture,
photo editor, file import and connector flows are reused.

Dictation shows actual microphone levels, cancel, stop/resume and send. Partial
transcripts append to the existing draft; cancellation restores the pre-dictation
text, including after a pause/resume. The waveform button opens a bounded blue
voice panel. Tapping its microphone finishes and sends the turn through the normal
Ask AI path, including its existing approvals. Finished answers can be read aloud;
the speaker preference persists. Closing leaves the transcript as a draft and
stops listening/reading. Changing workspace, conversation, destination or entering
the background stops voice input. There is no continuous background conversation.

Only Auto and real registered models appear. No fictional model, plan badge or
effort setting is shown. Microphone/provider round trips require actual audio and
a configured AI provider; compilation and UI checks do not prove those paths.

Validation: `bitrig preview -platform iOS` succeeded with the iOS 27.2 SDK.
Composer layout/suggestion checks, composer request race checks, SQLite draft
recovery checks and all eight chat-surface structural guards passed. On Bitrig's
iPhone 18 Pro Max, inspected the idle/typing/attachment/model/dictation/voice
states, file-picker handoff, draft retention and keyboard restoration after
model selection, plus dark appearance and accessibility-large text. The simulator
completed speech and microphone permission prompts but did not establish an
actual speech-to-provider-to-read-aloud round trip. Camera/photo import and
physical-device audio still require their respective runtime checks.

### Live follow-up — Volocal integration

The waveform button now starts foreground Live conversation, superseding the
manual-turn voice behavior described above. Volocal's pipeline, shared
AVAudioEngine with voice-processing echo cancellation, and sentence buffer are
adapted at b731963bac43ab29ca430d7f0e55f7b843cc46e5. Japanese local speech
recognition and Japanese PCM speech synthesis replace the English model stack;
answers still use Memora's selected model and existing submission/approval path.
This is a partial port, not Volocal's completely local Qwen/Parakeet/PocketTTS app.

After one second without a changed transcription, Live submits the utterance.
It streams bounded sentences into the same audio engine while leaving the mic
open for interruption. Speaking during a reply invalidates its generation/audio
revision before stopping that reply. Approval and question cards temporarily
suspend recognition; only their existing visual controls can resolve them.
Pause, close, background, recording takeover, store protection and workspace or
conversation changes stop capture and discard stale callbacks. A nonempty draft,
attachment or mention pauses automatic sending for the existing composer flow;
Live never silently overwrites or auto-sends it. Speaker preference persists.

See `docs/LIVE_CONVERSATION.md` for validation boundaries.


### Attachment and keyboard refinement — 2026-11-15

The chat attachment sheet removes the sources/skills, connector and other-attachment
row. Camera/photos/files, recent photos and Web search remain. Existing @ input
and Marketplace/Settings setup routes remain available.

Ask AI's focused layout and parent stop applying independent layout springs;
controls no longer travel between rows through matched geometry or fade during
keyboard focus changes. The native editor remains mounted. Attachment and model
sheets retain the expanded editing layout. Closing/swiping away the attachment
sheet restores focus if it was focused on entry and the conversation/workspace
is still current. An initially idle composer stays idle. Selecting a media action
dispatches its picker without restoring the keyboard underneath it. Focus origin
checks deliberately exclude draft contents so Japanese IME commitment on blur
cannot suppress keyboard restoration.

Validation: iOS 27.2 preview build succeeded; composer layout/suggestion and eight
chat-surface checks passed. On Bitrig's iPhone 18 Pro Max, verified the removed
row is absent, idle-open/cancel keeps the keyboard closed, focused empty-open/close
restores the keyboard, and focused draft-open/swipe-dismiss preserves the draft
and restores the keyboard. The same native editor stays mounted across these states.

## Ask AI generated interfaces — 2026-11-18

Ask AI can show the official json-render 0.23.1 React/shadcn catalog in a local,
bundled WKWebView within the existing native answer. Forms, tabs, conditionals,
repeats, slots and local state work inside the answer; navigation, source checks
and approvals stay in the existing native surfaces. Generated UI follows Dynamic
Type, appearance and Reduce Motion. A long interface scrolls within a bounded
answer area. There are no CDN or direct external requests from the renderer.
See [runtime integration](docs/ASK_AI_JSON_RENDER.md) for the versioned coverage,
wire formats, action contracts and verification boundaries.

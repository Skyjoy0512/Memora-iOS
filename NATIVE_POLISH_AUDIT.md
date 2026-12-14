# Native polish audit

Date: 2026-12-14
Scope: `App/` (218 view files), the shared components they use, the Japanese UI
copy, and the generated-writing policy.

## Baseline

| Item | Result |
|---|---|
| Branch | `fix/native-sheet-fidelity` at `d56da350` |
| Backup tag | `backup/pre-native-polish-2026-12-14` |
| Working tree | Clean before work |
| Debug build | Succeeded, 13 warnings |
| Release build | Succeeded, 13 warnings |
| Full regression | Exited 0 (186 `PASS` lines, no failing check) |
| Unslop detector | 163 findings / 1566 files |
| Detector mix | 113 fixed text size, 25 unvirtualized list, 10 safe-area, 8 status dot, 5 back gesture, 1 tracked caps, 1 glass |

The detector reads code, not screens. Every hit was opened and classified
before it was changed or accepted.

## Screen groups

| Group | Examples | Treatment |
|---|---|---|
| Approved Figma | Home, calendar connection card/sheet, recording sheet, tab lens | Reproduce and protect; no restyle |
| Own implementation | Knowledge overview/detail, Bridge settings/sharing, Settings roots, Marketplace details, Auth | Review and improve |
| Shared components | `MemoraButtonStyle`, `SettingsLabel`, `MemoraForm`, `SidebarRow`, `MemoraIcon` | Change once, verify every call site |
| System-owned | Status bar, keyboard, share sheet, photo picker, mail composer, permission prompts | Do not rebuild |
| Debug | `BrandLab*`, `*ExampleView`, `*SelfChecks`, `SettingsCategory.diagnostics` | Keep out of the ordinary path and Release |

A Figma node is still only a specification when `node.devStatus.type` is
`READY_FOR_DEV`. No frame's approval was inferred from its name or position.

## Blockers found and fixed

### 1. Knowledge looked like an AI concept, not work

`KnowledgeOverviewView` was titled 「知識」, used a brain glyph, and its empty
state said 「記録から知識を作成しています。完了するとここに表示されます。」.
A folder row said 「このフォルダの知識」.

Changed to:

- title 「決定事項と未解決」 and a checklist glyph;
- folder row 「決定事項と未解決 / 決定1件・確認待ち7件」;
- empty state 「まだ整理されていません」 and progress 「記録を整理中…」;
- detail action 「却下」「編集」 instead of 「この候補を却下する」「内容を修正する」;
- detail title is the item kind (決定 / 未解決 / 提案…), with the duplicate
  section heading removed;
- status metadata collapses 「確認待ち・要確認」 into one signal.

Evidence: `after/knowledge-375.png`, `after/folder-375.png`.

### 2. Settings was not at the bottom right of the sidebar

The footer put the person's avatar at the left with an 11 pt gear badge and a
large black 「新規チャット」 capsule at the right. The documented single Settings
entry is the gear at the bottom right.

Changed the footer to one account row: avatar, name, 「設定」, and a 44 pt gear at
the trailing edge. The new-chat action remains in the Ask AI header; the sidebar
no longer duplicates a primary CTA. `sidebar.settings` is preserved for the
existing test.

Evidence: `before/sidebar-375.png`, `after/sidebar-375.png`.

### 3. The Settings root repeated 「アカウント」

The section header and the row were both 「アカウント」. The row is now
「サインインと同期」 with the value 「このiPhoneのみ」, which says what the screen
actually controls.

Evidence: `before/settings-375.png`, `after/settings-375.png`.

### 4. Bridge was manual-first and could claim 「確認中…」 forever

The pairing form put URL, 8-digit code, certificate fingerprint, and device name
before the QR action. The connected screen showed URL and version before the
useful state, and when the Bridge was stopped it kept 「確認中…」 with no error.

Changed:

- QR is the primary action; manual entry is behind 「手動で接続」;
- connected rows are 接続先, 状態, 最終接続, 共有データ, 最終同期;
- URL and Bridge version are behind 「接続情報」;
- state is `接続済み` / `確認中…` / `未確認` / `応答なし`;
- an offline Bridge shows a plain explanation and keeps the local records;
- 「接続できるエージェント 0件」 became 「エージェントとモデル」 with the
  registered model count when capabilities are unavailable.

Evidence: `before/bridge-connected-375.png`,
`after/bridge-pairing-393.png`, `after/bridge-connected-offline-375.png`.

### 5. Pushed screens lost the edge-swipe back gesture

`SkillDetailView`, `SummaryTemplateDetailView`, and `CallVerifiedView` hid the
system back button and drew a custom one. On a pushed screen that also removes
the interactive pop gesture. Marketplace detail screens now hide the system
button only when they are presented as a sheet; pushed screens use the native
back control. `CallVerifiedView` uses the native back control.

`LegalDocumentView` and `OmiPairingView` keep their custom close because they are
full-screen modal surfaces, where an edge pop is not expected.

### 6. UI text ignored Dynamic Type

Auth, Omi pairing/detail, Home cards/rows, the capture menu/session, device
troubleshooting, and the sidebar used literal `.system(size:)`. A new
`View.memoraFont(_:relativeTo:weight:)` keeps the design point size at the
default content size and scales it with Dynamic Type. Artwork, posters, share
cards, the PDF/slide export, and the debug Brand Lab keep their fixed design
size and are recorded as exceptions.

### 7. Floor-level copy issues

- `0件オン` → `オン（0件）`; `BYOKのみ` → `未設定`.
- `以前: ` → `以前：`, and the same for 理由 / 目的 / 読者 / 判断 / 書類 / 保管.
- `選ぶこともできます` → `選べます`; `質問することもできます` → `質問できます`.
- Memory uses the note glyph instead of a brain.

### 8. The floating AI edit capsule covered the reading surface

The 「AIに編集を指示」 capsule sat above the composer and covered the summary and
transcript text at 375 pt. It is now a pencil action in the record toolbar,
shown only for an editable summary or the notes tab. The transcript has no
floating edit control. The AI instruction composer and its approval flow are
unchanged.

### 9. The note tab repeated its own heading

The tab label 「ノート」 was followed by a body heading 「ノート」. The body heading
was removed; the note text starts directly.

### 10. Marketplace asked the person to choose between two leading controls

The top-leading glass held both a close X and a sidebar hamburger. The
hamburger was removed; the X is the only leading action. The sidebar remains one
action away after closing.

### 11. The journal archive looked static

Stored-entry rows are buttons but had no chevron or hint. They now show a
chevron and 「記録を開きます」. The settings footer and archive explanation were
shortened without dropping the retention/backup facts.

### 12. The Library folder row broke at AX XXXL

The folder cover, title, count and chevron shared one row; the title was squeezed
to three lines and the closing parenthesis landed alone. At an accessibility
size the cover and trailing actions now sit above the text, and the title uses
the full width. Home's folder metadata wraps instead of truncating.

Evidence: `after/library-ax-375.png`, `after/record-375.png`,
`after/note-375.png`, `after/transcript-375.png`,
`after/marketplace-375.png`, `after/journal-archive-375.png`.

## Warnings

| Finding | Decision |
|---|---|
| `TeamTaskBoardView` and `JournalReviewView` used a `VStack` inside a `ScrollView` for task/place lists | Changed to `LazyVStack`/`LazyHStack`; visual pass Not Run |
| Record detail header at AX fills the first viewport; the section picker needs a scroll | Accepted for now; no clipping, content scrolls |
| Sample notice at AX is visually large | Diagnostic-only state; keep |
| `scaleEffect` in press, pull-to-new-chat, photo zoom, tab lens | Intentional interaction/motion; keep |
| `safe-area-off` in camera, splash, mail composer, reference tabs | Full-bleed surface; keep |
| Status dots in recording/playback/device rows | Live state, not decoration |
| Fixed text size in canvases, posters, share cards, slide/PDF export | Approved artwork/export exception |
| `unvirtualized-list` in bounded forms and short menus | Bounded collection; keep and record |

## Review Required

- The sidebar no longer has its own new-chat button. The Ask AI header still
  starts a new chat, and the tab row is unchanged. This restores the documented
  Settings entry; confirm the person does not rely on the sidebar shortcut.
- 「知識」 remains the domain/model word. Only presentation copy changed.
- The QR pairing action uses the shared black capsule primary style; the Figma
  frame for this screen was not marked Ready for Dev, so this is an own-surface
  improvement, not a Figma reproduction.

## Not Run

- Device builds, real Apple sign-in, real Bridge on a second Mac, QR camera.
- VoiceOver reading order on every screen.
- AX XXXL on every screen; only the main flow was measured.
- Before/after model generation with a real provider.
- Windows/Linux Bridge.

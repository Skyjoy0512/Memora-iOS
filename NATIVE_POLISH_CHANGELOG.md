# Native polish changelog

Date: 2026-12-14
Base: `d56da350`

## Group 1 — design review skill and gate

- `.agents/skills/memora-design-review/`: `SKILL.md`, ten references, three
  scripts.
- `.agents/skills/unslop-anything/`: vendored MIT detector at `e56ffb1`.
- `.agents/skills/deslop-ja/`: vendored MIT checker at `3fda6f7`.
- `.agents/skills/VENDORED.md`, `.unslop-anything/chart.md`.
- `tools/checks/native_polish.py`,
  `tools/checks/run-native-polish-checks.sh`,
  `run-anti-slop-checks.sh`, `run-ui-copy-checks.sh`,
  `run-responsive-layout-checks.sh`, `run-generation-quality-checks.sh`.
- `tools/checks/fixtures/japanese-generation-evaluation.json` (13 cases).
- `tools/checks/run-next-generation-checks.sh` runs the polish gate.
- `AGENTS.md` requires the skill and the gate before UI, copy, navigation,
  motion, or prompt changes.

## Group 2 — Knowledge, sidebar, Settings

- `KnowledgeOverviewView`: title 決定事項と未解決, checklist icon, short empty and
  progress copy, section 決定事項, no duplicate 「知識」 menu label.
- `KnowledgeOverviewRow`: 決定事項と未解決 / 記録から整理, checklist icon.
- `KnowledgeProjection`: 決定N件・確認待ちN件.
- `KnowledgeItemDetailView`: kind title, 却下 / 編集 / 確認する, no duplicate
  section heading, single status signal.
- `KnowledgeCorrectionSheet`: 編集, 項目の内容.
- `KnowledgeLedgerView`, `AgentPromptSuggestionRow`,
  `MemoraModel+Knowledge`, `MemoraModel+ScopedAgent`: history/checklist icons
  and 決定 wording.
- `SidebarAccountFooter`: one account row with name, 設定, and a 44 pt gear at
  the trailing edge.
- `FileSidebarView`: no sidebar new-chat action; Ask AI label spaced.
- `RootTabView`: removed the footer new-chat closure.
- `SettingsCategory`: account row renamed サインインと同期.
- `SettingsCategoryView`: memory note icon; オン・N件; 未設定.

## Group 3 — Bridge

- `BridgeSettingsView`: QR primary capsule; 手動で接続 disclosure; connected rows
  接続先/状態/最終接続/共有データ/最終同期; 接続情報 disclosure; offline state
  and explanation; エージェントとモデル with registered count; 更新 label;
  Japanese error mapping in the connection test.
- `BridgeSharingView`: 共有, 共有を有効にする, 決定事項と未解決事項, shorter
  footer.
- `BridgeStore`: `message(for:)` maps URLError and BridgeError to Japanese.

## Group 4 — Dynamic Type and accessibility

- `MemoraTypography`: `View.memoraFont(_:relativeTo:weight:)` and
  `MemoraTypography.scaledStyle(for:)`.
- `HomeCalendarCards`: AX vertical card; fixed 42 pt date tile with an explicit
  exception; `HomeView` AX heading stack.
- `AuthView`, `AuthProviderButton`: scaled text; local continue button grows.
- `OmiPairingView`, `OmiDeviceDetailView`, `DeviceTroubleshootingView`,
  `CaptureMenuSheet`, `CaptureSessionView`, `HomeMeetingNoteRow`,
  `UpcomingEventsRow`, `SidebarAccountFooter`, `FileSidebarView`,
  `LegalDocumentView`: scaled text.
- `AgentPromptSuggestionsView`: fixed 20/16 pt gaps at AX; two suggestions at
  AX.
- `SkillDetailView`, `SummaryTemplateDetailView`, `CallVerifiedView`: native
  back/edge swipe on pushed screens.
- `TeamTaskBoardView`, `JournalReviewView`, `SharedRecordView`: lazy stacks.

## Group 5 — Japanese copy and generation

- Full-width Japanese colons in `AIUserMessageView`, `MeetingBriefSection`,
  `MeetingKnowledgeDiffSection`, `KnowledgeItemDetailView`,
  `JournalReviewView`, `HealthReviewStatusView`, `ProjectSourceDetailView`,
  `LivingDocumentBuilder`, `WeeklyReviewBuilder`, `ReviewStatistics`,
  `PresentationQualityView`, `PresentationSlideEditor`,
  `PresentationEvidencePack`, `CompanyPresentation*`, `DocumentArtifactHistoryView`.
- `SkillEditorView`, `WebResearchSettingsView`: removed 「こともできます」 hedges.
- `ReadabilityGuide`: anti-slop set phrases, concrete facts, no empty sections.

## Group 7 — reading surface and remaining screens

- `MemoraModel`: transient `recordAIEditRequest`.
- `RootTabView`: consumes the request and opens the AI instruction composer;
  removed the floating sparkles capsule.
- `MeetingDetailView`: pencil toolbar action for an editable summary or notes;
  hidden on the transcript.
- `MeetingNotesContent`: removed the duplicate 「ノート」 body heading.
- `ToolsView`: removed the duplicate hamburger; X is the only leading control.
- `JournalArchiveView`: chevron and accessibility hint on stored-entry rows;
  shorter retention copy.
- `SettingsCategoryView`: shorter journal footer.
- `LibraryFolderRow`: cover and trailing actions above the text at AX.
- `HomeMeetingNoteRow`: folder metadata wraps at AX.

## Group 6 — documentation

- `DESIGN.md`: current Home / Library / Ask AI IA, folder browser, journal
  archive, sidebar Settings entry, Knowledge and Bridge entry points. Older
  Journal/Projects sections are marked historical or corrected.
- `NATIVE_POLISH_PLAN.md`, `_AUDIT.md`, `_DECISIONS.md`, `_PROGRESS.md`,
  `_CHANGELOG.md`, `_VALIDATION.md`, `_HANDOFF.md`, `_ROLLBACK.md`.
- `docs/native-polish/`: screen inventory, skill inventory, design review,
  anti-slop before/after, responsive validation, Japanese copy review,
  generation quality, before/after screenshots.

## Commits

| Commit | Subject |
|---|---|
| `7cb6582e` | Add Memora design review skill and native polish gate |
| `6d2e4a72` | Present knowledge as decisions and open questions |
| `c19f5410` | Restore the Settings entry in the sidebar footer |
| `7cf65c6e` | Make Bridge pairing QR-first with an honest offline state |
| `b41c49ff` | Scale UI text and restore native navigation at accessibility sizes |
| `d432ca58` | Use concrete Japanese copy and punctuation across screens |
| `3f906f09` | Add anti-slop rules to the shared writing policy |
| HEAD of this branch | Record native polish audit, decisions and screenshots |
| `5e61c8dd` | Finish the record reading surface and remaining screens |

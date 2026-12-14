# Screen inventory

Date: 2026-12-14
Classification: **A** approved Figma, **B** own implementation, **C** shared
component, **D** system-owned, **E** debug/internal.

A Figma frame is A only after a read-only `use_figma` call returns
`node.devStatus.type == READY_FOR_DEV`. The list below records the current
implementation surface, not an inferred approval.

## Places

| Surface | Class | Review | Notes |
|---|---|---|---|
| Home (`HomeView`, `HomeCalendarCards`, `HomeMeetingNoteRow`, `SampleNoticeRow`) | A/B | Reviewed | Calendar card, sample notice, minute rows, empty/search, composer clearance |
| Library (`LibraryView`, `LibraryCollectionView`, `LibraryFileRow`, `LibraryFolderRow`) | A/B | Reviewed | Folder browser, search, selection, move/delete |
| Ask AI (`SearchView`, `AskAIHeader`, composer, suggestions) | A/B | Changed | Empty mark, suggestion icons, model/attachment sheets |
| Sidebar (`FileSidebarView`, `SidebarAccountFooter`) | B | Changed | Account row with Settings gear; new chat stays in Ask AI |
| Settings root (`SettingsView`, `SettingsCategoryView`) | B | Changed | Account row renamed; native Form sections |
| Marketplace (`ToolsView`, `SkillDetailView`, `SummaryTemplateDetailView`) | B | Changed | Back gesture restored on pushes |
| Record detail (`RecordDetailView` and extensions) | A/B | Not changed | Reading surface, transcript, playback, summary actions |
| Note editor | A/B | Not changed | Inline editing and draft recovery |
| Journal archive (`JournalArchiveView`, `LifeLogEntryDetailView`) | B | Not changed | Stored entries only; no create, no timeline |
| Tasks (`TasksView`, `TeamTaskBoardView`) | B | Reviewed | Board list virtualization is a warning |
| Documents / People | B | Not changed | Native lists and detail forms |
| Knowledge (`KnowledgeOverviewView`, `KnowledgeOverviewRow`, `KnowledgeItemDetailView`, `KnowledgeLedgerView`, `KnowledgeCorrectionSheet`) | B | Changed | Presentation copy, icons, status metadata |
| Bridge (`BridgeSettingsView`, `BridgeAgentListView`, `BridgeSharingView`) | B | Changed | QR-first, connected summary, offline state |
| Auth (`AuthView`, `AuthProviderButton`) | B | Changed | Scaled text, honest blocked providers |
| Device (`OmiPairingView`, `OmiDeviceDetailView`, `DeviceTroubleshootingView`) | B | Changed | Scaled text; real device states unchanged |
| Calendar sheet (`CalendarConnectionSheet`) | A | Protected | Native sheet geometry; scaled metrics already used |
| Recording sheet (`CaptureSessionView`, `CaptureMenuSheet`) | A/B | Changed | Scaled text; live meter unchanged |

## Shared components

| Component | Class | Review |
|---|---|---|
| `MemoraTypography` + `memoraFont` | C | Changed; new scaled-size helper |
| `MemoraSpacing`, `MemoraPalette`, `MemoraBrandTokens` | C | Protected |
| `MemoraIcon`, `MemoraIconRendering`, `MemoraInterfaceIcon` | C | Reviewed; Lucide only |
| `MemoraButtonStyle`, `SettingsLabel`, `SettingsValue`, `MemoraForm` | C | Reviewed |
| `RootTabBar`, `RootTabGlassOverlay`, `RootTabView` | C | Protected |
| `MemoraSymbol`, `MemoraWordmark` | C | Protected |
| `RecordDetailView` rows, `DocumentRow`, `LibraryRecordRow` | C | Reviewed for reuse |

## System-owned

Status bar, home indicator, keyboard, share sheet, photo picker, mail composer,
permission prompts, app switcher, system menus and alerts. These are not
rebuilt from a Figma mockup.

## Debug/internal

`BrandLab*`, `*ExampleView`, `*SelfChecks`, `SettingsCategory.diagnostics`,
`PerformanceLogView`, `MotionLoadingGalleryView`. Debug routes must not be
reachable in Release; they are excluded from the artwork/copy exceptions only
where the file name is explicit.

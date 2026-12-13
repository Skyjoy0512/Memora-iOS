# Memora UI — implementation progress

Updated: 2026-12-13. Branch `feat/figma-fidelity`, base `68d55d08`
(`feat/intelligence-completion`, which contains `79d389b7` and 39 later
commits). The review commit is an ancestor; it was not checked out or reset to.

States: **Not Started**, **In Progress**, **Implemented** (code exists and the
app builds), **Verified** (the named check or screenshot ran), **Blocked**
(needs a service, account or device).

## Phase 0 — Baseline

| Task | State | Evidence |
| --- | --- | --- |
| 0.1 Git status, branch, HEAD, remotes | Verified | clean tree at `68d55d08`; `github/main` is `79d389b7`, an ancestor |
| 0.2 Recovery point | Verified | tag `backup/pre-figma-fidelity` at `68d55d08` |
| 0.3 Work branch | Verified | `feat/figma-fidelity` |
| 0.4 Debug build | Verified | `bitrig build` succeeded before UI edits |
| 0.5 Baseline quality suite | Verified | `run-next-generation-checks.sh` exit 0 before UI edits |
| 0.6 Baseline Home screenshot | Verified | `docs/figma-work/before/home.png` |
| 0.7 AGENTS and intelligence docs read | Verified | AGENTS.md, INTELLIGENCE_* and completion docs |
| 0.8 Figma references | Verified | 8 node screenshots in `docs/figma-work/figma/`; motion context for splash |

## Phase 1 — Figma and tokens

| Task | State | Evidence |
| --- | --- | --- |
| 1.1 Design context and metadata for 8 nodes | Verified | Figma MCP session |
| 1.2 Splash motion context | Verified | 2 s timeline, three tracks |
| 1.3 Static assets downloaded | Verified | login photo, sheet photo, Google Calendar, info mark |
| 1.4 Existing tokens audited | Verified | palette, typography, spacing, icon, glass, brand tokens |
| 1.5 Mapping document | Verified | `UI_FIGMA_MAPPING.md` |

## Phase 2 — Splash and Login

| Task | State | Evidence |
| --- | --- | --- |
| 2.1 Splash timeline value type | Verified | `run-splash-timeline-checks.sh` |
| 2.2 Splash native renderer | Implemented | `MemoraSplashView` |
| 2.3 Reduce Motion still frame | Implemented | timeline settles immediately |
| 2.4 Launch screen symbol 146 × 54 | Implemented / build-verified | token 146; static asset padded to 146 × 108 so the mark sits 27 pt above centre; OS snapshot cache prevented a clean visual check |
| 2.5 Login photo, mark and wordmark | Verified / Implemented | `login-393.png`; photo, mark and wordmark at 136/97 pt |
| 2.6 Sign-in button states | Verified / Implemented | Apple and Google capsule buttons explain the absent service; no account is created |
| 2.7 Terms/privacy | Verified / Implemented | underlined labels explain that the public pages are not configured |
| 2.8 Full-screen presentation | Verified / Implemented | `fullScreenCover`, close and local-continue controls; Settings push keeps back navigation |

## Phase 3 — Sidebar, Home, Calendar

| Task | State | Evidence |
| --- | --- | --- |
| 3.1 Sidebar width and order | Verified | `sidebar-393.png`; width 293, rows 46, wordmark 97, footer 67 |
| 3.2 Real recent records | Implemented | newest non-sample meetings; empty when the store is empty |
| 3.3 Real chat history | Implemented | project chats and Ask AI questions, newest first |
| 3.4 Footer profile and new chat | Verified | profile 48 opens Settings; new chat 142 × 48 starts Ask AI |
| 3.5 Calendar disconnected card | Verified | `home-disconnected-393.png`; real date, iOS/Google sheet |
| 3.6 iOS permission states | Implemented | request only on tap; denied message offers Settings; connected-empty verified |
| 3.7 Connected event card | Verified | `home-connected-393.png`; real data hook; keeps recording sheet |
| 3.8 Empty connected state | Verified | `home-connected-empty-393.png` |
| 3.9 Google Calendar | Blocked | no OAuth/API implementation; button explains |

## Phase 4 — Recording sheet

| Task | State | Evidence |
| --- | --- | --- |
| 4.1 400 pt card, grabber, close | Verified / Implemented | `recording-393.png`; native sheet, 33 corner, grabber, close |
| 4.2 Title and 32 pt timer | Verified / Implemented | real `recordingTitle` and elapsed; timer leaf only |
| 4.3 Live waveform | Implemented | live level history; dotted baseline; not exercised with a real microphone |
| 4.4 Pause/resume/finish | Implemented / existing | engine paths unchanged; double-tap guard retained |
| 4.5 Details, markers, power options | Implemented | large detent keeps the existing editor, markers and power menu |
| 4.6 Error and interruption states | Implemented / existing | existing alerts and recovery unchanged |

## Phase 5 — Visual validation

| Task | State | Evidence |
| --- | --- | --- |
| 5.1 Light 393 × 852 captures | Verified | 8 screens in `docs/figma-work/after/` |
| 5.2 Dark captures | Verified | Home, sidebar, sheet, recording, splash |
| 5.3 Figma diff and 2 pt checks | Verified | `84:53`: sheet top/rows/title left exact, hero bottom +1, title top +1; hero SSIM 0.9879. Card width +6 pt and SF/Inter glyph width are documented |
| 5.4 Dynamic Type / Reduce Motion | Partial | Reduce Motion static splash; calendar/recording/sidebar accessibility captures; login text remains fixed |
| 5.5 Accessibility audit | Partial / blocked | labels and Dynamic Type on sheets/sidebar; VoiceOver/IME need a device |

## Phase 5.1 — Presentation repair (2026-12-13)

| Task | State | Evidence |
| --- | --- | --- |
| 5.1.1 Dev Status audit | Verified | Read-only `use_figma` `node.devStatus` = `READY_FOR_DEV` for `84:53`; `get_metadata` does not expose it |
| 5.1.2 Calendar sheet double animation | Verified | Native `.sheet`; genuine Home tap; video and 50 ms open/swipe-close/reopen/button-close frames |
| 5.1.3 Recording sheet native path | Verified | Native `.sheet`; cycle video; no second layer |
| 5.1.4 Compact live meter | Verified | `RecordingMeterPolicyChecks`; synthetic-level frame shows bars; real mic not run |
| 5.1.5 Presentation inventory | Verified | `UI_PRESENTATION_AUDIT.md` |
| 5.1.6 AGENTS presentation rule | Verified | `AGENTS.md` |
| 5.1.7 Shared sheet configuration | Implemented | `MemoraSheetConfiguration` / `.memoraSheet`; calendar and recording use it |
| 5.1.8 84:53 full reproduction | Verified | Latest Figma assets/assets; positions 0–1 pt; hero SSIM 0.9879; permission allow/deny exercised; `calendar-connect-84-53.png` |
| 5.1.9 Reusable Figma workflow | Verified | `docs/FIGMA_FIDELITY_WORKFLOW.md`; AGENTS rules for Dev Status, MCP order, metadata sparsity, assets, inset sheet and visual regression |


## Phase 5.2 — Ready-for-dev batch (2026-12-13)

| Task | State | Evidence |
| --- | --- | --- |
| 5.2.1 22-frame Dev Status scan | Verified | 37 top-level frames, 22 `READY_FOR_DEV`; `UI_READY_BATCH_REPORT.md` |
| 5.2.2 Legal Terms / Privacy | Verified | `LegalDocumentView`; 89:53/162/203/312; draft notice retained |
| 5.2.3 Recording cancel alert | Verified | `RecordDiscardAlert`; 82:35; 300 × 184 card/22% scrim |
| 5.2.4 Device select/search/connected/help | Verified | `OmiPairingView`, `DeviceTroubleshootingView`; 70:30/65:2292/71:29/74:29 |
| 5.2.5 Omi details | Partial | `OmiDeviceDetailView`; real info; unsupported settings marked 準備中 |
| 5.2.6 Generic Bluetooth details | Blocked | 78:29; no generic BLE audio path |
| 5.2.7 FAB add sheet | Verified | `CaptureMenuSheet`; 92:2916; native 267 pt inset sheet |
| 5.2.8 Login / Splash / Sidebar / Home / Recording | Passed with recorded differences | Existing implementations audited; Home heading aligned to `会議ノート`; sample lists not injected |
| 5.2.9 Full regression | Verified | `run-next-generation-checks.sh` exit 0, 151 passed lines; Debug/Release builds passed |

## Phase 6 — Intelligence P0

| Task | State | Evidence |
| --- | --- | --- |
| 6.1 State separation audit | Verified | semantic predicates; context, brief, projection, living documents audited |
| 6.2 Projection must not count a proposal as a decision | Verified | `KnowledgeCoreChecks` decision count 1 with a proposal present |
| 6.3 Stale proposal confirmation | Verified | older proposal closes as withdrawn; newer value untouched |
| 6.4 Evidence retention and history | Verified | cross-meeting evidence retained; same-source quote replaced |
| 6.5 Privacy gate | Verified (existing) | `KnowledgeAccessPolicy` is fail-closed; core checks |
| 6.6 Async/write queue | Verified (existing) | `KnowledgeWriteQueueChecks`, store checks |

## Phase 7 — Verification and delivery

| Task | State | Evidence |
| --- | --- | --- |
| 7.1 Debug and Release builds | Verified | Debug and Release iOS Simulator builds passed on the final 84:53 assets |
| 7.2 Full next-generation suite | Verified | `run-next-generation-checks.sh` exit 0, 151 passed lines after the final 84:53 code/assets |
| 7.3 Performance measurement | Partial | 10k knowledge context 72.59 ms; model-ready launch 3.44–8.25 ms; total launch/scroll/memory Not Measured |
| 7.4 Commit list and HEAD | Verified | `7b9e3738`; see `UI_FINAL_REPORT.md` |
| 7.5 Push | Verified | `fix/native-sheet-fidelity` pushed to origin and github |

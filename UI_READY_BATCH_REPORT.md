# Memora — Ready-for-dev batch report

Date: 2026-12-14. Branch `fix/native-sheet-fidelity`, starting from `74dd44bb`.
Recovery tag: `backup/pre-ready-batch` (`74dd44bb`).

## 1. Figma scope

File `EoiMnxa7Htd1wSWobEjYCP`, page `Work_v2` (`57:1529`). A read-only
`use_figma` scan found **37 top-level frames**, of which **22** have
`node.devStatus.type == "READY_FOR_DEV"`:

`57:1539`, `57:1564`, `57:1589`, `57:1614`, `57:1642`, `57:1682`, `57:1810`,
`57:2131`, `61:2247`, `65:2292`, `70:30`, `71:29`, `74:29`, `74:81`, `78:29`,
`82:35`, `84:53`, `89:53`, `89:162`, `89:203`, `89:312`, `92:2916`.

`get_metadata` was not used as a specification: it can return only the frame
(the 84:53 lesson). `get_design_context` (`swift`/`swiftui`), `get_screenshot`,
`get_variable_defs`, `download_assets`, `get_motion_context` and
`get_interaction_context` were used per screen. `get_interaction_context`
reported no prototype wiring on the inspected frames.

## 2. Screen status

| Node | Screen | Status | Implementation / evidence | Differences |
| --- | --- | --- | --- | --- |
| 57:1539 / 57:1564 / 57:1589 | Login (three photo variants) | **Passed** | `AuthView`, `AuthProviderButton`; `login-393.png` | The three frames share identical copy and buttons and differ only in photography; one is used. The optional account screen keeps its close and "このiPhoneで続ける" controls because it is not a mandatory gate. Bottom block aligned. |
| 57:1614 / 57:1642 | Splash Light / Dark | **Passed** | `MemoraSplashView`, `MemoraSplashTimeline`; `splash-light-1.5-393.png` | OS launch screen is system-owned; the SwiftUI timeline/Reduce Motion is the verified surface. |
| 57:1682 | Sidebar | **Passed (differences)** | `FileSidebarView`, `SidebarHeaderView`; `sidebar-393.png`, `responsive-sidebar-393.png` | Real data leaves recent/chat sections empty; Tasks, Documents and People now use the same full-width rows as Home and the drawer width is `min(320, 74.5%)`. No fabricated chat titles. |
| 57:1810 | Home, calendar disconnected | **Passed (empty + review list)** | `HomeView`, `HomeMeetingNoteRow`, `UpcomingEventsRow`; `home-393.png`, `home-samples-393.png`, `responsive-home-393.png` | The Figma sample meetings are not injected into production. The review fixture validated the `会議ノート` / `日付順` heading, the actual date heading and the title/time/folder row. Calendar cards now fill the row between 16 pt margins at 375/393/440 instead of a fixed 361 pt. |
| 57:2131 | Home, calendar connected | **Passed (empty connected)** | `HomeView`, `HomeCalendarEventCard` | The sample event is not stored. Real EventKit events drive the connected card; the sample list state is Not Run. |
| 61:2247 | Recording sheet | **Passed (layout); live mic Not Run** | `CaptureSessionView`, `RecordingWaveform`; `recording-393.png` | Live microphone waveform is not verified; the synthetic fixture proves the renderer only. |
| 82:35 | Recording / Cancel confirmation | **Passed** | `RecordDiscardAlert`; `recording-cancel-confirmation-393.png`, `responsive-discard-375.png` | 300 × 184 glass card at 375/393/440, 22% scrim, 132 × 48 pills. Below 348 pt the card narrows to the available width and its buttons reflow. Presented with the native full-screen cover transition; the Figma is a static alert frame. |
| 84:53 | Calendar / Connect | **Passed (documented native difference)** | `CalendarConnectionSheet`; `calendar-connect-84-53.png`, `responsive-calendar-393.png` | Full-width hero and 24 pt content padding, no `sheetScale` or fixed 323 pt column. At 393 the native card is 377 × 546 at top 298 vs Figma 371 × 523 at top 321; internal rows remain within 4 pt of Figma. AX XXXL uses `.large` and scrolls to the final action. |
| 70:30 | Device / Select | **Passed (Omi)** | `OmiPairingView` select; `device-select-393.png` | Omi is live; `その他のデバイス` explains that generic BLE direct connection is not implemented. |
| 65:2292 | Device / Searching | **Passed (review); real BLE Not Run** | `OmiPairingView` searching; `device-search-393.png` | Simulator uses the manager review state; real BLE scan needs a device. |
| 71:29 | Device / Connected | **Passed (review); real BLE Not Run** | `OmiPairingView` connected; `device-connected-393.png` | Review fixture; real connection state comes from `OmiPairingManager`. |
| 74:29 | Device / Troubleshooting | **Passed** | `DeviceTroubleshootingView`; `device-help-393.png` | Used for not-found/failed/Bluetooth-off/unauthorized; unsupported environment explains the simulator limit. |
| 74:81 | Device / Details — Omi | **Passed (limits)** | `OmiDeviceDetailView`; `device-details-393.png` | Real name/battery/firmware/model/manufacturer. Firmware update, offline sync, auto sync, sync notifications and diagnostics are visibly marked 準備中; no fake toggles. The transcription-language row opens the real setting. |
| 78:29 | Device / Details — Generic Bluetooth | **Blocked** | — | No generic BLE audio/connection path exists; the select card explains this rather than showing a fake connection. |
| 89:53 / 89:162 | Legal / Terms of Service | **Passed** | `LegalDocumentView`, `LegalDocument.terms`; `legal-terms-393.png`, `legal-terms-89-53.png` | Mobile and Full Content are one scrollable document. Draft notice retained; not presented as a published or legally reviewed policy. |
| 89:203 / 89:312 | Legal / Privacy Policy | **Passed** | `LegalDocumentView`, `LegalDocument.privacy`; `legal-privacy-393.png` | Same draft status; entry from Login and Settings. |
| 92:2916 | FAB / Add — Liquid Glass | **Passed** | `CaptureMenuSheet`; `fab-add-menu-393.png` | Native 267 pt inset sheet with grabber, three rows and subtitles. No custom Liquid Glass morph; the native sheet is the design's card. |

## 3. Measurements

| Screen | Measurement | Result |
| --- | --- | --- |
| Legal `89:53` | Eyebrow top / title top / notice card | 129/162/278 vs Figma 130/162/279 (≤1 pt); card 91 pt tall |
| Device select `70:30` | Card 345 × 132, radius 22, gap 12 | Matched at 393; card fills 24 pt margins at 375/440; native nav is about 10 pt lower |
| Device search `65:2292` | Rings centre 310, outer 280, title 513 | Rings 311, outer 280; title within ~5 pt |
| Device connected `71:29` | Check circle 80, button 345 × 48 | Circle/title within a few points; button at 741 |
| Device help `74:29` | Card 345 × 336, four rows | Card top 243, bottom 575; native nav difference |
| Home `57:1810` | Meeting row | `HomeMeetingNoteRow`: 16 medium title, 13 time/duration, 12 folder; no leading icon/chevron. Date heading `12月13日（日）` matches Figma |
| Calendar `84:53` | Sheet top / rows / hero | 298; 623/685; hero bottom 506; card bottom 844; 24 pt content padding |
| FAB `92:2916` | Card 377 × 267, rows 62 | Card top 578 vs 577; row text within ~5 pt |
| Cancel `82:35` | Card 300 × 184, title 359, buttons 456 | Card 334–517; title 359; buttons 456 |

SSIM was measured with `skimage.metrics.structural_similarity` on the full
393 × 852 frame (device details top crop). It is a reference, not a pass
decision:

| Screen | SSIM | Note |
| --- | --- | --- |
| Legal Terms | 0.6250 | Dense text; SF Pro vs Figma Inter/Noto; line wrapping differs |
| Legal Privacy | 0.6484 | Same |
| Device Select | 0.9102 | Native nav offset and SF font |
| Device Searching | 0.8587 | Review state; native nav |
| Device Connected | 0.9058 | Native nav |
| Device Help | 0.7658 | Native nav and taller card |
| Device Details | 0.3634 | Figma frame 1609 pt; top crop only, native nav; not a full-screen comparison |
| FAB | 0.8231 | Row text offset/glass material |
| Cancel | 0.7803 | Glass vs white-backed alert, full-screen cover |
| Calendar `84:53` | 0.8644 (hero 0.9883) | Prior pilot; hero meets 0.98 |
| Splash | 0.9902 | Meets 0.98; OS launch screen is system-owned |
| Login | 0.5157 | Photo crop/contrast and added local/close controls |
| Sidebar | 0.7243 | Real/empty recent sections; added search/compact group |
| Home disconnected | 0.8318 | Figma sample meeting list vs real empty state; new meeting row validated with a temporary review fixture |
| Recording | 0.7658 | Native sheet/fixture waveform; live mic not run |

## 4. Builds and tests

- `HomeMinutesChecks`: **passed** after changing the Home date headings to
  actual dates; grouping order, history bound, search and empty assertions are
  unchanged.
- `run-next-generation-checks.sh`: **exit 0**, 170 passed lines and no
  failures on the final responsive tree.
- Debug iOS Simulator: **BUILD SUCCEEDED** (13 existing warnings).
- Release iOS Simulator: **BUILD SUCCEEDED** (13 existing warnings).
- Screens: captured on `Memora-Figma-393` (393 × 852), `Memora-Composer-375`
  (375 × 812) and iPhone 18 Pro Max (440 × 956), iOS 27.2, light, Large Dynamic
  Type unless noted.

## 5. Native presentation

- Calendar: native `.sheet`, measured compact detent (535 pt at 393), 30
  corner, full-width content and 24 pt padding; no content scale. AX sizes use
  `.large` and scroll. Not a full-screen cover or custom card transition.
- Recording: native `.sheet`, 400 pt compact; the discard alert is a separate
  full-screen modal with a 22% scrim and the Figma card.
- FAB: native 267 pt inset sheet with a grabber; not a hand-built floating
  card. `docs/figma-work/video/fab-add-sheet-cycle.mov` and the 50 ms
  open/close strips show only the sheet moving while the background dims in
  place.
- Device/legal: native sheet/navigation chrome; the Figma compact nav is
  10–35 pt higher than the native navigation bar.

## 6. Blockers and limits

- **Generic Bluetooth (`78:29`, part of `70:30`)**: Blocked. The app has no
  generic BLE audio/connection path; the card explains it and points to the
  existing written-audio import. No device or battery is fabricated.
- **Omi settings (`74:81`)**: firmware update, offline sync, auto sync, sync
  notifications and diagnostics are not implemented; they are marked 準備中.
- **Real BLE** (scan/connect/battery/Omi details) needs a physical iPhone; the
  Simulator captures use the manager's review states and are labelled.
- VoiceOver, Japanese IME, real microphone waveform and a physical-device run
  are still Not Run.
- The legal reader uses scaled metrics; the device flow and add sheet keep the
  Figma point sizes. The calendar sheet, discard alert, sidebar and composer
  were checked at AX XXXL: the sheet scrolls to its final action, sidebar labels
  wrap, and the composer height scales. The Home empty state still scrolls
  behind the floating composer at AX sizes rather than fitting in one screen.
- Legal, Device Select, Device Details and the discard alert were also
  captured in Dark (`legal-terms-dark-393.png`, `device-select-dark-393.png`,
  `device-details-dark-393.png`, `recording-discard-dark-393.png`). The Omi
  product photo gets a white rounded tile, the Bluetooth glyph is a template,
  and the discard alert's primary button uses the semantic action colors.
  The Home sample list and FAB were not separately captured in Dark; both use
  the semantic palette.
- Legal text is a Figma draft, not a legal review or a published document.
- The Figma compact navigation bar is not reproduced; the native bar is kept.
- The cancel alert uses the native full-screen cover transition; the Figma
  frame is static.

## 7. Commits and delivery

- `73d70c00` — Ready-for-dev legal, device, cancel and add-sheet screens.
- `a5f250b4` — per-screen verification report, measurements and blockers.
- `9b34676b` — add-sheet motion evidence.
- `4242a595` — Home meeting-note rows and dark device surfaces.
- `3a90fb26` — actual Home date headings and the updated grouping check.
- Branch: `fix/native-sheet-fidelity`; pushed to `origin` and `github`; the
  preview was refreshed after the code commit.
- Recovery: `backup/pre-ready-batch` (`74dd44bb`); revert the batch commits to
  restore the previous screens. No data migration or record deletion is part
  of this batch.

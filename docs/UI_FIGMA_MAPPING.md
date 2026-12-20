# Memora UI — Figma mapping

Figma file: `EoiMnxa7Htd1wSWobEjYCP`, page `Work_v2` (`57:1529`).
Design basis: 393 × 852 pt. Layout values are guidance; SwiftUI safe area,
Dynamic Type and device width decide the final frame.

2026-12-19 QA recheck: a read-only `use_figma` call re-read `node.devStatus`
on `Work_v2`; the approved frames in this table (for example `84:53`,
`57:1682`, `57:1810`, `92:2916`) returned `READY_FOR_DEV`, and no Figma node
was edited. The Ask AI suggestion and transcript surfaces changed in this pass
have no `READY_FOR_DEV` frame, so they were checked against `DESIGN.md` /
`NATIVE_QUALITY.md` and simulator captures rather than treated as approved
Figma specs. The existing `84:53` pilot measurements remain in
`UI_PRESENTATION_AUDIT.md`; the current built-in-simulator capture matches its
relative structure and native-sheet deviations.

## Node → SwiftUI

| Figma node | Screen | SwiftUI owner | State |
| --- | --- | --- | --- |
| `57:1614` | Splash Light | `UILaunchScreen` + `MemoraSymbol.imageset` | Implemented as static launch; custom animated splash removed 2026-12-20 |
| `57:1642` | Splash Dark | same, color scheme drives ink/background | Implemented as static launch; custom animated splash removed 2026-12-20 |
| `57:1589` | Login / Signup | `AuthView`, `AuthProviderButton` | Implemented, sign-in service not connected |
| `57:1682` | Sidebar | `FileSidebarView`, `SidebarHeaderView`, `SidebarAccountFooter` | Implemented |
| `57:1810` | Home, calendar disconnected | `HomeView`, `HomeMeetingNoteRow`, `UpcomingEventsRow`, `CalendarConnectCard`, `CalendarConnectionSheet` | Implemented |
| `84:53` | Calendar / Connect — B Editorial (`READY_FOR_DEV`) | `CalendarConnectionSheet` | Implemented 2026-12-13; Google Calendar service absent |
| `57:2131` | Home, calendar connected | `HomeView`, `UpcomingEventsRow`, `HomeCalendarEventCard` | Implemented |
| `61:2247` | Recording sheet | `CaptureSessionView`, `RecordingWaveform`, `RecordingTimerText` | Implemented as a native sheet |
| `82:35` | Recording / Cancel confirmation | `RecordDiscardAlert` | Implemented; 300 × 184 glass alert over a 22% scrim |
| `70:30` | Device / Select — Refined | `OmiPairingView` select state | Implemented; Omi live, generic Bluetooth blocked |
| `65:2292` | Device / Searching | `OmiPairingView` searching state | Implemented; review fixture for Simulator |
| `71:29` | Device / Connected | `OmiPairingView` connected state | Implemented |
| `74:29` | Device / Troubleshooting | `DeviceTroubleshootingView` | Implemented |
| `74:81` | Device / Details — Omi | `OmiDeviceDetailView` | Implemented; unsupported settings marked 準備中 |
| `78:29` | Device / Details — Generic Bluetooth | — | Blocked: no generic BLE audio path in this build |
| `89:53` / `89:162` | Legal / Terms of Service | `LegalDocumentView`, `LegalDocument.terms` | Implemented as one scrollable draft |
| `89:203` / `89:312` | Legal / Privacy Policy | `LegalDocumentView`, `LegalDocument.privacy` | Implemented as one scrollable draft |
| `92:2916` | FAB / Add — Liquid Glass | `CaptureMenuSheet` | Implemented as the native 267 pt inset sheet |

## Static assets

| Figma asset | Local asset | Use |
| --- | --- | --- |
| Login background photo (`59a48cf4…png`) | `LoginBackground` | Full-screen login background |
| Ambient hero gradient (`f2813a…png`) | `CalendarAmbientGradient` | 204 pt hero background |
| Google sign-in mark | `account.google` (existing) | Google sign-in button |
| Apple sign-in mark | SF Symbol `apple.logo` | Apple sign-in button |
| Apple Calendar mark (`a08aeb…png`) | `CalendarApple` | Hero badge and Apple row |
| Google Calendar mark (`b5bc33…png`) | `CalendarGoogle` | Hero badge and Google row |
| Omi pendant (`763e2e…png`) | `DeviceOmiPendant` | Device select card and details header |
| Bluetooth device glyph (`7ca95e…svg`) | `DeviceBluetoothGlyph` | Device select card and searching rings |

The temporary Figma MCP asset URLs are not referenced by app code.

## Deliberate deviations

- **Login is optional, not a gate.** Memora still starts locally; the Figma
  login is the account screen opened from Settings. A close control and a
  "このiPhoneで続ける" control are added because the Figma frame has no
  dismissal and the local-first path must remain reachable.
- **Apple/Google sign-in are not connected.** The buttons keep the approved
  labels but explain that the service is not connected instead of creating a
  fake account. The existing Keychain/account model is untouched.
- **Terms and privacy links are not fabricated.** Their text is present; tapping
  explains that the public pages are not configured. No placeholder URL is
  written.
- **Google Calendar is not faked.** Its button explains that the Google
  Calendar connection is not implemented. Only the iOS/EventKit path requests
  permission and reads events.
- **Sidebar keeps the existing destinations.** Home, Library, AskAI and
  Marketplace lead the list; Tasks, Documents and People remain reachable in
  the Library group so the repository's navigation contract is not broken.
  Recent records and real chat history replace the Figma sample titles.
- **Sidebar Settings entry.** The 48 pt profile opens Settings; the standalone
  gear in the old footer is replaced by the profile as the single visible entry
  point required by the new frame.
- **Recording details stay reachable.** The 400 pt native card follows the
  frame's content; the editor/markers/power options remain available by pulling
  the sheet to its large detent, so no existing recording function is removed.
- **The calendar card uses the native inset sheet.** `84:53` is a 371 × 523
  card inset 11 pt. On iOS 26+ a fixed-detent native sheet draws a 377 × 523
  card inset 8 pt and scales its content by 377/393; `CalendarConnectionSheet`
  multiplies design points by 393/377 and ignores the bottom safe area for the
  compact card so the rendered content matches the frame. The 6 pt card width
  and 3 pt side inset are recorded in `UI_PRESENTATION_AUDIT.md`. There is no
  custom dim, `fullScreenCover` or card transition.
- **Waveform is live.** The waveform is drawn from the real input level; the
  Figma bitmap is not shipped.
- **Legal screens are one scrollable document.** The Mobile and Full Content
  frames share the same text; the app keeps the draft notice and does not claim
  the policy is legally reviewed or published.
- **Generic Bluetooth is blocked.** The `78:29` detail and the
  `その他のデバイス` scan have no BLE audio/connection implementation in this
  build, so the card explains the limitation instead of faking it.
- **Omi settings that are not implemented are marked 準備中.** Firmware update,
  offline sync, auto sync, sync notifications and diagnostics remain visible
  but do not pretend to work; the transcription-language row opens the real
  setting.
- **Native navigation chrome.** The device/legal frames use a compact custom
  nav bar; the app keeps the native navigation bar, which is about 10–35 pt
  lower depending on the screen.
- **The Figma mark loop is not played.** The exported timeline loops a
  two-second mark entrance; the sheet keeps the settled mark so a settings
  surface does not read as processing.
- **The system font substitutes Inter.** The Japanese title is narrower than
  the frame (157 vs 175 pt); row/card geometry is unaffected.

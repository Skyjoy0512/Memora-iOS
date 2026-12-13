# Memora UI — Figma mapping

Figma file: `EoiMnxa7Htd1wSWobEjYCP`, page `Work_v2` (`57:1529`).
Design basis: 393 × 852 pt. Layout values are guidance; SwiftUI safe area,
Dynamic Type and device width decide the final frame.

## Node → SwiftUI

| Figma node | Screen | SwiftUI owner | State |
| --- | --- | --- | --- |
| `57:1614` | Splash Light | `MemoraSplashView`, `MemoraSplashTimeline`, `MemoraLaunchView` | Implemented |
| `57:1642` | Splash Dark | same, color scheme drives ink/background | Implemented |
| `57:1589` | Login / Signup | `AuthView`, `AuthProviderButton` | Implemented, sign-in service not connected |
| `57:1682` | Sidebar | `FileSidebarView`, `SidebarHeaderView`, `SidebarAccountFooter` | Implemented |
| `57:1810` | Home, calendar disconnected | `HomeView`, `UpcomingEventsRow`, `CalendarConnectCard`, `CalendarConnectionSheet` | Implemented |
| `57:2025` | Calendar connection sheet | `CalendarConnectionSheet` | Implemented; Google Calendar service absent |
| `57:2131` | Home, calendar connected | `HomeView`, `UpcomingEventsRow`, `HomeCalendarEventCard` | Implemented |
| `61:2247` | Recording sheet | `CaptureSessionView`, `RecordingWaveform`, `RecordingTimerText` | Implemented as a native sheet |

## Static assets

| Figma asset | Local asset | Use |
| --- | --- | --- |
| Login background photo (`59a48cf4…png`) | `LoginBackground` | Full-screen login background |
| Calendar sheet photo (`781516…png`) | `CalendarConnectionPhoto` | Top 239 pt of the connection card |
| Google sign-in mark | `account.google` (existing) | Google sign-in button |
| Apple sign-in mark | SF Symbol `apple.logo` | Apple sign-in button |
| Google Calendar mark (`b5bc33…png`) | `CalendarGoogle` | Google Calendar button |
| iOS Calendar info mark | Lucide `infoCircleFill` | iOS Calendar button |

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
- **The calendar card is full width.** The frame is 371 pt with 11 pt side
  insets. A native sheet with an inset card produced a second visible surface
  and a separate card transition, so the card is the sheet surface. Native
  dim/drag/snap/dismissal take precedence; the 11 pt difference is recorded in
  `UI_PRESENTATION_AUDIT.md`.
- **Waveform is live.** The waveform is drawn from the real input level; the
  Figma bitmap is not shipped.

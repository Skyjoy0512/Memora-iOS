# Chart

Stack: SwiftUI, iOS 26 deployment target, built with the iOS 27 SDK
Platforms: iPhone (iOS 26+), iPad not a target for this round
Visits: on

## Top tasks
1. Capture or import a meeting, then read its summary and decisions (Home, record detail).
2. Find a past record or document in a folder (Library, folder workspace).
3. Ask across records and act on the answer (Ask AI).

## Users and context
People who record meetings and return to the decisions later, often one-handed
on a phone, in Japanese, between other work.

## Brand
- Color: monochrome, `MemoraPalette` (`#F8F8F8` / `#212121` canvas).
- Type: system SF Pro via `MemoraTypography`; serif only for editorial journal
  prose; the wordmark is artwork, never text.
- Keep: symbol, wordmark, app icon, three icon-only tabs, the Liquid Glass
  selection lens, the composer, and approved Figma frames.
- Style: ios-native, Memora monochrome, current since 2026-12-12.

## Accepted
- fixed-text-size in `MeetingInfographicCanvas`, `MeetingSummaryPosterCanvas`,
  `AIAnswerShareCard`, and other export/poster artwork: the canvas is a fixed
  design surface rendered to an image, not Dynamic Type UI. UI text still uses
  text styles.
- status-dot in recording, playback, and device-status indicators: the dot is a
  live state signal, not decoration.
- safe-area-off for camera previews, splash artwork, and system mail composer:
  the surface is full-bleed by design.
- glass-everywhere in `MemoraGlass`: the app's one shared glass primitive.
- unvirtualized-list in short, fixed forms and menu sections: the collection is
  bounded and not a scrolling record list.

## Off limits
- Home / Library / Ask AI tab order, icon-only tabs, and the Liquid Glass lens.
- Recording start/stop and the recording sheet.
- Ask AI composer and model/attachment sheets.
- Approved Figma frames and the native sheet geometry.
- `KnowledgeItem` / evidence model names; only presentation wording changes.

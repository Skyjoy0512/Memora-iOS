# Motion system — 2026-12-15

Scope: the restrained cross-screen motion added on top of the existing native
transitions. It does not replace the Liquid Glass tab lens, sheets, Hero
transitions, matched geometry, player, or composer keyboard handling.

## Tokens

`App/MemoraMotion.swift` is the single source. Old names remain for existing
call sites; new entrances use the shorter tokens.

| Token | Duration | Use |
|---|---:|---|
| `entrance` | 240 ms, ease-out | App root reveal after the splash, at most 4 pt lift |
| `tabFade` | 160 ms, ease-out | Selected tab body opacity, 0.55 → 1 |
| `reading` | 180 ms, ease-out | First appearance of a detail reading surface |
| `emptyState` | 200 ms, ease-out | First appearance of a top-level empty state |
| `completion` | 220 ms, ease-out | Newly completed summary, fade + 4 pt |
| `standard` | 220 ms, ease-in-out | Replacing the old per-row follow-up stagger |
| `interactive` | 250 ms spring | Existing gestures that follow the finger |

The tab bar, Liquid Glass lens, toolbar, composer and capture button stay
outside the tab fade. Tab changes animate opacity only; they do not move,
scale or blur the background or chrome. The screen is switched once, not
recreated per row.

## Apply points

- App entry: `ContentView` starts the root at opacity 0 and a 4 pt offset. The
  splash overlay calls `revealRootContent()` when its own 340 ms fade begins;
  the root and splash crossfade. Reduce Motion shows the root immediately.
- Tabs: `HomeView`, `LibraryView` and `SearchView` apply
  `memoraTabContent(isSelected:)`. Leaving a tab snaps its body to 0.55; entering
  fades to 1 over 160 ms. Rapid switching does not stack or replay a transition.
- Reading: `MeetingDetailView`, `DocumentDetailView` and
  `ProjectSourceDetailView` apply `memoraReadingAppear()` once to the scroll
  content. No per-row reveal, no layout offset.
- Empty state: Home, Library and the Ask AI empty state use
  `memoraEmptyStateAppear()` once.
- Summary completion: `MeetingDetailView` uses
  `memoraCompletionReveal(revision: meeting.activeSummaryVersionID)`. The
  revision changes only when the active summary is replaced; the task is
  cancelled on disappearance and Reduce Motion shows the finished state at once.
- Follow-ups: `AIFollowUpList` no longer staggers rows by index. The bounded
  list fades as one block.

## Simulator evidence

Captured on the iPhone 17 Pro simulator (393 pt class), 50 ms frames. The source
videos are simulator recordings, not device captures.

- `motion/launch-reveal.mp4` — warm launch from the installed Debug build.
- `motion/launch-reveal-frames.png` — selected frames: OS open animation,
  splash hold, crossfade, settled Home.
- `motion/tab-switch-fade.mp4` — debug-only `motion-cycle` sequence.
- `motion/tab-fade-frames.png` — selected frames for Home → Library → Ask AI →
  Home. The tab bar stays in place; the lens follows only its existing native
  selection motion.

Measured from the 50 ms frames (host `AVAssetImageGenerator`, no ffmpeg):

| Transition | First changed frame | Settled frame | Observed |
|---|---|---|---|
| Splash → root | 4.20 s (splash fade starts) | 5.50 s | Root becomes visible from 5.20 s while the splash clears; no flash or black frame |
| Ask AI → Home | 5.80 s | 5.95 s | Body fade over 3 frames (150 ms); chrome not offset/scaled/blurred |
| Home → Library | 6.50 s | 6.70 s | Body fade over 4 frames (200 ms); chrome not offset/scaled/blurred |
| Library → Ask AI | 7.20 s | 7.35 s | Body fade over 3 frames (150 ms); chrome not offset/scaled/blurred |
| Ask AI → Home | 7.95 s | 8.10 s | Body fade over 3 frames (150 ms); chrome not offset/scaled/blurred |

The observed durations include capture alignment at 50 ms; they are consistent
with the 160 ms tab token, not a frame-by-frame animation contract. The launch
recording includes the OS app-open animation and a variable simulator launch
time; the app-owned sequence starts when the splash view appears.

## Checks

```sh
python3 tools/checks/check-motion-policy.py
bash tools/checks/run-motion-loading-checks.sh
```

The policy check asserts the shared tokens, one-shot entrance, opacity-only tab
and reading blocks, the root offset and Reduce Motion gates, the completion
reveal, and the absence of per-row index staggering. The loading/scroll/
incremental-Markdown fixtures remain unchanged.

## Limits

- Simulator recording, not a physical iPhone. Frame pacing, thermal behaviour
  and haptics are not measured.
- A Reduce Motion recording is **Not Run**. The code path is statically checked
  and the modifier reads `accessibilityReduceMotion`; this is not a substitute
  for an OS-level Reduce Motion pass.
- The motion does not add a video, Lottie, particle or blur effect, and it does
  not animate list rows, file counts or the Liquid Glass lens.

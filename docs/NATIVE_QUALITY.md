# Memora Native Quality Standard

This is the single canonical quality standard for Memora's interface,
interaction, motion, haptics, reading, accessibility, performance and
verification. `DESIGN.md` owns the approved visual system and information
architecture; `AGENTS.md` owns repository workflow. When a change touches a
screen, shared component, token, copy, navigation or motion, apply this standard
and the `memora-design-review` skill. Do not copy these rules into another
instruction file.

## Native UI principles

1. **Content first, system chrome second.** Prefer a system control, then a
   native presentation, then a small custom surface. Keep the content layer flat
   and readable; put brand and personality in the content, not in a rebuilt
   control.
2. **Every element has a task.** Show the content and the next useful action.
   Remove cards, badges, pills, headings, explanations, glows, gradients, shadows
   and repeated status labels that do not help the task. Keep the monochrome
   palette, symbol/wordmark/app icon, approved Figma layouts, the Liquid Glass
   tab lens, recording sheet, composer and B — Flow. Exceptions belong in
   `docs/native-polish/design-review.md`.
3. **Honest states.** Empty, loading, error, offline, permission, partial
   failure, cancel, background, long-running, Dark and accessibility states are
   designed states. Never invent data, popularity, counts, success, connected
   accounts or progress stages. Controls disabled by state explain why nearby.
4. **One hierarchy per screen.** Inline navigation title at the top; no duplicate
   body title or marketing hero. Lists use `List` or `ScrollView` + lazy stack;
   forms use `Form` or `MemoraForm`; sheets are native `.sheet` with system dim,
   drag, detent, keyboard and dismissal. Full-screen cover is only for a true
   full-screen surface (auth, camera, call, photo viewer, marketplace detail).
5. **Adaptive layout.** Cards, rows, forms, sheets and primary CTAs fill available
   width using parent margins; hug labels, small controls and pills. Fixed sizes
   are reserved for icons, logos, avatars, date tiles and media. Never ship an
   unconditional Figma width, screen-ratio scale, width-based font scale,
   `UIScreen.main.bounds`, whole-screen scale effect or device-model check. Long
   titles wrap with `lineLimit` + `fixedSize(horizontal: false, vertical: true)`;
   buttons keep a minimum 44 pt target. Verify 375, 393 and 440 pt, Light/Dark,
   and Large/AX XXXL at minimum.

## Liquid Glass policy

- Use system-owned glass (navigation bars, toolbars, tab bars, system buttons and
  sheets) whenever it is available. Standard toolbar buttons already provide a
  platter; do not stack a second `glassEffect` on them.
- Liquid Glass belongs on the floating control/navigation layer over scrolling
  content. Do not put glass on non-interactive content, cards, lists, reading
  surfaces, settings rows or static branding. If there is nothing behind a
  control to refract, simpler is better.
- Keep every toolbar button and menu in its own 44 pt circle with stable
  identifiers: buttons use `ToolbarActionItem(usesSystemBackground: false)` and
  menus use `ToolbarMenuActionItem`, never a joined system capsule or
  `ToolbarActionGap()`. Use the shared `ToolbarIconButton`, `ToolbarActionLabel`,
  `ToolbarIconGlyph` and `ToolbarMenuGlyph` components. Custom top bars use the
  same 16 pt horizontal inset and 44 pt circles as Home, and form rows keep
  one-line rows at 52 pt, detail rows near 68 pt, and section headings at 20 pt.
  Card dividers end 16 pt before the trailing card edge and use the same
  `MemoraPalette.border` hairline as `MemoraForm`.
  Do not wrap a bottom sheet in a full-screen cover, add a custom dim/grabber
  layer or a `move(edge: .bottom)` transition for the sheet surface.
- A control's background belongs inside its button label so the whole target is
  tappable. Icon-only controls have a spoken label, at least a 44 pt hit area and
  a visible pressed/disabled state.
- Respect `accessibilityReduceTransparency` and increased contrast: switch glass
  surfaces to an opaque/canvas treatment and stop decorative GPU effects. The
  approved tab lens and menu may remain as opaque shapes with the same
  geometry/identity.

## Interaction and gestures

- Follow direct-manipulation principles from Apple's WWDC18 "Designing Fluid
  Interfaces" and WWDC26 lab guidance:
  - respond immediately and track the finger/cursor 1:1;
  - keep position **and velocity** continuous at release (spring
    `initialVelocity`, predicted endpoints), not just a fixed threshold;
  - support interruption, reversal and retargeting while a gesture or animation
    is in flight; never leave an invisible, uninteractive or stuck state;
  - project velocity for settle decisions, use rubber-band/resistance at limits,
    and avoid overshoot/bounce for non-momentum taps;
  - lock axis early (horizontal drawer vs vertical scroll), avoid premature
    gesture claims and preserve system edge-swipe-back.
- `MemoraBackToolbarButton`'s `MemoraInteractivePopEnabler` saves the original
  `interactivePopGestureRecognizer.delegate`, re-enables the system edge
  gesture, and allows it only for the settled top screen; it restores the saved
  delegate on disappear only while it still owns the gesture. Where the native
  recognizer stays inert on a plain push with the back button hidden,
  `MemoraEdgeSwipeGesture` yields to scroll views and forwards only a leading-
  edge swipe on the settled top screen to SwiftUI's dismiss action. On iOS 26
  the native mid-screen content pop gesture also pops pushed screens in the
  simulator.
- The edge drawer uses `SidebarDrawerMotion`: axis lock, clamping, distance +
  projected endpoint settle, reversal, normalized spring velocity and a semantic
  `.selection` haptic only when state changes. It keeps the sidebar mounted but
  out of the viewport/accessibility tree when closed.
- The three-tab lens is one source of truth (`RootTabInteraction`): tap and
  drag share it; button names, identifiers, selected traits and independent
  `TabView` stacks remain stable. Do not add a long-press meaning or replace the
  custom touch surface with a gesture that fights the system.
- Root scroll collapse (案A) is continuous: `RootTabScrollCollapse` maps roughly
  90pt of travel to progress 0–1, settles to the nearer side, restores at the
  top 8pt, leaves short lists expanded and ignores bottom bounce. Only the small
  bottom chrome views read `collapseProgress`; tabs and capture plus use
  offset/opacity/scale and never swap to a placeholder or use materialize/glass
  merging. The composer keeps one identity and its background shape expands;
  `bottomControlsHeight` and `bottomContentClearance` stay fixed. Hit testing
  and VoiceOver follow the settled state; VoiceOver and Reduce Motion do not
  track scroll (Reduce Motion uses a short opacity change) and Reduce
  Transparency uses an opaque background at the same height. Tab switch, route
  push, search start and keyboard presentation reset to progress 0.
- Preserve scroll position when switching tabs or returning from detail; keep
  user scroll-up authoritative over auto-follow, offer return-to-latest, and
  never fight the keyboard/IME, selection, undo or draft state. Compute layout
  before lazy rows appear where possible; avoid post-appearance
  `onGeometryChange` → state → frame loops in lazy stacks (WWDC26 session 321).
- Sheets expose `presentationDetents`, drag indicator, corner radius and
  background interaction rather than hand-built presentation. Destructive
  actions use the destructive role and confirm only real loss.

## Motion

- Motion tokens live in `MemoraMotion`; use the shared tokens instead of
  one-off durations/easings. Movement must have a causal job (state change,
  spatial continuity, focus) and stay short. Reduce Motion shows the completed
  content immediately or uses an opacity-only crossfade; no invisible resting
  state, layout jump or interruptible animation that strands content.
- Reading text uses a brief initial opacity reveal without moving layout;
  streaming animates only its bounded arriving tail; settled history is never
  re-animated. Tab content fades opacity only; glass, lens, toolbar, composer
  and fade stay outside the fading content.
- **B — Flow** (`IntelligenceMotion*`): production-enabled only on Ask AI while
  processing (thinking/tool/streaming/waiting states). It is a single bounded
  GPU leaf over the upper background, never an idle loop. It stops creating a
  `TimelineView`/shader when idle, hidden, backgrounded, under Reduce Motion or
  Reduce Transparency, and at critical thermal state; low-power and serious
  thermal states cap to 30 fps. It preserves approved palette, OKLab shader,
  attenuation and continuity. Visibility is centralized in
  `MemoraModel.hasBlockingRootPresentation` + SearchView's local
  search/history sheets. Do not grow another stack of one-off visibility Bools.
  There is no root status-bar cover: the B — Flow canvas and every navigation
  bar own the top edge through the status bar.
  DEBUG Motion Lab stays `#if DEBUG` and never ships in Release.

## Haptics policy

- Haptics are semantic and optional. Use `InteractionFeedback.shared.send(...)`
  through `InteractionFeedbackView` (`.sensoryFeedback`) for meaningful events:
  selection changes, successful completion, error, tab/drawer selection. Do not
  add a global window tap/swipe recognizer or haptic every tap; system controls
  already provide their own feedback and duplicate feedback feels noisy.
- The service honors the user setting (`memora.haptics.enabled`), app-active
  state, microphone/recording ownership (`.recording`, `.speechInput`,
  `.voiceEnrollment`) and a 90 ms debounce. Recording/microphone safety wins over
  feedback. Device differences are expected; never rely on haptics as the only
  signal. `GestureHapticsInstaller` and `GlobalGestureFeedbackPolicy` are retired
  and must not return.

## Reading and Japanese typography

- Reading surfaces (summaries, transcripts, citations, audio links) favor
  neutral, high-contrast type, comfortable line length, system Dynamic Type and
  selectable/editable text where appropriate. Use one shared Markdown renderer
  (`MarkdownBlockView`) for generated summaries, answers and documents; edit
  block-by-block (`EditableMarkdownDocument`) rather than switching the whole
  document to raw Markdown. Never fill absent generated sections with
  placeholders.
- Japanese copy is concise, concrete and native to the screen. Avoid translated
  English structure, repeated heading explanations, gesture tutorials and
  generic AI/marketing language. Keep safety, privacy, billing, reversibility and
  unavailable-service facts intact. Use `…` (one ellipsis), Japanese quotation
  marks and `Button("録音する")`-style action labels.
- Markdown tables scroll horizontally and align numbers; code blocks use a
  monospaced font and preserve indentation; links and citations keep their role
  and tappable targets. Speaker labels wrap with
  `fixedSize(horizontal: false, vertical: true)`; timestamp column width is
  44 pt compact / 60 pt extended through `TranscriptTimeMetrics`.
- **Transcript alignment contract:** time and speaker/body share one
  remaining-width column. The time slot and speaker slot reserve the same 44 pt
  target. At regular sizes the outer row uses `.firstTextBaseline` so the time
  aligns with the first speaker line even when a long speaker name wraps; at
  accessibility sizes the layout stacks vertically and the time column stops
  reserving a horizontal width. Time text is monospaced-digit, single-line and
  never clips; speaker labels use the larger semibold subheadline role. Record
  detail's section tabs (要約 / 文字起こし / ノート) scroll with the record
  content instead of pinning. The root does not paint an opaque status-bar
  strip: every navigation bar's system material continues through the status
  bar, matching its toolbar surface. Scrolling content may pass under that
  material but must never overlap status-bar text or lose legibility/contrast
  on any main screen (Home, Library, Ask AI, record detail, Settings,
  Marketplace, Tasks, Documents, People); verify top regions while scrolled. Transcript readability/search controls are
  retired (rows show the readable projection by default and editing still uses
  the original text); the transcript waiting state shows only its action, not a
  redundant 文字起こし前 label. Record detail's participants and folder rows
  have no trailing chevrons, and each toolbar action uses its own circular glass
  shape (play/share/edit through `ToolbarActionItem` custom glass, the native
  menu through its system platter). Ask AI suggestion questions appear only for
  a ready record with a real summary, never for processing/failed notices; new
  chat suggestions reveal one by one from the bottom row upward with a short
  fade/lift and reduce immediately under Reduce Motion.

## Accessibility

- Dynamic Type: all text uses semantic fonts or `@ScaledMetric`; avoid fixed
  frames that clip at AX sizes. Controls/rows/sheets scroll when measured
  content exceeds the viewport; primary actions remain reachable and the
  composer/FAB never overlap. Check 375/393/440 pt and Large/AX XXXL, Light/Dark.
- VoiceOver: icon-only controls have labels, values where applicable, hints for
  non-obvious results and correct traits (selected, button, header, modal).
  Reading order follows visual order; closed sidebar/dimmed content is hidden;
  sheets are modal and escapable; focus moves to the meaningful new content, not
  a hidden/decorative layer. Deleting/selection results are announced through
  semantic state, not color alone.
- Non-color cues: errors, active transcript line, selection, recording state and
  connectivity use text/weight/shape in addition to color. Contrast tokens are
  checked by `test_design_tokens.py`.
- Folder symbols are the 18 monochrome template images tinted with
  `textPrimary` on `MemoraPalette.selection`; never assign per-folder colors or
  restore cover artwork. Unknown/legacy stored symbols display `folder.folder`
  without rewriting stored values. Picker symbols have Japanese VoiceOver names;
  folder list rows hide the symbol and read the same name, counts, latest
  update and pin as grid cards. Source logos are reserved for certain YouTube
  kind or exact/subdomain Web hosts of YouTube/GitHub/Notion/
  Figma, keep original colors/aspect ratios, defer to saved thumbnails, and
  never guess from titles; recordings use the waveform glyph and unknown
  sources keep Lucide.
- Respect Reduce Motion, Reduce Transparency, Increase Contrast, Bold Text,
  keyboard/IME composition, Switch Control sizes and 44 pt hit targets.
- Automated host checks are not a VoiceOver/real-device audit. Claim only the
  exact surface verified.

## Performance budget and evidence

- UI work runs on the main actor; never re-sort/scan the full archive per render.
  `HomeMinutes.groups` uses the cached `meetingsNewestFirst` and stops once its
  page is full; tests verify 0/10/100/1,000/5,000/10,000/50,000 fixtures and
  exact paged-prefix parity, including recent records. Search/full paths scan
  every record. No early break may silently drop records.
- Transcript playback lookup uses `TranscriptActiveSegmentIndex` through
  `TranscriptActiveSegmentIndexCache`: the min-tree is rebuilt only when segment
  identities or timestamps change (never on unrelated body updates or playback
  ticks), queried in O(log n) per tick, and preserves `last { timestamp <= time }`
  semantics for sorted, duplicate, missing, unsorted, NaN, negative and
  infinite timestamps. Synthetic 1 h, 3 h, 8 h and 24 h transcripts are checked
  on the host; that is a correctness/host timing log, not a device frame-rate
  claim.
- Keep `@Observable` access narrow: fast-ticking playback/meter/streaming values
  are read only in small leaf views; fast-ticking values do not sit in a parent
  body that re-renders large lists. Avoid `AnyView` erasure, unstable `ForEach`
  IDs, unnecessary `GeometryReader` wrappers, per-frame state writes from
  `onGeometryChange`, and `Task`/timer leaks. Use `onChange` for external effects
  or broadcasts, not to plumb derived view state.
- Lazy stacks: each `ForEach` row resolves to one stable view where practical;
  filter data before the view (not conditional subview counts in leaf rows);
  avoid layout changes after a lazy row appears; keep state needed after
  scrolling in the model/outer view. Programmatic scrolling uses
  `ScrollPosition`/IDs and preserves user scroll ownership.
- Budgets are regression signals, not unmeasured promises: no blocker accepted
  for a demonstrated main-thread full-scan/sort regression, retain or improve
  existing fixture timings, and report host fixture numbers separately from
  simulator/device/gpu/battery/thermal measurements. B — Flow must stay one
  bounded GPU leaf and stop when hidden/inactive/constrained.

## Testing requirements and evidence levels

- Before committing a UI/design-sensitive change run:
  `bash tools/checks/run-native-polish-checks.sh`,
  `bash tools/checks/run-anti-slop-checks.sh`,
  `bash tools/checks/run-ui-copy-checks.sh`,
  `bash tools/checks/run-responsive-layout-checks.sh`, and the relevant host
  suites (`run-design-refresh-checks.sh`, `run-next-generation-checks.sh`,
  optimization/performance checks). Full runner:
  `bash tools/checks/run-quality-checks.sh --output-dir <external-new-dir>`.
- Build after every change with `bitrig build` (Debug/Release as appropriate)
  and show app changes with `bitrig preview -platform iOS` from Bitrig. Do not
  use xcodebuild or `swift test` to bypass Bitrig.
- Tests must assert state/behavior/layout/accessibility/performance where
  possible, not only source-string presence. When adding a guard for a real
  regression, keep it behavior-focused and update structural checks with the
  implementation rather than weakening them. Preserve valid regressions; fix
  the implementation.
- Evidence vocabulary: `Verified` (specific check ran and passed on named
  surface), `Implemented` (code exists), `Blocked` (environment prevents),
  `Device Pending` (real-device check not connected or permission not granted;
  never wait/poll for it), `Not Run`, `Failed`. Compilation is not visual
  validation; simulator is not device; host fixture is not real API; static
  text check is not model quality; mocked service is not authenticated E2E.
  Never make paid calls without permission. Record exact simulator/Xcode/
  CoreSimulator blockers and what could not be validated.
- Prefer small, independent host suites and Swift state tests for algorithms;
  use simulator screenshots/video at 375/393/440 Light/Dark/AX/Reduce
  Motion/Reduce Transparency/Increase Contrast/keyboard as selected by scope.
  The simulator can run deterministic touch journeys but cannot validate
  VoiceOver speech, real IME, GPU/thermal/battery/FPS, microphone/audio session
  or physical-device haptics. DEBUG hooks and programmatic scroll are not touch
  E2E.

## Visual QA and exploratory testing

Use this section as the evaluation standard for screenshots, recordings and
agent-driven UI review. Commands, modes and artifact retention live in
`docs/QUALITY_TESTING.md`.

- **Visual regression**: deterministic captures use real app navigation and
  fixture/sample data, never synthetic in-app overlays. Compare selected
  surfaces with `tools/checks/visual_regression.py` against the minimal
  reviewed baselines in `tools/checks/fixtures/visual-baselines/`. Never
  auto-update a baseline; a reviewer visually inspects the new capture, then
  copies it and records the reason in the change. Exclude only explicit dynamic
  chrome (clock/battery/cursor) via manifest masks; a masking change cannot be
  used to hide a layout/text regression.
- **Matrix selection**: widths 375/393/440 pt, Light/Dark, standard and
  near-maximum accessibility text, Reduce Motion, Reduce Transparency, Increase
  Contrast and keyboard-visible states. Pick the affected combinations for
  each change; run the full matrix for shared chrome, tab/composer/detail
  layout, accessibility or motion changes. Capture 50 ms frames or simulator
  video for motion, sheet, keyboard or transition changes where a still is not
  enough.
- **Inspect for**: clipped content, button overflow, awkward text wrapping,
  unintended whitespace, icon/baseline drift, safe-area violations, FAB or
  composer overlap, double Liquid Glass, clipped glass rims, status-bar/
  navigation-bar transparency mismatch, scroll-time layout breakage, keyboard
  hiding inputs, unnatural sheet motion, unnecessary decoration/cards/badges,
  AI slop and cross-screen design-system drift.
- **Exploratory journeys**: evaluate first-run comprehension, clear next
  action, natural feedback, navigation continuity, unnecessary taps,
  discoverability, Apple-native feel, easy error recovery, data-loss risk and
  long-session comfort. Stress high-rate taps, tab switching, modal churn,
  navigation during processing, repeated back, long titles/speaker names,
  emoji/special characters, empty and large collections, invalid input,
  unavailable network/engine states and background resume.
- **Recording findings**: every defect records reproduction steps, expected
  result, actual result, severity and related source; separate clear defects
  from design/product proposals. Never change approved UI or copy on a
  subjective exploratory preference alone.

## Anti-slop checklist

Remove or redesign when the answer to "what task does this help?" is none and it
is not protected brand/approved design/system UI:

- decorative gradients, glows, shadows, sparkles/brain/robot icons, tinted icon
  tiles on every row, fake dashboard metrics or uncomputed counts;
- cards inside cards, a card per label, repeated card templates, pill/badge/status
  dots repeating text, dashboard grids, centered marketing headings;
- explanatory copy repeating headings, gesture tutorials, "この画面では…できます",
  "Oops", placeholder success/empty fake data, spinners with no real status;
- web-page patterns in a phone: hamburger as main navigation, hover-only
  affordances, hand-built back buttons that kill edge swipe, fixed 390 pt
  columns, double glass/material layers, second background/dim layer;
- unnecessary rounding/nesting/spacing/duplicate buttons, gradients/shadows on
  controls, meaningless motion, infinite decorative loops, haptic on every tap.

Protect: monochrome palette/symbol/wordmark/app icon, Home /
Library / Ask AI three icon-only tabs in order, moving Liquid Glass lens and
filled-glyph clip, continuous scroll-collapse footer, folder 概要 and monochrome
folder symbols, recording start/stop and live meter, composer, approved Figma
screens (only when `node.devStatus.type == READY_FOR_DEV` has been read),
reading surfaces, real service logos, functional color, and approved B — Flow.

## UI definition of done

- [ ] The screen's purpose, primary content and single next action are clear;
      no decoration lacks a job and no approved design changed without approval.
- [ ] Normal/empty/loading/error/offline/permission/cancel/background/editing/
      long-running states are covered; no invented data or false success.
- [ ] Layout verified at 375/393/440 pt, Light/Dark, Large/AX XXXL; text wraps,
      no clipping/overlap, primary actions reachable, 44 pt targets.
- [ ] Liquid Glass only on control/navigation layers; native sheets/controls
      used; toolbar grouping/IDs/accessibility labels/hints/traits correct.
- [ ] Gestures respond immediately, keep velocity/continuity, can be interrupted
      or reversed and never fight scroll/keyboard/edge-back; scroll position and
      drafts survive transitions; Return-to-latest exists where auto-follow
      applies.
- [ ] Motion has a cause, uses shared tokens, respects Reduce Motion; B — Flow
      stops in idle/hidden/background/Reduce Motion/Reduce Transparency/critical
      thermal, caps constrained modes, and is absent from Release debug UI.
- [ ] Reading/Japanese typography, Markdown/tables/code/links/quotes, speaker/
      timestamp alignment (including wrapped speaker names) and selection work.
- [ ] Accessibility settings (Reduce Motion/Transparency, Increase Contrast,
      Bold Text, Dynamic Type), VoiceOver labels/order/focus/values/traits and
      non-color state cues are handled (or explicitly listed as not verified).
- [ ] Haptics are semantic via `InteractionFeedback` only, honor setting and
      microphone/recording safety, never global tap/swipe recognizers.
- [ ] Performance: cached sorts/lists, no per-tick linear transcript lookup, no
      per-row list recomputation, bounded GPU work, tests for large fixtures
      100/1,000/10,000/50,000 and transcript 1/3/8/24 h pass where applicable.
- [ ] Checks/builds ran; Debug/Release built after changes; preview updated;
      affected UI was operated in a simulator and visually inspected; status is
      honestly recorded as Verified/Implemented/Blocked/Device Pending/Not Run/
      Failed with environment (host/simulator/device/static) and model ID where
      the project requires it. Release verification confirms no DEBUG/test UI
      or fixtures ship.
- [ ] Docs/evidence updated without duplicating the canonical standard; no
      stale links, unreferenced historical plans or dead debug assets added.

## References used for this revision

Retrieved and read during the 2026-12-16 revision (ephemeral copies under
`/tmp/native-refresh-research/`, not committed):

- Speakerdeck まつじ, 「アプリをもっと"iOSアプリっぽくする小さな工夫」 (iOSDC Japan
  2026, 66 slides, PDF/OCR) — UI/content layers, toolbar grouping/identifiers,
  physical interaction, taste as differentiator.
- Apple WWDC18 session 803 "Designing Fluid Interfaces" transcript and WWDC23
  "Animate with springs" transcript.
- Apple WWDC26 sessions 251 "Communicate your brand identity on iOS", 269
  "What's new in SwiftUI", 321 "Dive into lazy stacks and scrolling with
  SwiftUI", 8120 "SwiftUI Group Lab" (full video-page transcripts fetched
  2026-12-16).
- Apple HIG pages fetched as markdown/summaries: Playing haptics, Liquid Glass,
  iOS HIG foundation; HIG toolbars URL was JS-rendered and not fully retrieved
  (toolbar rules also come from the Speakerdeck OCR and WWDC26 269/8120).
- `erkamyaman/unslop-anything` README (MIT, commit
  `7187fca7e685ff74ec77895a3c621ce8d6296986`) and
  `OffloopHQ/ui-journey-review` README (MIT, commit
  `01d01cabfd5836c739bca4ed6c2c40e85b5257c1`); both research-only and not
  installed as runtime dependencies.
- Apple "Understanding and improving SwiftUI performance" documentation search
  excerpt (WWDC26 sessions 269/321 and Group Lab provide the main read).

Not fully retrieved: complete Apple HIG site pages (toolbars/buttons/materials
other than markdown endpoints), full WWDC video audio, and any paywalled or
private author materials. No claim relies on unretrieved content.

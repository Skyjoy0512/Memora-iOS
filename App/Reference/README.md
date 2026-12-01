# Memora Reference Mode

This directory is compiled only in Debug. Every file is wrapped in `#if DEBUG`,
and `Project.json` still lists only `App/` and `Shared/` for the app. Release
contains no Reference symbols.

## Upstream

- Repository: <https://github.com/sunniekapar/tabs>
- Commit: `51fb1913338cd4fd8e7e07e6d2906826b47aa71d`
- Pristine files: `tools/reference/liquid-glass-tabs/Upstream/`
- License: MIT, copied unchanged in `tools/reference/liquid-glass-tabs/Upstream/LICENSE`

SHA-256 of the pristine files:

| File | Upstream SHA-256 | Working-copy SHA-256 |
| --- | --- | --- |
| `Tabs.swift` | `86a11fc4a6622ca9f9a96ad49377805ca05aad3a56ef5610738352b22a1d58a6` | `6be94443dc58c1df75fee94a539d0d3fab524ae75a240971ee1fd4fa5b1766d5` |
| `TabsBar.swift` | `cbb1811dc6e4c419ed9c27d48b31c6de735fb9cdbe3f62972bc7f84e3bcc9211` | `8738b259fc1d2e71293564ea3ca59c7a9315a349f35fc442297399d63835cad7` |

The working copies in this directory differ only in the following places.

### `Tabs.swift`

- Wrapped in `#if DEBUG`.
- `TabsMenuPanel` is `internal` instead of `private` so the Memora adapter can
  render it without duplicating the panel.
- `TabsMenuPanel` accepts `bottomInset` so the panel sits above Memora's bar,
  which is above the home indicator rather than at the window bottom.
- A direct tap on a menu row is accepted after the finger has lifted. The
  continuous drag still belongs to `TabsControl` because it owns the original
  touch.
- The closed rows are not mounted into the accessibility tree (the adapter
  wraps them in a view that reads `menu.shown`).

### `TabsBar.swift`

- Wrapped in `#if DEBUG`.
- `TabsBar.Item` carries an optional accessibility identifier, and
  `TabsControl` applies it to each segment. Memora uses `root.tab.<rawValue>`
  so the existing E2E suite can address both engines.
- Segments report the committed `bar.selection` in their accessibility traits,
  not the segment that the system highlights while a finger is down.
- The `.valueChanged` action does not commit while `isTouched` or `isSelecting`.
  A normal tap commits on release; a menu that was only opened leaves the tab
  unchanged, matching Memora's cancel rule. VoiceOver activation still commits.

- `TabsControl` records whether the native lens was found, whether the update
  link is running, and how often `show()`/`updateUIView` ran. These counters
  exist only in Debug.

No lens drawing formula, spring, hit-test geometry below the menu, or
continuous-touch path was replaced.

## Files

- `Tabs.swift`, `TabsBar.swift`: development copies of the upstream files.
- `ReferenceTabBar.swift`: Method A adapter that keeps Memora's `TabView`,
  NavigationStacks and footer and replaces only the bar.
- `ReferenceTabsMenu.swift`: upstream panel host and quick-action rows.
- `ReferenceTabsStyle.swift`: upstream defaults with Memora's monochrome colors.
- `ReferenceTabsIcon.swift`: Lucide template images for the segmented control.
- `NavigationEngine.swift`: Debug-only engine choice, its defaults key, and the
  one-time migration from older Debug builds that stored production.
- `NavigationDiagnostics.swift`: Debug-only Native Lens/fallback, UIUpdateLink,
  show/update and icon-render counters. It is intentionally not Observable: the
  counters are written inside `UIViewRepresentable.updateUIView`, and making it
  Observable caused a re-entrant SwiftUI update loop at launch. Settings samples
  a snapshot on a timer instead.

The production bar remains in `RootTabGlassOverlay.swift` and is not used while
the Reference engine is selected.

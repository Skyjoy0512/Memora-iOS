# Brand design lab — decisions

## BD-01: Review-only means comparison, not migration

The supplied pack says design-review only and holds production migration and
publication (`G01`). The lab therefore never writes a preference, swaps an
asset, or offers an "apply" control. Every candidate carries `未承認` or
`比較候補`. The approved v1 identity remains the production design of record.

## BD-02: DEBUG-only surface

The lab follows the existing `MemoraThinkingMotionExampleView` precedent and
lives behind `#if DEBUG`. It is reachable from
Settings › 診断とプレビュー › 状態と復旧UIを確認, which is already DEBUG-only.
A release build has no entry point and no lab view code.

## BD-03: Bundle supplied artwork, adapt only the SVG envelope

The supplied `color.svg`, `ink.svg` and `ivory.svg` have a `viewBox` but no
root `width`/`height`. Each bundled copy adds those two attributes for Xcode's
asset pipeline. The viewBox and all path data are unchanged; the asset check
compares path data with the supplied files. No shape is redrawn, and the
monochrome variants are not used as a production status colour.

## BD-04: Current icon baseline is shown from the approved PNGs

The AppIcon set is compiled by Xcode and is not reliably addressable at runtime
by name. A separate `MemoraCurrentAppIcon` imageset carries the same approved
light/dark 1024 PNGs (hashes match the v1 pack) so the lab can place the real
baseline beside the 60/66/72 candidates. This does not change the AppIcon set.

## BD-05: 66% is a preferred comparison, never an adoption

`B04` and `v19-audit.md` say 66% is the preferred comparison point and that
iOS masking was not validated. The lab labels it `推奨比較` with a note that
the mask and home-screen result are unverified. All three candidates stay
available.

## BD-06: No bundled fonts

The pack ships no font files; Newsreader and native iOS serif behaviour are
unverified (`F03`, `GATE-03`). The typography comparison uses the system serif
as a clearly labelled stand-in and keeps the real-font decision open.

## BD-07: Palette is compared in isolation

The warm candidate must not auto-apply to the app (`F01`/`F02`). The lab draws
a self-contained sample card in the candidate colours on a forced light/dark
scheme. The production canvas stays `#F8F8F8` / `#212121`; `MemoraPalette` is
not modified.

## BD-08: Motion stays as it is in production

`M01`–`M04` are comparison candidates and Reduce Motion remains baseline. The
lab summarises the durations and links to the existing four-candidate screen;
it does not add a new animation to production. The existing screen's static
production choice is unchanged.

## BD-09: No live approval state

Tracking which gate the person has reviewed would be a new persisted setting
and could be mistaken for approval. The register and gates are read-only in
this phase. A future approval flow needs an explicit request and its own
decision record.

## BD-10: Source pack subset, not the archive

`manifest.json` identifies the files used. `archive/`, `reference/` HTML and
older studio prototypes are excluded from the repository import so the design
record stays reviewable without turning the app repo into an archive. Original
archives remain in the supplied zip outside the repo.

## BD-11: Monochrome variants stay comparison-only

`ink.svg` and `ivory.svg` are the supplied one-colour originals. They are shown
at 18pt and 26pt to inspect the yellow/red contact and path separation that the
v1.9 audit asks for. They do not become status colours and are not wired into
`MemoraBrandColor` or any production view.

## BD-12: Motion is described, not recreated

The v2.2 motion atlas defines timings, not a production animation. This phase
shows the four durations and links to the existing four-candidate thinking
screen instead of adding a second animation engine. That keeps the lab static,
avoids claiming a native implementation of the 96-point contour sequence, and
leaves M01/M02/M03/M04 open for review.

## BD-13: Captures are evidence, not approval

The screenshots under `docs/development/brand-lab/` record the rendered states
at one simulator configuration. They do not prove device masking, Liquid Glass
compositing, real fonts, motion cost or VoiceOver order. Each gate remains
未確認 until the person reviews it.

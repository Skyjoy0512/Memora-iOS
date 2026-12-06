# Brand design lab — decisions

> 2026-12-06 update: after reviewing the lab, the person explicitly asked to
> apply the brand. The adopted scope is Playful Assembly, the 26pt inline mark
> and the 66% app icon. The lab itself still never writes or applies anything;
> the production change was made as a separate, reviewed step.

## BD-01: The lab compares; it does not migrate

The lab never writes a preference, swaps an asset, or offers an "apply"
control. Every unadopted candidate still carries `未承認` or `比較候補`.
Production adoption happens only through an explicit instruction and a code
change with its own commit, checks and rollback record.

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

## BD-05: 66% was the preferred comparison, then adopted

`B04` and `v19-audit.md` named 66% the preferred comparison point. On
2026-12-06 the person asked to apply the reviewed brand, so the 66% light and
dark studies became the production AppIcon. 60% and 72% remain comparison
records in the lab. The simulator Spotlight mask was inspected; the real home
screen, tinted appearance and device mask are still unverified.

## BD-06: No bundled fonts

The pack ships no font files; Newsreader and native iOS serif behaviour are
unverified (`F03`, `GATE-03`). The typography comparison uses the system serif
as a clearly labelled stand-in and keeps the real-font decision open.

## BD-07: Paper palette was compared, then adopted

The warm candidate was compared in isolation first. On 2026-12-06 it was
adopted: `MemoraPalette` now carries the Paper surfaces and warm status
colours. The lab keeps the old `#F8F8F8` canvas as the v1 comparison baseline.
Secondary ink moved from `#716E65` to `#6B685F` so it keeps 4.5:1 on the warm
selection; this is the only value changed from the supplied table.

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

## BD-12: Assembly is production; the other scenes are gallery-only

The v2.2 motion atlas is recreated natively from the 96-point contours and
keyframes. Production adopts Assembly once at the Ask AI empty state (the orb joins the
three existing pieces over 780ms) and Retrieval as a 180ms highlight on the
first answer source row. Neither is an AI-progress metaphor; content arrival is
never delayed and no source is moved or removed. Synthesis and Recomposition
remain gallery-only. M02 keeps the thinking row static, and Reduce Motion skips
both highlights.

## BD-13: Captures are evidence, not approval

The screenshots under `docs/development/brand-lab/` record the rendered states
at one simulator configuration. They do not prove device masking, Liquid Glass
compositing, real fonts, motion cost or VoiceOver order. Each unadopted gate
remains 未確認 until the person reviews it.

## BD-14: Adopted scope

Applied on 2026-12-06: the four-colour Playful Assembly symbol, 26pt inline
mark, 72pt Ask AI empty state with one-time Assembly, 100pt launch mark, 66%
light/dark app icons, the Paper palette, the journal serif, the compact project
cover and the 180ms Retrieval source highlight. Not applied:
Synthesis/Recomposition, recording/Live Activity redesign and publication. Functional UI, Ask
AI and minutes stay on the system sans; the wordmark and tab-bar behavior are
unchanged.

## BD-15: The old mark is history, not a second production symbol

The v1 arc/circle is retained only as `MemoraLegacySymbol` and
`MemoraLegacyBrandTokens` for the DEBUG comparison. Production reads only the
adopted asset. The legacy A–C motion candidates are labelled as v1 history and
are not candidates for the new mark.


## BD-17: Journal serif, functional sans

Journal headings and prose use `MemoraTypography.editorialTitle` /
`editorialBody` with the system serif design. Ask AI, minutes, transcripts,
controls, metadata and generated documents stay on the system sans. The pack
ships no fonts, so Newsreader / Noto Serif JP remain a future licensing and
packaging decision; the current choice is the iOS system serif stand-in.

## BD-18: The lens keeps OS glass

The tab lens remains the OS glass surface; its tint is warmed with the Paper
selection at 0.70. It is not replaced with an opaque bar, and the frost is a
separate layer behind the footer.

## BD-21: Widget brand without changing widget data

Today, Ask AI and Project widgets use a widget-target copy of the adopted
four-colour mark and the Paper container background. The widget does not link
the app catalog, so the SVG is duplicated in `Widget Extension/Assets.xcassets`
and the check compares it with the app's production copy. Capture and the
recording Live Activity are unchanged; sharing/privacy behavior is untouched.

## BD-20: Compact cover, stable selection

The eight supplied A01 compositions now back a compact cover in project rows.
The composition is selected by FNV-1a over the project UUID, never by name or
content, so it is stable across launches and does not expose private text. The
list uses 44×25 and the larger project card 64×36. The full compositions stay
review art; the cover is decorative and does not replace the title.

## BD-19: Adoption is revertible as one unit

The adoption is a normal commit. `BRAND_ROLLBACK.md` gives both `git revert`
and the file-level restore from the v1 document set. No user data, store schema
or settings are involved.

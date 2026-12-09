# Memora — Design Quality Audit v1.9
Design review only. Supplements v1.8; does not replace original assets or authorize migration.

## Optical measurements
Original 100×96 viewBox rasterized at 1000×960 using CairoSVG. Alpha >127 bounds: (26,15)–(945,910), equivalent to 91.9×89.5 viewBox units. Margins L2.6 R5.5 T1.5 B5.0. Alpha-weighted centroid (47.742,53.735) in local viewBox coordinates; bounding-box center (48.55,46.25). Geometry is asymmetric by intent. Do not force its area centroid to the center without visual review. Candidate icon compositions center the silhouette bounds without changing paths.

16,20,24,28,32,48 nominal square sizes rendered at 1×/2×/3×. Every sample retained fully colored pixels in all four colors. Alpha >=128 yields three four-connected regions (the yellow/red touch); connectivity is not a human legibility test. Keep four colored paths; do not assume monochrome reproduces their separation. Recommend 24–28pt in chat as a candidate; 16–20pt compare on actual hardware; 32pt+ standalone. Browser CSS px are not iOS points.

## Icon
Existing four 1024px PNGs measured via pixel difference >20 from background: 654px (63.87%) actual silhouette width, not the earlier nominal 66% width. New 60/66/72% geometric occupancy studies (light/dark), unmasked opaque PNG and editable SVG. 66% is preferred comparison candidate, not approved. 22% CSS mask is illustrative, not Apple's actual mask. No original is overwritten.

## Contrast
WCAG relative luminance ratio, using original warm tokens. All 36 combinations of ink, secondary, success, warning, error, focus (6 × 3 surfaces × 2 themes) pass respective 4.5/3 thresholds. Decorative border ratios light 1.27–1.42, dark 1.43–1.82. Not a failure if merely decorative. For boundaries essential to identify an interactive control, propose separate controlBorder light #8A867D (3.25–3.63), dark #88857B (3.75–4.77), verified against three warm surfaces; never globally replace subtle rules. Yellow #D8AC45 on Paper 2.05:1; no yellow small text or sole status indicator. Brand logo not subject to ordinary text contrast thresholds. Not a full WCAG conformance audit. Translucent Liquid Glass requires composite-background testing.

## Type and continuity
Inter and Noto Sans/Serif CJK JP installed locally, Georgia fallback may differ. Newsreader and native iOS fonts not validated. Functional sans remains preferred for controls and AI, editorial serif for reading only. Actual fonts and licensing/packaging before release remain open. No recording redesign, migration or publication. No GitHub change. Uses v1.8 source baseline, not fresh repo audit.

## Decision delta
B03: compare 24–28pt, inspect touching paths in monochrome and at small sizes. B04: measure actual silhouette, compare 60/66/72. F05: distinguish decorative borders and essential control boundaries. F03: actual target-font review pending. M01/M02: repeated interaction and native timing pending. All changes candidates only. Retain all v1.8 holds. Next: typography and real interaction review, not a new migration plan.

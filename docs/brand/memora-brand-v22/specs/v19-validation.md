# Validation v1.9
- CairoSVG renders 18 nominal-size/density combinations; alpha and exact-color pixel counts in AUDIT_METRICS.json. Geometry bounds approximate from raster threshold.
- Four original icon PNGs measured, six new icon studies exported, all 1024×1024. New icon positions based on measured bounding box, no path edits.
- Chromium set_content: 4 widths (320/390/768/1200px) × 3 font scales (100/150/200%), no document horizontal overflow. Theme, filter, type and mono controls tested, no page JS errors. Internal table scrolling intentionally permitted. Icon comparison screenshot visually inspected.
- Not tested: native iOS, Safari, actual display density and mask, VoiceOver, actual target font rendering, composited glass, motion performance, repeated native interaction. No full accessibility certification.

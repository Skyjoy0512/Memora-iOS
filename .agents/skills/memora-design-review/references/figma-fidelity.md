# Figma fidelity

Read `docs/FIGMA_FIDELITY_WORKFLOW.md` for the full procedure. This is the
short checklist.

## Approval

A Figma node is a specification only when `node.devStatus.type` is
`READY_FOR_DEV`, read in a read-only `use_figma` call. A frame name, a position,
a past prompt, or `get_metadata` does not prove approval. If it is not ready,
record that and stop; do not build from the screenshot.

## Order

1. Figma MCP `create_session`.
2. Read-only `use_figma` for status, exact geometry, text, fonts, radii, fills,
   effects, descendant count. Switch to the node's page first.
3. `get_metadata` as an inventory hint only.
4. `get_design_context` with `swift` / `swiftui`. The React/Tailwind output is
   structural, not source.
5. `get_screenshot` as the visual target.
6. `get_variable_defs` to map semantic tokens; project tokens win where they
   already cover the slot.
7. Export assets to unique `Assets.xcassets` sets. Never ship a Figma URL, a
   full-frame screenshot as a background, or a GLASS export as an image.
8. `get_motion_context` / `get_interaction_context` when present.

## Mapping

- System chrome is omitted. A native sheet is `.sheet`, not a drawn card.
- Glass: a system control draws its own glass; a custom floating surface uses
  `glassEffect`; a passive translucent panel uses one Material. A GLASS node's
  export loses the effect.
- A flattened SF Symbol keeps its codepoint; resolve it with the
  `sf-symbols-catalog` skill. Do not trace a lookalike.
- A rounded rectangle keeps its radii; an ellipse is not assumed to be a
  circle.
- Do not persist prototype flow state or invent a missing destination.

## Verification

- Position target ±2 pt for elements not owned by font, photo, or the system.
- SSIM 0.98+ for a like-for-like static region; report whole-screen SSIM
  separately when the sample data or background differs.
- Motion: a video at 50 ms frames, not a still.
- Record native differences (377 vs 371 card width, 8 vs 11 pt inset, font
  substitution) instead of scaling them away.

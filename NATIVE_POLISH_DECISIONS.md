# Native polish decisions

Date: 2026-12-14

## D1. Keep the three-place navigation and the lens

The Home / Library / Ask AI order, icon-only tabs, and the moving Liquid Glass
lens are the current information architecture. No tab was added or renamed. The
sidebar's new-chat shortcut was removed because it duplicated the Ask AI header
and pushed the documented Settings entry out of the bottom-right position.

## D2. Knowledge is presented as decisions and open questions

The model and storage names (`KnowledgeItem`, `KnowledgeEvidence`) stay. The
person sees 「決定事項と未解決」 and concrete states. The brain glyph was replaced
with a checklist or a history glyph. This is a presentation change, not a data
model change.

## D3. The sidebar footer is a native account row

Avatar + name + 「設定」 + a 44 pt trailing gear. The gear is the single Settings
entry at the bottom right. The previous black 「新規チャット」 capsule was removed
from the sidebar; the Ask AI header keeps the same action. This is a Review
Required IA change and is recorded in the audit.

## D4. Bridge is QR-first, and offline is a real state

The QR action is the primary black capsule. Manual URL / code / fingerprint /
device name are behind 「手動で接続」. The connected screen leads with 接続先,
状態, 最終接続, 共有データ, 最終同期; URL and version are under 「接続情報」.
`capabilities == nil` is not shown as 「確認中…」 forever: it is `未確認` or
`応答なし` with a plain explanation and an assurance that local records remain.

TLS pinning, the one-time code, the Keychain token, the sharing allowlist, and
the read-only MCP boundary are unchanged.

## D5. Fixed design sizes scale; artwork does not

`View.memoraFont(_:relativeTo:weight:)` wraps `@ScaledMetric` and preserves the
default point size. UI text uses it or a text-style token. A fixed date tile,
poster, infographic, share card, slide/PDF render, avatar initial, or the debug
Brand Lab keeps its design size and is recorded as an exception. No screen-wide
scale factor was introduced.

## D6. Restore the native edge swipe where it was lost

A pushed screen must not hide the system back button without a reason. The two
Marketplace detail screens now hide it only when presented as a sheet. The call
verification screen uses the system back control. `LegalDocumentView` and
`OmiPairingView` remain modal with a custom close.

## D7. No extra LLM request for style

Anti-slop rules were added to the existing `ReadabilityGuide` injection points.
No second prompt pipeline, no post-processing call, no per-provider fork.

## D8. External skills are tools, not the design authority

Unslop and deslop-ja are vendored as development tools. Their output is triaged
against Memora's brand and approved screens. ios-interface-design,
SwiftUI-Agent-Skill, apple-hig-skill, impeccable, and textlint were evaluated but
not installed; the reasons and commits are in
`docs/native-polish/skill-inventory.md`.

## D9. The quality gate fails on blockers, warns on judgment

A fixed screen width, `UIScreen.main`, an SF Symbol outside the Lucide renderer,
a hidden back button on a pushed screen, glass outside `MemoraGlass`, a fixed UI
text size without a scaled source, a banned copy phrase, or a missing generation
policy is a blocker. Artwork, bounded lists, safe-area exceptions, and status
dots are warnings or named exceptions.

## D10. The truth about verification

Simulator screenshots are not device validation. A build is not a visual pass. A
static text check is not a model-quality result. The status table in
`NATIVE_POLISH_VALIDATION.md` is the record.

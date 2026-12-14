# Vendored agent skills

These skills are development-time dependencies. They are not part of the iOS
app bundle and add no runtime dependency.

| Skill | Source | Commit | License | Use |
|---|---|---|---|---|
| unslop-anything | github.com/erkamyaman/unslop-anything | `e56ffb178400cd433d7714aa53c956e6dcde0659` | MIT | Deterministic UI detector (`detect.js`), iOS tell list, report format |
| deslop-ja | github.com/nakashimatakaya/deslop-ja | `3fda6f7316b4d0d14e0660ec14bf21d2f8fc6978` | MIT | Japanese prose checker (`scripts/check.py`) and vocabulary/pattern references |

Both licenses are kept beside their skill. Their advice is subordinate to
Memora's approved design and brand (`memora-design-review` rule order). The
Memora skill does not concatenate their text; it references the specific tool
or idea it needs.

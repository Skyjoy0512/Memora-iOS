# Skill inventory

Date: 2026-12-14

## Adopted

| Skill | Commit | License | Role | Reasoning |
|---|---|---|---|---|
| unslop-anything | `e56ffb178400cd433d7714aa53c956e6dcde0659` | MIT | Detector and iOS tell list | It has a deterministic SwiftUI/mobile detector, reads code without network, and supports a project chart/ignore file. Vendored under `.agents/skills/unslop-anything`; its output is triaged, not applied blindly. |
| deslop-ja | `3fda6f7316b4d0d14e0660ec14bf21d2f8fc6978` | MIT | Japanese prose checker | Dependency-free Python checker and a vocabulary/pattern reference. Vendored under `.agents/skills/deslop-ja`; used as an advisory check on the extracted UI corpus. |

Both licenses are kept next to the skill. They are development dependencies;
neither ships in the iOS bundle.

## Maintenance snapshot

All seven repositories resolve over HTTPS and were checked on 2026-12-14. Latest
commit dates: unslop 2026-12-13, ios-interface-design 2026-10-14,
SwiftUI-Agent-Skill 2026-10-26, apple-hig-skill 2026-10-08, impeccable
2026-12-13, deslop-ja 2026-09-04, textlint preset 2026-11-23. The two adopted
skills are recent enough for the current SwiftUI/iOS 26–27 work; deslop-ja's
last release is vocabulary-focused and does not depend on the app SDK.

## Evaluated, not vendored

| Skill | Commit | License | Decision |
|---|---|---|---|
| tn/ios-interface-design | `ea3c342b8cb58abe3258e88b0321eed4674a6f5d` | MIT | Its visual-direction and screen-review guidance overlaps with `memora-design-review` and the project's approved design. Loading two aesthetic systems risks overriding the monochrome brand. Kept as a reference, not installed. |
| twostraws/SwiftUI-Agent-Skill (`swiftui-pro`) | `f2920b63995263f57b3e198674e89a602efba6d2` | MIT | Strong SwiftUI API/performance guidance, but the environment already provides `swiftui-specialist` and the project has its own SwiftUI conventions. Not duplicated in the repo. |
| davidcafor/apple-hig-skill | `d9b88ac72e244f40bb6784c2bc977e4a2c011774` | CC BY 4.0 | The environment already provides `bitrig-guidance-plugin:apple-hig`; the official HIG is the source of truth. No copy is bundled. |
| pbakaus/impeccable | `c2f092ce0c125744656555945f60ac7d4472e542` | Apache 2.0 | Its detector and command set are web-oriented. Unslop credits the same ideas and provides a mobile/SwiftUI path. Installing its hook would add web rules and a Node dependency with no iOS benefit. |
| textlint-ja/textlint-rule-preset-ai-writing | `ded0e23a581021e1c512db75264f74fab5ad5426` | MIT | Trialed at `textlint 15.8.0` against a marked-up AI sample (5 findings: list emphasis, em dash, emoji, colon continuation) and against the 13-case good-output corpus (0 findings). It checks Markdown structure, not vocabulary; deslop-ja covers the latter without a 179-package install. Not added as a dependency; the one-off result is recorded in `japanese-copy-review.md`. |

## Repo-local skill

`memora-design-review` (`.agents/skills/memora-design-review`) is the single
review entry point. It has a concise `SKILL.md`, ten focused references, and
three scripts that call the repository checks. It deliberately does not paste
the external skills' text.

## Sources checked

- Unslop README, `skills/unslop-anything/SKILL.md`,
  `reference/ios.md`, `reference/tells.md`, `scripts/detect.js`.
- deslop-ja README, `SKILL.md`, `scripts/check.py`.
- ios-interface-design README, `SKILL.md`.
- SwiftUI-Agent-Skill README, `swiftui-pro/SKILL.md`.
- apple-hig-skill README, license, validation record.
- Impeccable README, license, detector description.
- textlint preset README, rule list, `--print-config`, trial run.

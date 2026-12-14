# Native polish rollback

Date: 2026-12-14
Backup tag: `backup/pre-native-polish-2026-12-14`
Backup commit: `d56da3506f5701e10edf83026de0cef54f2e3a6f`
Working branch: `feat/native-polish-anti-slop`

## Full rollback

The branch is based on the backup commit. To return the working tree to the
pre-polish state:

```bash
git switch fix/native-sheet-fidelity
git reset --hard backup/pre-native-polish-2026-12-14
```

This discards the polish commits. Do not run it on a branch with unrelated work.

## Selective rollback

The work is grouped so one area can be reverted without touching the others:

| Area | Files |
|---|---|
| Design skill and gate | `.agents/skills/memora-design-review/`, `.agents/skills/unslop-anything/`, `.agents/skills/deslop-ja/`, `.agents/skills/VENDORED.md`, `.unslop-anything/`, `tools/checks/native_polish.py`, `tools/checks/run-*-checks.sh`, `tools/checks/fixtures/japanese-generation-evaluation.json`, `AGENTS.md` |
| Knowledge presentation | `App/Knowledge*.swift`, `App/MemoraModel+Knowledge.swift`, `App/MemoraModel+ScopedAgent.swift` |
| Sidebar and Settings | `App/SidebarAccountFooter.swift`, `App/FileSidebarView.swift`, `App/RootTabView.swift`, `App/SettingsCategory.swift`, `App/SettingsCategoryView.swift` |
| Bridge | `App/BridgeSettingsView.swift`, `App/BridgeSharingView.swift`, `App/BridgeStore.swift` |
| Dynamic Type | `App/MemoraTypography.swift`, `App/Home*.swift`, `App/Auth*.swift`, `App/Omi*.swift`, `App/DeviceTroubleshootingView.swift`, `App/Capture*.swift`, `App/UpcomingEventsRow.swift`, `App/FileSidebarView.swift` |
| Back gesture / lists | `App/SkillDetailView.swift`, `App/SummaryTemplateDetailView.swift`, `App/CallVerifiedView.swift`, `App/TeamTaskBoardView.swift`, `App/JournalReviewView.swift`, `App/SharedRecordView.swift` |
| Copy punctuation | the files listed in `NATIVE_POLISH_CHANGELOG.md` |
| Generation policy | `App/ReadabilityGuide.swift` |
| Documentation and screenshots | `NATIVE_POLISH_*.md`, `DESIGN.md`, `docs/native-polish/` |

Use `git revert <commit>` for a committed group. For a single file:
`git checkout backup/pre-native-polish-2026-12-14 -- <path>`.

## What not to do

- Do not delete the `backup/pre-native-polish-2026-12-14` tag until the branch
  is merged or abandoned.
- Do not force-push `main`.
- Do not reset a shared branch.
- Do not remove the security, sharing, or evidence checks to make a test pass.
- Do not drop the vendored licenses when removing a skill.

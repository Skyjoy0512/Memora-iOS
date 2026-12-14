# Native polish handoff

Date: 2026-12-14
Branch: `feat/native-polish-anti-slop`
Base: `d56da350`
Backup: `backup/pre-native-polish-2026-12-14`

## What is done

- The branch is preserved and the baseline is recorded.
- A project-local design review skill exists at
  `.agents/skills/memora-design-review/`.
- A deterministic gate exists:
  `bash tools/checks/run-native-polish-checks.sh` (also part of the full
  regression runner).
- Knowledge, the sidebar footer, Settings, Bridge pairing/connected/offline,
  Ask AI suggestion icons, and the priority Japanese copy are changed.
- UI text scales with Dynamic Type; the AX Home calendar and Ask AI empty state
  no longer clip.
- Pushed Marketplace detail screens and the call verification screen use the
  native back gesture.
- Long task, journal and shared-record lists use lazy stacks.
- The generation policy has three concise anti-slop rules and a 13-case static
  evaluation set.
- `DESIGN.md` now states the current Home / Library / Ask AI architecture and
  the journal archive / folder browser / Settings entry points.

## What to check next

1. Open `docs/native-polish/after/` and compare the changed screens with
   `before/`.
2. Run `bash tools/checks/run-native-polish-checks.sh` and read the warnings.
3. Run `bash tools/checks/run-next-generation-checks.sh`.
4. Build Debug and Release, then `bitrig preview -platform iOS`.
5. Record the remaining visual surfaces: record detail, note editor,
   Marketplace, Tasks, journal archive, Bridge sharing.
6. Check keyboard + composer at AX, VoiceOver on the main flow, and a motion
   recording at 50 ms frames.
7. Test Apple sign-in on a provisioned device, a real Bridge on a second Mac,
   and the QR camera.

## Blocked

- Apple sign-in on device: provisioning / Apple ID.
- Google / e-mail / cloud account sync: OAuth, Firebase, account backend.
- Claude Code: `ANTHROPIC_API_KEY`.
- Real Bridge: second Mac / network pairing.
- Model-quality comparison: no provider key for a controlled before/after run.

## Commits

`7cb6582e` design skill/gate, `6d2e4a72` Knowledge, `c19f5410` sidebar/Settings,
`7cf65c6e` Bridge, `b41c49ff` Dynamic Type/native navigation, `d432ca58`
Japanese copy, `3f906f09` writing policy. The documentation/screenshot commit is HEAD at handoff.

## Repository state

- App code: through `5e61c8dd`.
- Documentation: `7754e34a` plus this post-integration note (HEAD).
- `feat/native-polish-anti-slop` and `main`: same fast-forwarded tree; pushed to
  `origin` and `github`.
- Backup tag: `backup/pre-native-polish-2026-12-14` → `d56da350`.
- Bitrig preview: succeeded, log `2026-12-14T18-04-49-c2ba4b93`.

## Commands

```bash
# Design gate
bash tools/checks/run-native-polish-checks.sh

# Individual gates
bash tools/checks/run-anti-slop-checks.sh
bash tools/checks/run-ui-copy-checks.sh
bash tools/checks/run-responsive-layout-checks.sh
bash tools/checks/run-generation-quality-checks.sh

# Full regression (includes Bridge tests)
bash tools/checks/run-next-generation-checks.sh

# Builds / preview
bitrig build -destination 'generic/platform=iOS Simulator'
bitrig build -configuration Release -destination 'generic/platform=iOS Simulator'
bitrig preview -platform iOS
```

## Environment

- iPhone 18 Pro Max: `8EE0A72A-B0AE-4BA0-848B-721505701B4A`
- 393 pt simulator: `1C27307F-88B4-4CC5-AE6C-1EAE6A083881`
- 375 pt simulator: `136876EB-C57E-4F51-9A61-D51261F37792`
- Bundle: `app.bitrig.new.811eee03-bad9-4f5e-9d1d-d2820c1e93b4`

The 375 simulator has the sample records and the registered Bridge model. Do not
delete the samples when capturing comparison screenshots.

## Rules for the next agent

- Load `memora-design-review` before a UI, copy, navigation, motion, or prompt
  change.
- Do not remove the vendored licenses or the backup tag.
- Do not turn a warning into a pass without writing down why.
- Do not claim device, VoiceOver, or model-quality validation from a simulator
  build.

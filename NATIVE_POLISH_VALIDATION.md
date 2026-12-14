# Native polish validation

Date: 2026-12-14
Branch: `feat/native-polish-anti-slop`
Base: `d56da350`

## Commits

| Commit | Subject |
|---|---|
| `7cb6582e` | Add Memora design review skill and native polish gate |
| `6d2e4a72` | Present knowledge as decisions and open questions |
| `c19f5410` | Restore the Settings entry in the sidebar footer |
| `7cf65c6e` | Make Bridge pairing QR-first with an honest offline state |
| `b41c49ff` | Scale UI text and restore native navigation at accessibility sizes |
| `d432ca58` | Use concrete Japanese copy and punctuation across screens |
| `3f906f09` | Add anti-slop rules to the shared writing policy |
| `5e61c8dd` | Finish the record reading surface and remaining screens |
| HEAD of this branch | Record native polish audit, decisions and screenshots |

## Status summary

| Check | Result | Evidence |
|---|---|---|
| Baseline Debug build | Passed, 13 warnings | `bitrig build` at start |
| Baseline Release build | Passed, 13 warnings | `bitrig build -configuration Release` at start |
| Baseline regression | Passed (runner exit 0, 186 PASS lines) | `/tmp/np-baseline-checks.log` |
| Final Debug build | **Passed**, 13 warnings | `bitrig build` after the last code edit |
| Final Release build | **Passed**, 13 warnings | `bitrig build -configuration Release` after the last code edit |
| Final regression | **Passed** (exit 0, 342 PASS lines) | `/tmp/np-final-checks4.log` |
| Native polish gate | Passed: 0 blockers, 25 warnings, 75 accepted | `/tmp/np-gate1.log` |
| Detector before/after | 163 → 100 findings | `anti-slop-baseline.md`, `anti-slop-after.md` |
| Japanese copy | 2628 strings, 0 blockers, 0 warnings; 10 advisory | `japanese-copy-review.md` |
| Responsive layout | 0 blockers, 9 intentional `scaleEffect` warnings | `run-responsive-layout-checks.sh` |
| Generation policy/fixture | 13 cases, 0 failures | `run-generation-quality-checks.sh` |
| 375 pt Light screenshots | Verified on the main flow | `docs/native-polish/after/*-375.png` |
| 393 pt Bridge pairing | Verified | `after/bridge-pairing-393.png` |
| 440 pt Home/Library | Verified | `after/home-440.png`, `after/library-440.png` |
| 375 pt AX/Dark Home/Ask AI | Found two breaks, fixed and rechecked | `after/home-ax-dark-375.png`, `after/askai-ax-dark-375.png` |
| Reading surface / remaining screens | Verified at 375; keyboard/AX on Library and Ask AI | `after/record-375.png`, `after/note-375.png`, `after/transcript-375.png`, `after/marketplace-375.png`, `after/journal-archive-375.png` |
| Library AX folder row | Found title squeeze, fixed and rechecked | `after/library-ax-375.png` |
| Keyboard + composer at AX | Verified on Library/Ask AI | `after/library-keyboard-ax-375.png` |
| VoiceOver | Not Run | — |
| Motion recording (50 ms) | Not Run | — |
| Bitrig iOS preview | **Passed** | `bitrig preview -platform iOS`, log `2026-12-14T18-04-49-c2ba4b93` |
| Physical device | Blocked/Not Run | No provisioned device in this pass |
| Apple sign-in | Blocked | Provisioning/Apple ID |
| Google/e-mail auth | Blocked | OAuth/Firebase/account backend |
| Claude Code | Blocked | `ANTHROPIC_API_KEY` |
| Real Bridge on a second Mac | Not Run | Test server stopped |
| Model generation comparison | Not Run | No provider key |

## Commands and results

### Native polish gate

```text
Native polish UI audit
  detector findings: 100
  blockers: 0
  warnings: 25
  accepted exceptions: 75

Japanese UI copy audit
  UI strings read: 2628
  blockers: 0
  warnings: 0
  deslop-ja findings on the extracted copy: 10 (advisory)

Responsive layout audit
  blockers: 0
  warnings: 9

Generation quality audit
  fixture cases: 13
  failures: 0
```

### Full regression

The final run exited 0 with 342 PASS lines and no failing check. It includes
the Bridge tests, the native-polish gate, the source/record benchmarks, and the
branch integration guard. An earlier run hit a transient 901-second WAV fixture
failure in `RecordedAudioTranscriptionChecks`; the same script passed alone and
the full run passed on the next attempt.

### Builds

Debug and Release both succeeded with 13 warnings, the same warning count as
the baseline. No new warning was introduced.

## Screenshot matrix

| Surface | 375 | 393 | 440 | AX/Dark |
|---|---|---|---|---|
| Home | `after/home-375.png` | — | `after/home-440.png` | `after/home-ax-dark-375.png` |
| Record detail | `after/record-375.png` | — | — | `after/summary-ax-375.png` |
| Note / transcript / summary | `after/note-375.png`, `after/transcript-375.png`, `after/summary-375.png` | — | — | — |
| Marketplace / Tasks | `after/marketplace-375.png`, `after/tasks-375.png` | — | — | — |
| Journal archive / settings | `after/journal-archive-375.png`, `after/journal-settings-375.png` | — | — | — |
| Auth | `after/auth-375.png` | — | — | — |
| Documents / People | `after/documents-375.png`, `after/people-375.png` | — | — | — |
| Library | `after/library-375.png` | — | `after/library-440.png` | `after/library-ax-375.png` |
| Ask AI | `after/askai-375.png` | — | — | `after/askai-ax-dark-375.png` |
| Folder / Knowledge line | `after/folder-375.png` | — | — | — |
| Knowledge overview | `after/knowledge-375.png` | — | — | — |
| Sidebar | `after/sidebar-375.png` | — | — | — |
| Settings | `after/settings-375.png` | — | — | — |
| AI model | `after/ai-model-375.png` | — | — | — |
| Bridge pairing | — | `after/bridge-pairing-393.png` | — | — |
| Bridge connected (offline) | `after/bridge-connected-offline-375.png` | — | — | — |
| Bridge sharing on/off | `after/bridge-sharing-on-375.png`, `after/bridge-sharing-off-375.png` | — | — | — |

The connected Bridge screenshot after the Japanese error mapping is pending a
fresh Debug build.

## Performance evidence

The full runner includes the project-source staging benchmark at 100, 1,000,
10,000 and 50,000 records (stage/verify timings, warm reads, full blob decode).
It passed in the baseline and in the final run. Home/Library scroll, Ask AI
streaming, memory use and launch time were not profiled on a device; those are
Not Run rather than claimed.

## What is not verified

- Real device layout, haptics, microphone, Bluetooth, camera, Apple sign-in.
- VoiceOver order and labels on every screen.
- Keyboard avoidance at AX XXXL.
- Reduce Motion motion recording.
- Record detail, note editor, Marketplace, Tasks and journal archive at AX.
- Bridge TLS against a real Mac and a real QR code.
- Summary quality with a real provider before/after.

## Main integration

`main` was 75 commits behind the branch and contained no unique commits. It was
fast-forwarded from `79d389b7` to `7754e34a` in its clean worktree, then pushed
to `origin` and `github`. No conflict resolution or force-push was needed.

## Standalone presentation checks

The full runner is the regression gate. Six auxiliary Python presentation
checks were also run directly:

| Check | Base `d56da350` | This branch | Action |
|---|---|---|---|
| `test_design_tokens.py` | Passed | Passed | Updated for the `@ScaledMetric` font helper; no numeric fixed size in the typography roles |
| `test_settings_presentation.py` | Failed | Passed | Sidebar footer and icon renderer assertions updated to the current account row |
| `test_brand_lab_assets.py` | Failed | Failed (pre-existing) | Not in the runner; launch token/asset expectations are older than Monochrome 1.0 |
| `test_chat_surface_presentation.py` | Failed | Failed (pre-existing) | Not in the runner; older project/recorder contracts |
| `test_experience_presentation.py` | Failed | Failed (pre-existing) | Not in the runner; older ProjectsRootView/Journal-tab contracts |
| `test_sidebar_brand_assets.py` | Failed | Failed (pre-existing) | Not in the runner; 140/96 expectations vs. the current 146/97 production tokens |

The four pre-existing failures are not caused by this branch and are not
disabled or deleted. They need a separate presentation-test refresh against the
current Home/Library/Ask AI architecture.

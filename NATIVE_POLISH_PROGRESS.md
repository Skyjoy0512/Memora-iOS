# Native polish progress

Date: 2026-12-14
Branch: `feat/native-polish-anti-slop`
Base: `d56da350`

Status vocabulary: `Not Started`, `In Progress`, `Implemented`, `Verified`,
`Blocked`, `Not Run`.

## Phase status

| Phase | Status | Evidence |
|---|---|---|
| 0. Preserve branch and baseline | Verified | Tag `backup/pre-native-polish-2026-12-14`; Debug/Release succeeded; full runner exited 0; screenshots in `docs/native-polish/before/` |
| 1. External skills evaluated | Verified | `docs/native-polish/skill-inventory.md` |
| 2. Memora design-review skill | Implemented | `.agents/skills/memora-design-review/`; loaded by the environment |
| 3. Anti-slop audit | Verified | 163 → 100 detector findings; 0 blockers; `anti-slop-after.md` |
| 4. Priority screen fixes | In Progress | Home, Library, Knowledge, Bridge, sidebar, Settings, Ask AI, record/note/transcript, Marketplace, Tasks, journal archive, Auth done; Documents/People not run |
| 5. Japanese UI copy | Verified for the scanned surface | 2628 strings, 0 blockers/warnings; `japanese-copy-review.md` |
| 6. Generation quality | Implemented; model comparison Not Run | Policy + 13 cases; static audit passes |
| 7. Figma fidelity | Partially verified | Approved surfaces protected; no new Figma frame adopted; AX and motion gaps recorded |
| 8. Permanent quality gate | Verified | Five check scripts wired into the full runner; AGENTS.md hook added |
| 9. Regression protection | Verified for the host suite | Final runner exit 0, 342 PASS lines; Bridge/auth/calendar device paths need their own evidence |
| 10. Final validation and handoff | Verified for simulator/host; device Blocked | `NATIVE_POLISH_VALIDATION.md`; preview refreshed; `main` fast-forwarded |

## Screen status

| Screen | Status | Notes |
|---|---|---|
| Home | Verified at 375/440/AX | Calendar card and AX heading fixed |
| Library | Verified at 375/440 | Folder browser; no layout change |
| Ask AI | Verified at 375/AX | Suggestion icon and AX count/gaps fixed |
| Knowledge overview/detail | Verified at 375 | Copy, icons, status metadata |
| Bridge pairing | Verified at 393 | QR primary, manual disclosure |
| Bridge connected | Verified at 375 | Offline state and Japanese error copy |
| Bridge sharing on/off | Verified at 375 | Pending removal state, offline caveat and retry |
| Sidebar | Verified at 375 | Account row with trailing gear |
| Settings root | Verified at 375 | Account row rename |
| Record detail | Verified at 375/AX | AI edit moved to toolbar; no floating overlay |
| Note editor | Verified at 375 | Duplicate heading removed |
| Transcript | Verified at 375 | No floating edit control |
| Marketplace | Verified at 375 | Single close control |
| Tasks | Verified at 375 | Native row/checkbox; no change |
| Journal archive | Verified at 375 | Chevron, hint, shorter copy |
| Auth | Implemented | Scaled text; device sign-in Blocked |
| Omi/device | Implemented | Scaled text; device hardware Not Run |

## Remaining work

1. Documents and People visual passes.
2. Record detail at AX: header is tall; verify scrolling and toolbar overflow on a device.
3. A Reduce Motion recording (the tab-switch video exists).
4. VoiceOver pass.
5. Real-device Apple sign-in, Omi, Bridge, and QR camera.
6. Model-quality comparison with a real provider.

## Blocked

- Apple sign-in on device: provisioning / Apple ID.
- Google and e-mail auth: OAuth/Firebase/account backend.
- Claude Code execution: Anthropic API key.
- Bridge on a real second Mac: no separate Mac/device pairing in this pass.
- QR camera: simulator camera/preview path not exercised.

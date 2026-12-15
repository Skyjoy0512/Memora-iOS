# Performance record

Updated 2026-12-16. The canonical runtime budget, SwiftUI rules and evidence
requirements are in `docs/NATIVE_QUALITY.md`. This file keeps the current
engineering performance decisions and points to the executable checks; earlier
measurement logs remain in Git history.

## Current invariants

- Streaming answers publish the first body text immediately and coalesce later
  updates (at most every 100 ms). They do not re-layout Markdown/structured UI
  for every token; project chat streams its tail in a dedicated leaf and never
  writes SQLite per token. Native UI limits stay at 32 KiB / 8 components / 30
  items per component; MCP candidate lists stay within 16 items / 24 KiB.
- Widgets use a minimal snapshot; project task counts are computed once per
  update. Extensions do not open SQLite and only read bounded files (≤ 64 KiB).
- Ask AI ranking groups tasks by meeting once per question while preserving the
  legacy score/tie/fallback order. Permissions are resolved once per render,
  never cached across questions; taps/transitions/approval re-check at use.
- `HomeMinutes.groups` consumes the cached newest-first `meetingsNewestFirst` and
  stops at the page boundary. `CollectionPerformanceChecks` / `HomeMinutesChecks`
  verify 0/10/100/1,000/5,000/10,000/50,000 fixtures and exact paged-prefix
  parity; a full search still visits every record.
- `TranscriptActiveSegmentIndex` replaces the per-tick linear transcript scan
  with a min-tree query in O(log n), preserving the last matching timestamp for
  sorted, duplicate, missing, unsorted and non-finite timestamps. Synthetic
  1/3/8/24 h host fixtures live in `tools/checks/TranscriptActiveSegmentChecks.swift`.
- `ProjectSearchIndex` keeps the existing 200,000-char/block and 2,000,000-char/
  project limits; unchanged inputs skip re-encoding, changed documents recompute
  sorted JSON/SHA-256, and permission/removal/project changes force resync.
- LocalStore reuses prepared statements within a transaction while preserving
  rollback, timestamps and write ordering. Record persistence failure reporting
  is explicit (`onFailure:`), never confused with success completion.
- B — Flow is one bounded GPU leaf, not an idle loop. It stops when idle, hidden,
  backgrounded, under Reduce Motion/Transparency or at critical thermal state,
  caps to 30 fps under low power/serious thermal, and keeps timers canceled.
- PerformanceLog batches diagnostics in a one-second window while keeping
  immediate display and synchronous flush on background/reset.

## Measurement boundaries

Host Apple Silicon Swift `-O` fixtures measure algorithmic CPU work only. They
are not iPhone Release startup, frame rate, input latency, memory, battery or
thermal measurements. Simulator/device profiling, real LLM latency and paid API
cost comparisons require separate evidence and must not be inferred from host
timings. Re-run `tools/checks/run-performance-checks.py`,
`tools/checks/run-optimization-checks.py` and the design-refresh transcript
checks for current numbers; artifacts go to an external new directory.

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

## 2026-12-22 SwiftUI検索・フォルダ・保存パス計測

計測は専用 iPhone 18 Pro Max シミュレーター（`CDC5F8B7-C2CB-458C-B04A-DA3DABFD488E`、440 pt）
の Bitrig Release ビルドで行った。変更前 `1797859037441-5C01D42E`、変更後
`1797865758162-58561F5B`。合成 SQLite は 50/15、500/150、5,000/1,000（議事録/資料）に
長い日本語文字起こし、複数フォルダ参照、同名資料、期限付きタスク、知識行 150/600/2,000 を含む。
`tools/measurement/performance.e2e.ts` で変更前後とも同じ条件（起動20回、タブ切替20回、
フォルダ開閉5往復、スクロール20回、表示切替5回、検索は1文字ずつ入力して2サイクル、
チャット保存3回、空フォルダ削除3回）を実行した。数値は `PerformanceLog` の内容を含まない名称・
ms・件数だけを使い、アプリ内計測と E2E 操作時間を分けて扱う。

- **未検索・文字入力時の資料走査**: 資料指紋の全件走査は変更前、Library表示・フォルダ開閉・
  検索入力の各操作で 15/150/1,000 件を繰り返し走査していた（例: 大規模の Library 検索で
  144回・144,000件）。変更後は空白クエリとキャッシュ済み入力を走査せず、データ変更後の
  初回検索で1回（1,000件）だけ計算した。指紋は資料のプライバシー、削除、抽出完了、
  プロジェクト追加参照の変更でも更新されることを `SearchRequestChecks` で確認した。
- **照合・並べ替えの MainActor 分離**: Library 検索のローカル照合をスナップショットと
  `Task.detached` に移し、資料本文検索はタイトル/概要照合と本文読み取りをキャンセル可能にした。
  5,000件時の `検索（ライブラリ照合）`（画面ボディ内の合流・フィルター・単一ソート）は
  中央値 49.18 ms → 0.00 ms（p95 59.82 → 0.04 ms、最大 62.18 → 0.97 ms）。
  ローカル照合ログは 32回 → 20回、並べ替えは 64回 → 20回。フォルダ検索も
  中央値 48.77 → 0.00 ms（p95 60.85 → 0.03 ms）。Home は照合本体を MainActor 外へ出したが、
  小規模では `Task.detached` の起動・待機を含むログ値が 0.96 → 8.35 ms に増えた
  （5,000件では 45.84 → 43.87 ms）。この値は画面フレーム時間ではなく、小規模での増加は
  オフロード待ちの観測値として明記し、改善率は推定しない。
- **フォルダ索引・知識辞書・ソートキャッシュ**: フォルダ開閉5往復で
  `entryList` 相当の索引生成は 15回 → 1回（画面表示は同じ件数・順序）、根拠辞書再作成も
  15回 → 1回。議事録一覧ソートは `MeetingOrderCache` に集約し、進捗ラベルの一時更新20回で
  ソート1回・ID位置表1回のまま（`MeetingOrderCacheChecks` と Debug プローブ E2E）。
  `FolderChatScopeCacheKey` に開始日・タイムゾーンを追加し、UTC/東京の固定時刻で
  日付跨ぎとタイムゾーン差の期限超過件数が更新されることを確認した。
- **保存と起動**: 空フォルダ削除の JSON 変換は 5文書（3回で15）→ 1文書（3回で3）、
  大規模の削除全体は中央値 29.77 → 3.05 ms、JSON 変換 11.46 → 0.06 ms、SQLite 書込
  1.30 → 0.14 ms。`persistBatchAsync` は値を MainActor でスナップショットしてから
  JSON 変換を detached 実行へ移した。`storeProjectChat` は同値の再保存をスキップし、
  保存失敗・削除復活・古い結果上書きをホスト検査で確認した。既存の全スレッド同期書き込みは
  3回の実測で大規模 JSON 変換 2.89 ms・SQLite 0.40 ms・直列待機 0.00 ms で、変換コストが
  小さいため同期の保存完了保証を維持した。起動は集計・保守を初回フレーム後のタスクへ遅延し、
  `起動（準備完了まで）` 中央値は 大規模 79.13 → 72.71 ms（読込・デコード・保護判定は維持）。
- **録音・進捗**: `beginProcessing` の700 ms固定待ちを外し、保存確定と
  `waitUntilStopped` の既存バリアを維持した（`RecordingFinalizationChecks` /
  `RecordingRecoveryChecks` 合格）。シミュレーターでは `SpeechTranscriber.isAvailable` が
  偽となり「この端末では利用できません」になるため、保存完了から文字起こしエンジン呼び出し
  までの実測は `Device Pending`（実機のみ）。`処理（文字起こし開始まで）` の推定改善率は
  記載しない。
- **限界**: Instruments は Time Profiler の起動トレースのみ取得でき、SwiftUI / Animation
  Hitches の Hitches instrument は iOS Simulator 非対応で失敗した。ホストプロセス RSS の
  簡易計測（大規模1試行ずつ）は最大 522,080 KiB → 527,552 KiB で、メモリ改善は主張しない。
  実機の音声・GPU・FPS・発熱・電池、実 LLM/有料 API は未検証。

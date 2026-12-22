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

## 2026-12-22 第2パス（検索ローカル先行表示・保存順序・大規模データセット）

計測は専用の iPhone 18 Pro Max シミュレーター（`824E89AF-9997-47EA-8F83-B066368EFE5B`、
440 pt、iOS 27.3）の Bitrig Release ビルドで実施した。変更前は
`release-before`（`46203b11`、`1797888693497-CAA698BE`）、変更後は `release-after`
（`0d8d806a`、`1797894904785-4DD5501C`）。`tools/measurement/performance.e2e.ts` は
合成 SQLite の本文付き資料率を `MEMORA_PERF_TEXT_PERCENT`（10/50/100）で変えられ、
AI 履歴を小/中/大で 100/1,000/10,000 件生成する。今回の実測は 10% のみで、大規模は
議事録 5,000・資料 1,000（うち本文 100）・文書 120・チャット 300・タスク 400・AI 履歴
10,000 件。起動20回、タブ移動20回、フォルダ開閉5往復、スクロール20回、表示切替5回、
検索（ホーム4サイクル/フォルダ3サイクル）、チャット改名保存5回、空フォルダ削除5回を
同一条件で実行した。数値はアプリ内 `PerformanceLog` の中央値（単位 ms、単一実行）で、
イベントループや FPS、フレーム時間ではない。

- **大規模 10%（変更前 → 変更後、中央値）**:
  - 起動（準備完了まで）117.96 → 125.43（p95 127.07 → 135.57）。起動内訳はデコード
    56.84 → 59.71、読込 1.45 → 1.49、会議アーカイブ 57.14 → 59.94、集計 6.90 → 9.70。
  - 検索（ホーム照合）43.08 → 43.16、検索（ローカル照合）44.30 → 44.41、
    検索（資料本文）40.74 → 47.55、検索（資料指紋）0.28 → 0.23（n=1）、
    検索（ライブラリ照合）0.00 → 0.00（p95 0.17 → 0.19）、検索（並べ替え）0.00 → 0.00。
    変更後は新規ログ `検索（初期表示）` 44.47、`検索（ローカル表示）` 0.03、
    `検索（資料候補）` 3.90 が加わった。ローカル照合と資料本文照合は並行に走るため、
    本文率 10% のこのデータではローカル結果表示（中央値 44.47 ms）と本文照合完了
    （中央値 47.55 ms）の差は小さい。ローカル先行表示の効果は本文照合が遅い場合に
    ローカル結果を待たせないことであり、この実行から改善率は算出しない。
  - 一覧（フォルダ索引生成）2.79 → 3.05（n=1）、知識（根拠辞書）0.30 → 0.29（n=1）、
    保存（プロジェクトチャット）3.29 → 2.99（JSON 変換 2.86 → 2.53、SQLite 書込
    0.42 → 0.41、直列待機 0.00 → 0.00）、削除（フォルダ削除）2.48 → 2.34
    （JSON 変換 0.04 → 0.06、SQLite 書込 0.12 → 0.12）。
  - E2E 操作時間（ドライバ待機を含む壁時計でフレーム時間ではない）は、folderSearch
    5238.37 → 5132.80、librarySearch 4859.86 → 4692.90、homeClear 4379.34 → 4263.03、
    folderOpenBack 4010.38 → 3972.62、tabTravel 1470.86 → 1495.64、folderScroll
    1211.35 → 1237.30、chatRename 8633.82 → 8919.86、folderDelete 5587.31 → 6198.55、
    displayMode 4311.73 → 4062.32。単一実行の変動であり、改善・悪化の主張には使わない。
- **小規模 10%（変更前のみ有効）**: `perf-small-base10.json`（議事録 50・資料 15・
  本文 2・AI 履歴 100）は起動（準備完了まで）10.52（p95 13.14）、検索（ホーム照合）
  8.54（n=72）、検索（ローカル照合）1.08、検索（資料本文）1.34、検索（資料指紋）0.01
  （n=1）。変更後の小規模・中規模は、シミュレーターのキーボードフォーカスが外れた
  テストドライバエラー（`No focused text input`）で検索入力ステップが失敗したため
  有効な結果なし（`Failed`）。最終の日本語入力確認だけは `input.fill('予算')` に変更
  した（`ae65339e`）が、1文字ずつの検索入力はシミュレーターのフォーカス状態に依存する。
  中規模（500/150）は変更前・変更後とも有効な完走結果なし（`Not Run`）。本文率
  50%/100% の大規模計測も `Not Run`。
- **再現手順**: `MEMORA_E2E_APP_PATH=<Release app>`、`MEMORA_E2E_SIMULATOR=<専用 UDID>`、
  `MEMORA_PERF_OUTPUT=<外部出力>`、`MEMORA_PERF_TEXT_PERCENT=10`、`MEMORA_PERF_TAG=<tag>` と
  `--config e2e.measurement.config.ts --grep "large synthetic"` などで実行する。大規模の
  変更前後はどちらも同じ専用シミュレーターで 430.00 s / 434.89 s で完走した。
- **限界**: シミュレーター・単一実行・10% 本文率のみで、統計的有意性の検定はしていない。
  変更前後の小規模はホスト上で別のテストが動いていた時間帯を含み、条件を厳密には揃えて
  いない。実機の GPU/FPS/発熱/電池/体感、Instruments の SwiftUI Hitches、実 LLM の
  レイテンシ・コストは未計測（`Device Pending` / `Not Run`）。

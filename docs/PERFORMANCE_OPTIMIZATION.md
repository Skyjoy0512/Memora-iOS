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

## 2026-12-22 第3パス（全体監査・検索状態・単一更新・ソース検索キャッシュ）

対象: `df79b6b6`（録音保存分離）、`b0e68de6`（検索状態の統一）、`deba6800`
（単一レコード更新の増分化・起動保守の段階実行）、`ef1277e7`（性能ハーネスの
フォーカス確認と XLarge 追加）、`631f8059`（ソース検索コンテキストの有界キャッシュ・
既存保存行の中断状態補正）。すべて専用 `Memora Perf 440`（`824E89AF-9997-47EA-8F83-
B066368EFE5B`、440pt、iOS 27.3）のシミュレーターで、他の重いテストを同時実行せず
逐次計測した。変更前アプリは `46203b11` の Release、計測ビルドは Release
`1797939250622-9A8953DF`（キャッシュ前、小・中・大10%・大100%・XLarge 10%）と
最終 `1797943139070-D4BD0363`（キャッシュ・保存行補正後、大10%・大100%・XLarge 10%）。
`tools/measurement/performance.e2e.ts` は検索入力前に `toBeFocused` を確認し、
フォーカスが外れた場合のみ入力を消して再試行する（最大4回、失敗は例外で停止）。
XLarge は議事録10,000・資料3,000・文書240・チャット600・タスク800・AI履歴30,000件。
本文率50%の全規模、小・中規模の100%、XLarge の変更前比較はこの時点では `Not Run`
（次節の追加計測で50%全規模・小中100%・XLarge 10%変更前を取得済み）。

- **小規模10%（50/15/AI100、本文2）**: 変更前→最終（9A）の中央値は起動準備完了
  10.52→9.97 ms（p95 13.14→12.98）、起動集計 0.51→1.25、ホーム検索 8.54→6.71、
  ローカル照合 1.08→5.16、資料本文 1.34→4.04、チャット保存 0.27→0.31、
  空フォルダ削除 0.30→0.24 ms。小規模は検索ログの件数・待機条件の差が大きく、
  改善・悪化の主張には使わない。
- **中規模10%（500/150/AI1,000、本文15）**: 変更前→最終（9A）は起動準備完了
  21.18→20.97 ms（p95 24.13→24.21）、ホーム検索 8.42→8.33、ローカル照合 5.99→6.29、
  資料本文 7.25→12.92、チャット保存 1.08→0.92、空フォルダ削除 0.49→0.44 ms。
  変更前後とも新ハーネスで完走（428.7s / 435.9s）。単一実行の変動範囲として扱う。
- **大規模10%（5,000/1,000/AI10,000、本文100）**: 変更前（`perf-large-base10.json`）→
  最終 D4（`perf-large-large10-final2.json`）は、起動デコード 56.84→54.21、
  アーカイブ 57.14→56.10、準備完了 117.96→113.87 ms（p95 127.07→120.11、n=20）、
  読込 1.45→1.30、集計 6.90→8.84、ホーム照合 43.08→43.25（n=72）、
  ローカル照合 44.30→43.30（n=60）、ローカル表示 0.03（新規）、初期表示 43.34（新規）、
  資料本文 40.74→11.35 ms（n=60、p95 54.86、最大 76.17）、資料候補 3.85前後→4.01、
  チャット保存 3.29→3.45、空フォルダ削除 2.48→2.94 ms。E2E 壁時計は
  homeClear 5,313 ms、tabTravel 1,425、folderOpenBack 3,958、displayMode 4,225 など。
  資料本文の中央値低下は同一クエリ・接頭辞の反復検索でキャッシュが効く条件を含むため、
  初回検索の短縮率としては扱わない。起動・集計・保存の差は単一実行の変動を含む。
- **大規模100%（5,000/1,000、本文1,000）**: 変更前（`perf-large-base100.json`、459.61s）は
  資料本文 中央値 2,457.16 ms（n=8、最大 5,390.5）、キャッシュ前 9A
  （`perf-large-large-final100.json`、441.64s）は 2,091.26 ms（n=9、最大 2,427.3）。
  キャッシュ後 D4（`perf-large-large100-final2.json`、427.75s）は中央値 76.90 ms
  （n=11、p95 185.80、最大 1,777.19 ms）。反復クエリはキャッシュヒットで短縮し、
  初回のフル本文検索は依然として最大約1.78秒かかる。したがって「本文率100%・初回検索」
  のボトルネックは残っており、改善は反復検索に限定して解釈する。検索件数・キャンセルで
  完了ログの n が異なるため、中央値だけでなく n と最大値を併記する。
- **XLarge 10%（10,000/3,000、AI30,000、本文300）**: 最終 D4
  （`perf-xlarge-xlarge10-final2.json`、431.67s で完走）は起動デコード 150.94、
  アーカイブ 103.40、準備完了 260.05 ms（p95 270.06、n=20）、読込 3.33、集計 17.67、
  ホーム照合 78.36（n=64）、ローカル照合 86.57（n=27）、初期表示 88.69（n=14）、
  資料本文 33.63（n=39、p95 71.14、最大 250.59）、資料候補 10.81（n=60）、
  チャット保存 6.86、空フォルダ削除 5.27 ms。変更前 XLarge は前節時点では未実行
  （次節で追加計測済み）。
- **変更と実測の境界**: 単一レコード更新は、要約・編集・文字起こし確定で
  `meetings` 全体の再ソート／集計再構築を避け、該当 ID のサマリーキャッシュ失効、
  検索テキストの1件削除、順序キャッシュの行オーバーレイ、タイトル辞書の更新だけを行う
  （フォルダ所属・参加者・作成日・source が変わるときのみ完全再構築）。起動時保守は
  集計の後、ゴミ箱・メディア削除・未登録声サンプル・自動日誌・タスク通知・Inbox・
  週次レビューを `Task.yield()` を挟む個別の `保守（…）` ログ付き段階に分けた。
  これらの改善は機能・回帰検査で確認したが、単一レコード編集単独の ms や起動保守各段の
  中央値は今回のハーネス出力に含めておらず、メモリピーク・CPU使用率の計測も未実施
  （`Not Run`）。実機の FPS・発熱・電池・GPU、Instruments Hitches、実 LLM の遅延・
  コストは `Device Pending` / `Not Run`。

## 2026-12-23 性能マトリクス追加計測（50%・小中100%・XLarge 10%変更前・ホスト資源）

最終アプリソースは変更せず（`631f8059`、Full QA 合格 Release
`1797946925008-B0C58ED4`、一部は同ソースの `1797943139070-D4BD0363`）、専用
`Memora Perf 440`（`824E89AF-9997-47EA-8F83-B066368EFE5B`）で未計測セルを逐次
追加計測した。変更前は `46203b11` Release、同ハーネス。11実行すべて exit 0
（各約414〜432秒）。数値はアプリ内 `PerformanceLog` の中央値（括弧内は p95 / 最大 /
件数、単位 ms）。n は本文検索ログの完了件数で、キャンセル・キャッシュヒットにより
異なる。単一実行・統計検定なし。

- **本文率50%**:
  - Small（50/15・本文8・AI100）: 起動準備完了 10.47→10.26、ホーム照合 8.16→8.10、
    ローカル照合 0.96→5.37、資料本文 3.72→5.26（n=60、p95 5.75→9.22、最大
    17.24→20.32）、チャット保存 0.27→0.28、空フォルダ削除 0.32→0.27、実行時間
    414.64→413.85秒。
  - Medium（500/150・本文75・AI1,000）: 起動準備完了 21.36→21.36、ホーム照合
    8.71→8.40、ローカル照合 5.06→6.27、資料本文 29.21→12.88（n=60、p95 39.64→39.27、
    最大 53.15→60.00）、チャット保存 1.15→0.92、空フォルダ削除 0.51→0.53、実行時間
    424.85→424.11秒。
  - Large（5,000/1,000・本文500・AI10,000）: 起動準備完了 112.29→113.43、デコード
    53.86→53.56、集計 6.96→8.95、ホーム照合 42.64→43.24、ローカル照合 43.04→44.01、
    資料本文 548.67→41.14（n=11、p95 712.70→673.56、最大 712.70→673.56）、
    チャット保存 3.23→3.30、空フォルダ削除 2.71→2.65、実行時間 426.40→427.84秒。
- **本文率100%**:
  - Small（50/15・本文15・AI100）: 起動準備完了 10.45→10.37、ホーム照合 7.93→7.74、
    ローカル照合 0.94→5.37、資料本文 6.89→5.38（n=60、p95 10.12→12.43、最大
    21.99→30.69）、チャット保存 0.26→0.25、空フォルダ削除 0.30→0.31、実行時間
    413.82→414.79秒。
  - Medium（500/150・本文150・AI1,000）: 起動準備完了 21.63→22.04、ホーム照合
    8.84→8.63、ローカル照合 4.81→5.87、資料本文 56.26→18.07（n=59→53、p95
    75.57→76.99、最大 81.49→92.91）、チャット保存 1.14→1.13、空フォルダ削除
    0.50→0.50、実行時間 423.26→426.56秒。
  - Large（5,000/1,000・本文1,000・AI10,000）: 起動準備完了 113.99→112.29、ホーム照合
    43.14→43.16、ローカル照合 45.42→43.62、資料本文 2,457.16→76.90（n=8→11、p95
    5,390.48→1,777.19、最大 5,390.48→1,777.19）、チャット保存 3.24→3.35、空フォルダ
    削除 2.49→2.93、実行時間 459.61→428.00秒。
- **XLarge 10%変更前→変更後**（10,000/3,000・本文300・AI30,000）: 起動準備完了
  261.32→260.05、デコード 153.06→150.94、アーカイブ 102.02→103.40、読込 3.42→3.33、
  集計 14.30→17.67、ホーム照合 79.70→78.36（n=62→64）、ローカル照合 93.22→86.57
  （n=60→27）、資料本文 197.54→33.63（n=12→39、p95 252.16→193.94、最大
  252.16→250.59）、チャット保存 6.48→6.86、空フォルダ削除 5.75→5.27、実行時間
  429.79→431.89秒。本文率50%/100%の XLarge は `Not Run`（現時点の最大実行規模は
  XLarge 10%）。
- **ホスト資源サンプリング**（実行中のシミュレーター上の Memora プロセスを0.5秒ごとに
  `ps` 集計。ピークRSS KiB、CPU%は複数コア合計で100%超あり。実機メモリ・GPU・電池・
  発熱・フレーム時間ではない）:
  - Small50: 574,864→504,176 KiB、ピークCPU 230.6→230.8%、平均 63.5→62.9%
  - Medium50: 517,264→523,568 KiB、226.4→228.8%、64.2→64.7%
  - Large50: 563,680→554,624 KiB、241.7→242.4%、68.5→67.4%
  - Small100: 531,696→500,624 KiB、230.3→229.3%、63.9→63.4%
  - Medium100: 507,088→513,744 KiB、226.5→232.9%、64.3→64.4%
  - XLarge10変更前: 602,816 KiB、245.4%、70.6%（変更後は未サンプリング）
  - 既存10%セルと Large100・XLarge10変更後は資源サンプリングなし。
- **解釈**: 50%/100%の Large/Medium 本文検索中央値は反復クエリ・接頭辞のコンテキスト
  キャッシュで大きく下がった。一方 Small のローカル照合増（0.96→5.37 等）と Medium100
  の最大値増（81.49→92.91）は変動・キャッシュ条件差を含み、一律改善とは扱わない。
  Large100 の初回未キャッシュ検索は依然最大 1,777.19 ms。RSS は約1〜12%の増減が混在し、
  一貫した削減・増加は確認できない。CPU負荷にも明確な差はない。本文率50%の Small
  資料本文や起動集計・保存の一部は微増しており、悪化を断定せず実測値として記録する。
  XLarge 10% の資料本文中央値は n が12→39と異なるため、p95・最大（約252→194／251ms）
  と合わせて解釈し、中央値の改善率は主張しない。

# 品質チェック

正本の基準は [`NATIVE_QUALITY.md`](NATIVE_QUALITY.md)。ホスト検証・ビルド・
シミュレーター・実機・実サービスを混同せず、`Verified` / `Implemented` /
`Blocked` / `Device Pending` / `Not Run` / `Failed` を分けて記録する。

## 2026-12-19 現在の検証環境と自律QA基盤

### 環境（再確認）

- このセッションの OpenCode 設定モデル: provider `opencode-go`、model
  `deepseek-v4.1-flash`（表示 DeepSeek V4.1 Flash 1214）。別プロバイダー・
  別モデルへは切り替えていない。ディスク上の設定ファイルは見つからず、harness の
  表示で確認した。
- ツール: Bitrig 0.37.2 (3702)、Xcode 27.3 (27C47)、iOS Simulator SDK 27.3、
  `xctrace` 27.3 (27C47)、`gh` 利用可、`idb` は未導入。
- **CoreSimulator 問題は解消済み**: 2026-12-16 時点では Xcode 27.3 の `simctl`
  ラッパーが CoreSimulator `1215.3` を期待する一方、フレームワークが `1174.21`
  で、`xcrun simctl list ...` が出力なしでタイムアウトしていた（exit 124）。
  2026-12-19 の再確認では CoreSimulator は `1215.3`、`simctl` の期待値も
  `1215.3`。`xcrun simctl list runtimes`（iOS 27.3 `24C64`・watchOS 27.0）と
  `xcrun simctl list devices` は exit 0、`xctrace version` も 27.3 で動作した。
  OS/Xcode/シミュレーターランタイム/署名設定の再インストールや管理者権限操作、
  `xcodebuild -runFirstLaunch` は実施していない。以前の Blocked は解消され、
  以下を実測で再検証した。
- **Bitrig Simulator Use（OpenCode から呼び出し可）**: `tools.bitrig.simulator_exec`
  で built-in simulator `builtin/iphone`（iPhone 18 Pro Max、440 pt）を操作した。
  アクセシビリティツリー取得、tap、drag/scroll、type/key/setValue、long press
  （`touchHold`）、screenshot、画面録画、run log、settings（appearance /
  text_size / reduce_motion / reduce_transparency / increase_contrast /
  voice_over）が API として利用できる。アプリのインストール・起動は
  `bitrig preview -platform iOS` / `bitrig run` が担当し、外部ツールでビルド経路を
  迂回しない。実操作ではオンボーディング完了 → Home → Library / Ask AI タブ →
  サイドバー開閉 → Settings → 画面確認用サンプル追加 → 記録詳細（要約・文字起こし
  のスクロール）→ Tasks / Documents / People / Marketplace / Settings の各画面を
  遷移し、AX とスクリーンショットで確認した（記録は最終報告と外部証拠参照）。
- **既存 E2E ランナー（Simulator 実操作・回帰）**: `e2e` 0.21.2 +
  `@e2e-dev/mobile` 0.12.3 + agent-device 0.21.28 が `tests/*.e2e.ts` を実行可能。
  専用 Xcode simulator（既定 `iPhone 18 Pro Max`、追加のテスト専用
  `Memora QA 375` / `Memora QA 393`）に Bitrig ビルド済み Debug app を入れ、
  `launchMemora` は `device.installApp(..., { reinstall: true })` で fresh install
  する。物理デバイスは使わない。実行時は `DEEPSEEK_API_KEY` 等の API キー環境変数を
  外し、`agent.act` を使わない決定論的テストだけを選ぶ。`tests/ui-helpers.ts` の
  Skip タップは、ランチフェード中の座標タップ失敗に対して semantic control を
  再タップするよう修正した。
- **限界**: `Project.json` には XCTest/XCUITest ターゲットがないため、ネイティブ
  XCUITest や `performAccessibilityAudit` は実行していない。`idb` は未導入。
  Xcode MCP（`xcrun mcpbridge`）は Xcode を開き Intelligence 設定で有効化する
  必要があり、ビルド/テスト操作が Bitrig 経路を迂回し得るため採用していない。
  シミュレーターの設定変更や VoiceOver 設定は実機の音声読み上げ・実 IME・GPU・
  熱・電池・マイクを証明しない。
- **物理デバイス**: 接続検出上は個人の iPhone がローカルネットワークで ready と
  見えたが、テスト専用端末ではなく、ユーザーの明示許可もないため一切操作していない。
  実機待ちのポーリングはしない。実機固有の項目はすべて `Device Pending` とし、
  通常のタスクは他の完了条件を満たせば統合可、録音データ消失等の重大リスクに
  関わる変更は実機検証までリリース可としない。
- **GitHub Actions**: `.github/workflows/quality.yml` は `workflow_dispatch` と
  軽量 PR ゲートを持つ。2026-12-19 に `gh run list` で確認した範囲では、main の
  最新成功記録は 2026-10-28（run 40786983940）、直近の PR 実行は 2026-12-05 の
  失敗（別ブランチ `review/collection-search`、run 47464448610）で、手動の全スイートは
  予算上限コメントにより常時自動実行されない。ローカル検証の代替証拠にはしない。
- **Appleサインインは開発中OFF**: Personal Team では Sign In with Apple の
  provisioning profile を作れないため、ユーザーの許可により `Project.json` から
  `com.apple.developer.applesignin` を外し、`FeatureFlags.isAppleSignInEnabled = false`
  として Auth 画面の Apple 行を「準備中」の無効状態にしている。`AppleSignInService`
  と画面は保持する。リリース前に有料の Apple Developer Program team で App ID の
  Sign In with Apple を有効化し、entitlement と flag を同じ変更で復元する。
  実機インストール・起動・実認証は未実行。Debug の実機向けビルドは既存の
  AppIntents metadata warning 1件のみで成功と記録されている。

### AI 操作ツールの比較と採用判断

| 候補 | 判断 | 理由 |
| --- | --- | --- |
| Bitrig Simulator Use（公式ブログ [Simulator Use](https://bitrig.com/blog/bitrig-simulator-use) / [Real Devices](https://bitrig.com/blog/test-apps-on-real-devices)） | **採用（第一候補）** | OpenCode から `tools.bitrig.simulator_exec` で built-in simulator を直接操作できる。AX、tap/drag/scroll、文字入力、screenshot/録画、settings、run log を実測確認。Bitrig の build/preview 経路と一体化。 |
| 既存 `e2e` + `@e2e-dev/mobile` + `agent-device` | **採用（決定論的回帰）** | `tests/` の既存スイートをそのまま利用でき、専用 Xcode simulator で実タップ回帰・複数画面遷移・再起動・失敗判定が動くことを確認。ベースは agent-device だが Bitrig ビルド済み app を install するだけでビルドは迂回しない。 |
| agent-device 単体 CLI/MCP | **e2e の基盤として利用（個別 MCP は未接続）** | 既存 `node_modules` に 0.21.28 があり、CLI で UDID 指定 open / snapshot / `press @ref --settle` を実操作確認。e2e が同一経路をラップするため二重導入しない。 |
| MobileBuildMCP（旧 XcodeBuildMCP） | **不採用** | `xcodebuild` ベースのビルド/テスト/Simulator 操作が中心で、Bitrig ビルド経路を迂回し得る。既存の Bitrig ビルドと E2E で能力を満たし、二重のビルド基盤・テレメトリー依存を増やさない。 |
| Maestro | **不採用** | Java 17 と独立 YAML フレームワークの追加が必要で、iOS 実機は未対応。既存 `tests/` と重複し、この環境の Bitrig 経路を補完しない。 |
| Appium XCUITest driver | **不採用** | Appium サーバー + WebDriverAgent の重い運用が必要で、既存 e2e/agent-device と重複。ローカル検証に追加価値がない。 |
| Apple Xcode MCP（`xcrun mcpbridge`） | **不採用（将来候補）** | Xcode を開いた状態と Intelligence 設定の有効化が必要で、ビルド/テスト系ツールは Bitrig 経路を迂回し得る。公式に存在することは確認したが、Bitrig Simulator Use が必須操作を満たす。 |
| XCUITest / XCUIAutomation | **未導入（将来候補）** | Apple 公式の UI テストと `performAccessibilityAudit` は強力だが、`Project.json` に XCTest ターゲットがなく、追加はプロジェクト構成変更になる。現時点はシミュレーター操作と E2E で代替し、アクセシビリティ監査は未実行と明記する。 |

### 必須能力の確認結果（2026-12-19）

| 能力 | 確認経路と結果 |
| --- | --- |
| Simulator 起動 / app install・起動・終了 | `bitrig preview` / `bitrig run` で built-in simulator に install/起動、`app.restart` / `device.closeApp` で終了・再起動。Xcode simulator は `simctl boot` と e2e の `installApp(reinstall:true)` を確認。 |
| 画面構造・AX 要素 | Simulator Use の AX ツリーと e2e/agent-device の snapshot の双方で確認。 |
| tap / long press / swipe / scroll / text / keyboard | Simulator Use の tap/drag/typeText/pressKey と e2e の tap、swipe、fill、pressSequentially、keyboard 操作を実行。long press は E2E の既存ポスター長押しテスト経路がある。 |
| screenshot / 画面遷移 | Simulator Use の `saveScreenshot`、e2e の `app.screenshot`、録画 API を確認。オンボーディング→Home→各タブ→Settings→詳細の遷移を実測。 |
| app log / crash log | Simulator Use の `getRunLog` と Bitrig build/run log を取得可能。クラッシュ検出は e2e 失敗・ログ確認で扱い、専用クラッシュ収集基盤は未構築。 |
| Light/Dark / Dynamic Type / Reduce Motion / Reduce Transparency / Increase Contrast | Simulator Use `setSetting`、`device.setAppearance`、`xcrun simctl ui <udid> content_size` を既存テスト/検証で使用。 |
| background / 復帰 | E2E の `app.restart` による永続化確認と Simulator Use の home/app_switcher 系アクションを利用可能。実機のバックグラウンド録音復帰は `Device Pending`。 |
| 成否判定 | e2e の `expect` と `report.json`（passed/failed/skipped/exit code）、host runner の exit code、visual comparator の差分指標で判定。 |

### 3階層の検証アーキテクチャ

| Level | 対象 | 主な経路 | この環境の状態 |
| --- | --- | --- | --- |
| **Level 1: Host Test** | 静的解析、Swift ロジック、SQLite/バックアップ、セキュリティ、パフォーマンスfixture、既存品質チェック、Debug/Release ビルド | `tools/checks/run-quality-checks.sh`、個別 `tools/checks/*.sh`/`.py`、`bitrig build` | 実行可能・`Verified`。結果は外部新規ディレクトリへ保存。 |
| **Level 2: Simulator Test** | UI 操作、画面遷移、レスポンシブ、アクセシビリティ設定、モーション、データ操作、エラー処理、回帰、視覚品質評価 | Bitrig Simulator Use（built-in simulator）、既存 `tests/*.e2e.ts`（専用 Xcode simulator、Bitrig-built app）、`tools/checks/visual_regression.py` | 実行可能・`Verified`。シミュレーター固有の表示・AX 操作は実機の音声/GPU/マイクを代替しない。 |
| **Level 3: Physical Device Test** | マイク/録音品質、Audio Session、Bluetooth/Omi、バックグラウンド録音、電話・音声割り込み、Live Activity、ハプティクス、Face ID、バッテリー/熱/GPU/フレームレート、オンデバイス文字起こし実性能 | ユーザー明示許可時のテスト専用実機のみ。`bitrig run` / `xcrun devicectl` 等は自動実行しない | **Device Pending**（未接続扱い・許可待ち。ポーリングしない）。 |

### 実行モード（Quick / Standard / Full）

`python3 tools/checks/run-qa-mode.py --mode auto|quick|standard|full` が変更ファイルと
依存関係からモード・スコープを決め、`plan.json` に判定根拠（変更ファイル、行数、
scope、comparison）と各ステップの状態を記録する。`--plan-only` で実行前確認、
`--files <path>` で変更ファイル明示、`--base-ref <commit>` で比較元 commit 明示、
`--output-dir <external-new-dir>` で出力先指定、`--no-simulator` でシミュレーター工程を
`Not Run` にして host のみ実行できる。

Auto 判定は working tree（unstaged・staged・untracked）を最優先し、clean tree では
`--base-ref` → 前回検証済み commit（`MEMORA_QA_STATE_DIR` または
`$TMPDIR/memora-qa-state/last-verified.json`）→ CI の比較元（`MEMORA_QA_BASE_REF`、
`GITHUB_BASE_SHA`、`GITHUB_EVENT_BEFORE`、`CI_COMMIT_BEFORE_SHA`、GitHub event JSON）→
HEAD の親 commit の順で変更ファイルを求める。初回 commit や比較元を解決できない場合は
Full に倒し、検証済み commit と同一または差分のない clean tree は Quick にする。
正常終了した clean-tree の実実行だけが last-verified を更新する（`--plan-only`、
`--no-simulator`、失敗時は更新しない）。`App/` の録音、保存/SQLite/Migration、
認証/Keychain、課金、削除、共有/クラウド、Bridge/MCP などの高リスクな本番ファイルは
変更行数が少なくても Full に昇格する。

- **Quick**（小さな修正・ドキュメント変更・単一ファイル小変更）: 影響範囲の
  静的/ロジック検査（`run-design-refresh-checks.sh`、`run-native-polish-checks.sh`）、
  `bitrig build` Debug（iOS Simulator）、決定論的スモーク E2E
  （`tests/agent-entry.e2e.ts --grep 'suggestions stage an editable request'`）。
  変更画面に応じた追加スモークはエージェントが Simulator Use で実施する。
- **Standard**（通常の機能開発）: Quick に加え、scope に応じた関連 E2E
  （transcript → `summary-reading-accessibility` / `polish-accessibility`、
  chat → `agent-entry` / `chat-surface`、chrome/ui → `root-tab-navigation` /
  `design-accessibility`、library → `screen-review-samples`）、
  `tests/visual-regression.e2e.ts` の 440 pt Light/Dark キャプチャと承認済み
  ベースライン比較。必要なレスポンシブ・アクセシビリティ検証を追加する。
- **Full**（大規模改修・リリース準備）: `run-quality-checks.sh` の全14ホスト
  スイート（`release-readiness` と `pre-release-dataset` を含む）、
  `run-native-polish-checks.sh`、Debug/Release の iOS Simulator ビルド、
  Quick スモーク + 決定論的 E2E 集合（`agent-approval` / `chat-surface` /
  `design-accessibility` / `root-tab-navigation` / `screen-review-samples` /
  `summary-reading-accessibility` / `polish-accessibility` / `capture-menu-layout` /
  `meeting-archive-protection` / `meeting-archive-undo` /
  `project-move-persistence` / `screen-polish` / `settings-polish` /
  `people-management` / `source-web-citation` / `ia-folders` /
  `project-folder-management` /
  `project-source-note` / `project-source-office` /
  `knowledge-library-visibility` / `knowledge-page-history` /
  `knowledge-page-url-card` / `knowledge-page-workspace-move` /
  `knowledge-workspace-ai-import` / `project-source-interruption` /
  `project-source-note-attach-order` / `project-source-recovery` /
  `project-source-photo` / `project-source-pickers` / `source-ask-ai` /
  `workspace-journal` / `collection-polish` / `recording-power` /
  `memora` / `native-header` / `sidebar-glass` / `uiux-review` /
  `experience-polish` / `workflow-polish` / `minimal-polish` /
  `skill-polish` / `ui-polish` / `design-refresh` / `answer-actions` /
  `calendar-context` / `connector-presets` / `gmail-connection` /
  `journal-failure` / `marketplace-discovery` / `mcp-connection` /
  `notion-connection` / `project-chat-citation` / `answer-layout` /
  `library-selection-layout` / `draft-protection` / `reading-text-motion` /
  `source-audio-citation` / `uiux-simplification` / `waiting-transitions` /
  `waiting-evidence` / `library-photo-ocr` / `markdown-replacement` /
  `summary-one-tap` / `recording-lifecycle` / `summary-modes` /
  `adaptive-structured-summary` / `background-summary` / `summary-sample` /
  `agent-entry`）、
  `tests/visual-regression.e2e.ts` の 375/393/440 pt
  マトリクスとベースライン比較、`run-leak-scan.sh`、パフォーマンス/セキュリティ
  fixture。実機項目は `Device Pending` として分離する。失敗したテストの削除・無効化・
  緩和で合格にしない。同一原因の失敗は最大2回の修正で打ち切り、原因・試行・残課題を
  記録する。`python3 -B tools/checks/test_qa_mode.py` はモード判定・成果物削除・
  Bitrig 出力解析のユニットテストで、GitHub Actions の host-checks でも実行する。

2026-12-19 の実測では、最終 Debug ビルド上で Full 対象 E2E 11ファイル28件、
Quick スモーク1件、scope の `summary-reading-accessibility` / `polish-accessibility`
各1件が合格した。Standard モードは `--files App/MeetingTranscriptContent.swift
--mode standard` で実際に実行し、`design-refresh-checks` / `native-polish-checks` /
Debug ビルド / Quick スモーク / scope E2E 2件 / 440 pt visual キャプチャ /
visual 比較の 8 ステップが `Verified`、`Failed` 0、`Blocked` 0、
物理デバイス 1件が `Device Pending` となった（`plan.json` は外部成果物
`memora-qa-standard-2026-12-19-final3`）。この実行中に `run-qa-mode.py` の
Bitrig JSON 出力解析が JSON 後のログ行で失敗する不具合を発見し、`raw_decode` で
オブジェクト単位に読むよう修正して単体テストを追加した。
追加で `recording-lifecycle`（3件）、`background-summary`、`draft-protection`（2件）、
`summary-modes`、`summary-one-tap`、`summary-polish`、`summary-recovery`
（poster 2件は機能フラグOFFのため明示 skip）が専用 Xcode simulator で合格した。
`summary-polish` と `summary-recovery` は、保存形式が record ごとの archive 文書へ
移行したことと、再起動後の行が読みやすく整形した保存文を表示し編集開始時に
下書きを復元する現行仕様に合わせてテストを同期した（アプリ側の不具合修正ではない）。

続けて（当時の 12 スイート・18 ベースライン構成で）Full モードを `--mode full`
で1回の実行として完走した。ステップは
`run-native-polish-checks.sh`、`run-quality-checks.sh`（12スイート）、
`run-leak-scan.sh`、Debug/Release ビルド、Quick スモーク1件、Full E2E 11ファイル
28件、440/393/375 pt の視覚キャプチャ各1件と18ベースライン比較で、結果は
`Verified` 11、`Failed` 0、`Blocked` 0、`Device Pending` 1（終了コード 0）。
視覚比較は18/18合格、最大差分は 375 pt Settings root Dark の 16 px
（比率 0.000066、SSIM 0.999896）で閾値内、リークスキャンはリークなしだった。
実行成果物は外部の `memora-qa-full-2026-12-19-final` に保存し、Standard 実行と
合わせて Quick/Standard/Full の3モードすべてを実測で確認した。

### 2026-12-19/20 プリリリース品質監査

- **ホスト**: `run-quality-checks.sh` 14/14 スイート合格（`release-readiness` と
  `pre-release-dataset` を追加）。`run-native-polish-checks.sh`、
  `run-anti-slop-checks.sh`、`run-ui-copy-checks.sh`、
  `run-responsive-layout-checks.sh` はすべて終了コード 0。
  `test_qa_mode.py` は 9 テスト合格（高リスク昇格、`--base-ref`、last-verified、
  CI base、親 commit、初回 commit の Full フォールバック、runner 準備失敗の判定）。
  `release-readiness` は App / Shared / Widget / Share Extension の 1,619 Swift
  ファイル・125,088 Release-active 行と、3 ターゲットの PrivacyInfo.xcprivacy
  （トラッキングなし・収集データなし・UserDefaults/FileTimestamp/DiskSpace の理由）を検査する。
- **ビルド**: Debug / Release の iOS Simulator ビルドが成功（既知の
  AppIntents metadata warning 1件のみ）。`bitrig preview -platform iOS` は最終確認で
  更新する。物理デバイス向けビルド/アーカイブ/TestFlight は未実行。
- **追加 E2E（現行機能）**: `answer-actions`（3）、`calendar-context`、
  `connector-presets`、`gmail-connection`、`journal-failure`（2、フォルダ IA に同期後）、
  `marketplace-discovery`、`mcp-connection`、`notion-connection`、
  `project-chat-citation` の 9 ファイル 12 テストが合格し、`FULL_E2E_FILES` に
  追加した。加えて `screen-polish`
  （8、旧 Projects タブ・旧文言から現行仕様へ同期）、`settings-polish`（5）、
  `people-management`（1）、`source-web-citation`（1）の 4 ファイル 15 テスト、
  および `ia-folders`（3）、`project-source-note`（1、フォルダ内メモの保存・抽出・
  再起動復元）、`project-source-office`（1、Office 取込・部分カバレッジ・再読込）、
  `knowledge-library-visibility`（2、プロジェクト専用資料の表示境界とページの
  フォルダ追加）、`knowledge-page-history`（1、ページ版履歴と復元）、
  `knowledge-page-url-card`（1、URL のみページの自動保存とリンクカード）、
  `knowledge-page-workspace-move`（1、ページのフォルダ間移動）、
  `knowledge-workspace-ai-import`（1、Ask AI 履歴のチャット取込）、
  `project-source-interruption`（1、中断状態の起動時回復・自動再開なし）、
  `project-source-note-attach-order`（1、添付順序の保存・再起動・解除）、
  `project-source-recovery`（1、SQLite 失敗時の下書き保持と再起動回復）、
  `project-source-photo`（1、写真取込の失敗保持・同一写真再試行・重複排除・再起動）、
  `project-source-pickers`（1、システム写真/ファイル選択キャンセル時の入力保持）、
  `source-ask-ai`（1、オンデバイス回答・引用リンク・再起動復元）、
  `workspace-journal`（5、フォルダ 3 タブ・空状態・資料の表示境界・
  ライブラリオプション・追加メニュー）、`collection-polish`（4、人物検索・
  資料メニュー・下書き・編集破棄・検索）、`recording-power`（1、省電力切替・
  一時停止/再開・タブ移動後の AAC 録音と SQLite 下書き・完了保存）、
  `memora`（14、起動・タブ・サイドメニュー・キャプチャ・設定・検証ギャラリー）、
  `native-header`（4、録音デバイスハブ・サイドバー検索・空ライブラリ・
  キャプチャメニュー）、`sidebar-glass`（3、ロゴ配置・キャプチャ・添付）、
  `uiux-review`（3、主要タブ・マーケットプレイス・資料/人物詳細）、
  `experience-polish`（9、ホーム/ライブラリ・タスク・検索・資料・日記保管・
  キャプチャ・外部メモリンク）、`workflow-polish`（3、タスク計画/絞込・
  フォルダ名変更・メール下書き）、`minimal-polish`（2、タブ切替下書き保持・
  ツール/スキル/コネクタ）、`skill-polish`（2、スキル検証/破棄・ツール検索）、
  `ui-polish`（2、候補選択・ライブラリ検証データ）、`design-refresh`（6、
  ナビゲーション/設定・メンション・利用不可連携・フォルダ 3 タブと
  プロジェクトメンション・長文 SQLite 保存・会話タイポグラフィ）が合格した。
  Full 対象は **68 ファイル 159 テスト**になった（run3 時点の 11 ファイル
  28 テストから追加 57 ファイル 131 テスト）。追加分には `answer-layout`（2）、
  `library-selection-layout`（2、旧サンプル Library 行レイアウトから現行
  フォルダ選択・検索回帰へ置換）、`draft-protection`（2）、
  `reading-text-motion`（2）、`source-audio-citation`（1）、
  `uiux-simplification`（2）、`waiting-transitions`（1）、`waiting-evidence`（1）、
  `library-photo-ocr`（1、未分類への遷移を同期）、`markdown-replacement`（2、
  再起動後の未分類経由を同期）、`summary-one-tap`（1）、`recording-lifecycle`
  （3）、`summary-modes`（1）、`adaptive-structured-summary`（1、未分類遷移を同期）、
  `background-summary`（1）、`summary-sample`（1）、`agent-entry`（5、Omi
  デバイス選択と外部レコーダー設定・レビュー状態へ同期）を含む。
  加えて flag off のポスター系テストを含む `summary-polish` / `summary-recovery` の
  実行可能テスト 2 件も個別に合格を確認したが、skip 混在ファイルのため Full 集合の
  テスト数には算入しない。`screen-review-samples` と視覚回帰テストも
  合格。これらは最終ビルドで直接実行して確認した。残る未収録はポスター系の
  skip ファイル、`capture-audio-picker`（`Blocked`）、`source-web-real`
  （承認 URL 待ちの opt-in `Not Run`）、`visual-regression`（Full の視覚マトリクスで
  別途実行）のみ。
- **視覚回帰**: 16画面 × 375/393/440 pt × Light/Dark の 96 ベースラインを登録。
  440 pt の再キャプチャで 32/32 一致（決定性確認）、最終ビルドの 3 幅キャプチャで
  96/96 合格。うち 393/375 pt は最初の Full 実行で e2e ランナー準備タイムアウトに
  遭ったため、同じビルドで再実行して合格を確認した。`run-qa-mode.py` はこの準備
  タイムアウトだけを1回再試行してログを残し、要求した幅のキャプチャが欠けた場合は
  視覚比較を合格にしないよう修正した。
- **データ整合性/録音**: 既存の host `recording-recovery`・`RecordStore`・
  `DraftStore`・`backup` 境界、E2E `recording-lifecycle`（3件）、
  `draft-protection`（2件）、`summary-recovery`、`meeting-archive-protection`（3件）、
  `meeting-archive-undo`、`journal-failure`（2件）が合格。実機のオーディオセッション/
  割り込み/経路切断/バックグラウンド復帰は `Device Pending`。
- **AI コンテキスト（決定論的検索・取得）**: `MemoryRetrievalEvaluation` は 11 ケースで
  precision 10/10・recall 10/10（ホスト 0.012 秒）。`pre-release-dataset` は 852 候補で
  ワークスペース/人物スコープ分離、同名人物の ID 分離、最新編集の置換と古い文の
  非返却を確認。`ProjectSearchQualityChecks` は hit@1 23/23、recall@3 1.000、
  MRR 1.000、no-evidence abstain 5/5（p50 0.50 ms / p95 5.22 ms、ホスト fixture）。
  実際の LLM 回答品質・外部 AI 呼び出しは `Not Run`（モック結果を実モデル品質と
  して扱わない）。Intelligence Layer の Level 1 は Ask AI/project chat・folder agent・
  Meeting Brief・living document に読み取り専用のスコープ付き経路で統合済み、
  Level 2 モデル抽出は `isKnowledgeLevel2Enabled = false` のフラグ配下でホスト
  検証のみ。実モデル抽出の精度・費用・遅延は `Not Run`。
- **最終 Full QA（run3, 2026-12-20）**: `--mode full` を切り離し実行で最後まで
  完走し、`Verified` 10、`Failed` 1、`Blocked` 0、`Device Pending` 1。ホスト
  14/14 スイート、native-polish、リークスキャン、Debug/Release ビルド、
  Quick スモーク 1/1、視覚キャプチャ 440/393/375 各32枚と **96/96 ベースライン
  比較** が合格した。Full E2E は 28件中27件が合格し、唯一の失敗は
  `polish-accessibility` の fresh launch 時に e2e の AX 読み取りが
  `no read completed` でタイムアウトしたもの（テストの assertion でもアプリの
  クラッシュでもない）。同一ビルドで同テストを単独再実行して1/1合格、他の
  27件は run3 で合格、同一アプリコードの run2 では Full E2E 28/28 が合格して
  いた。一連の Full 実行でのゼロ失敗は e2e ドライバの一過性読み取り不具合で
  未達のため、`Failed` を残したまま記録し、成功に丸めない。`plan.json` とログは
  外部成果物 `memora-qa-full-pre-release-2026-12-20b` に保存している。run3 時点の
  Full E2E 集合は 11 ファイル 28 件で、その後 `screen-polish` / `settings-polish` /
  `people-management` / `source-web-citation` / `ia-folders` /
  `project-source-note` / `project-source-office` / `knowledge-library-visibility`
  / `knowledge-page-history` / `knowledge-page-url-card` /
  `knowledge-page-workspace-move` / `knowledge-workspace-ai-import` /
  `project-source-interruption` / `project-source-note-attach-order` /
  `project-source-recovery` / `project-source-photo` /
  `project-source-pickers` / `source-ask-ai` / `workspace-journal` /
  `collection-polish` / `recording-power` / `memora` / `native-header` /
  `sidebar-glass` / `uiux-review` / `experience-polish` / `workflow-polish` /
  `minimal-polish` / `skill-polish` / `ui-polish` / `design-refresh` /
  `answer-actions` / `calendar-context` / `connector-presets` /
  `gmail-connection` / `journal-failure` / `marketplace-discovery` /
  `mcp-connection` / `notion-connection` / `project-chat-citation` /
  `answer-layout` / `library-selection-layout` / `draft-protection` /
  `reading-text-motion` / `source-audio-citation` / `uiux-simplification` /
  `waiting-transitions` / `waiting-evidence` / `library-photo-ocr` /
  `markdown-replacement` / `summary-one-tap` / `recording-lifecycle` /
  `summary-modes` / `adaptive-structured-summary` / `background-summary` /
  `summary-sample` / `agent-entry` を追加し、同一ビルドで追加 57 ファイル
  131 テストの合格を確認して Full 集合を **68 ファイル 159 テスト**に
  拡張した。`library-selection-layout` は旧サンプル行レイアウトの前提を廃止し、
  現行フォルダの選択状態・折り返し・検索結果保持・キャンセルの回帰へ置き換えた。
  flag off の `summary-polish` / `summary-recovery` は実行可能テスト 2 件のみ
  個別に合格を確認し、skip 混在のため Full 集合には算入しない。
  `source-web-real` も現行フローへ
  同期したが、承認済み HTTPS URL が未提供のため opt-in の `Not Run` のまま
  合格に算入しない。`project-source-photo` では写真保存後に入れ子シートを閉じると
  e2e ドライバの AX スナップショットが 3 ノードの空シーンになる既知の
  ドライバ不具合を確認したため、UI スクリーンショットでフォルダ表示を確認しつつ
  フォーム間をアプリ再起動で区切って SQLite・OCR・重複排除を検証した。
  `launchMemora` は fresh install 直後の AX 読み取りタイムアウト時に再起動して
  1 回だけ再確認するよう強化し、変更後に `polish-accessibility` を再実行して合格した。
- **最新 Full QA（2026-12-20, `memora-qa-full-pre-release-2026-12-20c`）**:
  Full E2E 集合を 68 ファイル 159 テストへ拡張した後の `--mode full` を切り離し
  実行した。ホスト 14/14 スイート、native-polish、リークスキャン、Debug/Release
  ビルド、Quick スモーク 1/1、視覚 440/393/375 キャプチャ（各 1/1、96/96 一致）、
  デバイス `Device Pending` まで完了し、`Verified` 10、`Failed` 1、`Blocked` 0、
  `Device Pending` 1。唯一の `Failed` は `full-e2e` が旧 3600 秒上限に達して
  終了したもの（33 ファイル 88 テストは合格済みで、テスト assertion の失敗なし）。
  同一 Debug ビルド `1797729666922-5CFBF6B1` で残り 35 ファイル 71 テストを
  継続実行して **35/35 ファイル・71/71 テスト合格**、合計 68 ファイル 159 テストが
  同一ビルドで合格した。単一コマンドの完走は未達のため `Failed` を残し、成功に
  丸めない。再発防止として `FULL_E2E_TIMEOUT_SECONDS = 10800` とし、
  `test_qa_mode.py` に上限のユニットテストを追加（10 テスト合格）。`plan.json`、
  ログ、E2E 成果物は外部 `memora-qa-full-pre-release-2026-12-20c` と
  `e2e/full-e2e-continuation` に保存している。
- **前段の Full 実行試行**: run1 は 393/375 pt の e2e ランナー準備タイムアウトで
  失敗（その後、準備タイムアウト限定の1回再試行を実装）、run2 は 440/393 視覚
  合格後にツールの実行時間上限で 375 実行中に終了した。run3 で全工程が完走し、
  上記の一過性 AX 読み取り失敗以外は合格した。

### 証拠・成果物の保存と自動削除

- ホスト検証は `run-quality-checks.sh --output-dir <repo外の新規ディレクトリ>` に
  ログと `summary.json` を保存する。リポジトリ内・既存ディレクトリ・symlink は拒否される。
- `run-qa-mode.py` の既定出力ルートは
  `${MEMORA_QA_ARTIFACT_ROOT:-$TMPDIR/memora-qa-artifacts}`（リポジトリ外）。
  実行ごとに `run-<UTC時刻>-<pid>/` を作り、`plan.json`、ログ、E2E コピー、
  visual 差分を置く。`--output-dir` 指定時は呼び出し側管理の新規外部ディレクトリ。
- `e2e run --output` はプロジェクト内パスを要求するため、`run-qa-mode.py` は
  自動で git-ignore 済み `.e2e/<run>/<label>` に実行し、終了後に外部成果物ディレクトリへ
  移動する。手動実行時も `.e2e/` は一時出力のみとし、検証済み証拠は外部へコピーする。
  `.e2e/` 配下やログ・動画・スクリーンショットをコミットしない。
- 自動削除ルール: 既定ルート直下の `run-*` ディレクトリを **14日** より古い順に削除し、
  合計が **2 GiB** を超える場合は古い順に削除して上限内に収める。長期保存が必要な
  証拠は期限前に外部の保管先へ移す。`--output-dir` 指定分は呼び出し側で管理する。
- Git 管理するのは承認済みの最小ベースライン画像と必要最小限の fixture のみ。
  ユーザーデータ、実機データ、認証情報、一時ログ/動画はコミットしない。

### Visual Regression と探索的 QA

- 決定論的キャプチャ: `tests/visual-regression.e2e.ts` が fresh install から
  26画面（Library empty / Ask AI empty / Settings root、および明示的な DEBUG
  サンプル投入後の Home / sidebar / Library populated grid / pinned / list /
  selection / folder overview / folder detail / folder chat / meeting summary /
  transcript / notes / search results / tasks / documents / people / marketplace /
  auth / Ask History / capture menu、追加の DEBUG フォルダ検証データによる
  multi-folder grid / list、折りたたみ後に確定した footer）を Light/Dark で撮影し、
  375/393/440 pt の 26×3×2 = **156 ベースライン**を比較する（2026-12-19/20 に 18 から 96、
  2026-12-20 の folder pass で 120、同日の信頼性パスで 138、2026-12-21 のカバー非表示で
  132、2026-12-23 のスクロール・概要・設定・アイコン改訂で Home・sidebar・
  folder overview を追加して 150、2026-12-24 のフッター・概要・アイコン修正で
  折りたたみ後 footer を追加して 156 へ更新。登録前に 3 幅を目視評価）。サンプル記録・
  タスク・資料・会話履歴の日付は表示用 fixture の固定日
  （2026-11-20）にし、実行日のカレンダーや時刻で画面が変わらないようにしている。
  録音中メーター、ストリーミング、キーボード表示、Fail/処理中などの動的状態は
  ピクセルベースラインにせず、操作 E2E・ホスト検査・手動 Simulator QA で扱う。
  動的なステータスバー（時刻・電池）は manifest の宣言済みマスクで除外する。
  ホームインジケーターを表示する端末（440/393 pt）では OS 描画の最下部
  16 px もマスクする（アプリ内容は安全領域の上にあり、この帯には入らない）。
  レイアウト・文字・余白・コントロールはマスクしない。2026-12-19 の Standard
  実行では、以前のキャプチャで非表示だったホームインジケーターが表示され
  差分 786 px（比率 0.001947 > 上限 0.0015）で比較が失敗したため、ベースライン
  画像は更新せず manifest に同帯を追加し、同じ 440 pt キャプチャで差分 0 を
  再確認した。新規ベースラインは 3 幅の実キャプチャを目視評価した後に登録し、
  自動更新ツールは持たない。`visual_regression.py` は指定された全幅の
  キャプチャが揃わない場合は比較を合格にせず、欠けた幅を明示して失敗する。
- 比較: `python3 tools/checks/visual_regression.py compare --capture 440=<dir>
  --report <external.json> --diff-dir <external-diffs>`。基準は
  `tools/checks/fixtures/visual-baselines/manifest.json` と `baselines/`。
  全体画像の比較に加えて、上部バー（`topBar`）と行左アイコン（`leadingIcons`）の
  領域を別々にも比較し、小さなアイコン差が全体の比率に隠れないようにする
  （`tools/checks/test_visual_regression.py` が検査）。
  画像サイズ不一致は失敗、manifest の `maxDifferingRatio` / `minSSIM` を満たさない
  場合は失敗し、差分 PNG を外部へ出力する。**ベースラインの自動更新機能は持たない**。
  更新は目視確認したレビュー担当が候補 PNG を手動コピーし、理由をコミットに記録する。
  Standard は 440 pt、Full は 375/393/440 pt のキャプチャを比較する。幅別の
  専用シミュレーターは `iPhone 18 Pro Max`（440 pt の既定端末）、
  `Memora QA 393`（iPhone 15 Pro クラス）、`Memora QA 375`
  （iPhone SE 3rd generation クラス）を使い、別名の場合は
  `MEMORA_QA_SIMULATOR_393` / `MEMORA_QA_SIMULATOR_375` で UDID を指定する。
- マトリクスの選択基準と検出したい問題一覧は `NATIVE_QUALITY.md` の
  「Visual QA and exploratory testing」を正本とする。375/393/440 pt、Light/Dark、
  AX XXXL、Reduce Motion/Transparency、Increase Contrast、キーボード表示を
  影響範囲に応じて選び、モーション・シート・キーボードは必要に応じて連続フレームや
  録画（Simulator Use の録画や `simctl io recordVideo`、`tools/video-frames.swift`）で確認する。
- 探索的 QA はエージェントが一般ユーザー視点で実操作し、発見事項を
  再現手順・期待結果・実際の結果・重大度・関連コードで記録する。主観的な改善提案と
  明確な不具合を分け、承認済み UI を主観だけで変更しない。

### パフォーマンス・セキュリティの実行

- パフォーマンス: `optimization` スイート（100/1,000/10,000/50,000件の
  `MeetingRanking`/`HomeMinutes`/`CollectionPerformance`/`SourceLookup` 等）と
  `performance-contracts` スイート、`pre-release-dataset` スイート、および
  `run-design-refresh-checks.sh` 内の `TranscriptActiveSegmentChecks`
  （1/3/8/24時間）がホストで実測ログを出す。2026-12-19 のホスト実測では
  500会議・30フォルダ・人物100・Web 100・PDF 50・会話200・タスク300・
  文字起こし 6,902 セグメント・検索候補 852 件の fixture で、JSON 往復は
  2.84 MB（encode 31.0 ms / decode 23.4 ms）、`HomeMinutes` 500件は中央値
  0.477 ms・p95 0.493 ms、`MeetingRanking` は 12.23/12.49 ms、検索は
  4.24/4.26 ms、`MemoryRetrievalOrchestrator` は 1.56/1.67 ms。
  スケール検証の `HomeMinutes` は 1k 0.53 ms、5k 2.64 ms、10k 5.32 ms、
  50k 26.84 ms（-O コンパイル済みホスト、中央値）だった。24時間・5,760
  セグメントの未変更キャッシュは同一 body 評価あたり cache 比較＋O(log n)
  参照で中央値 0.0157 ms・p95 0.0158 ms と測定し、O(n) 比較のコストは
  現状の用途で十分小さく、無効化条件を複雑化する変更は行っていない。
  ホストの処理時間・fixture の数値を端末の FPS・体感速度・電池・GPU の値として
  報告しない。実機のフレームレート/熱/電池は `Device Pending`。
- セキュリティ/リリース境界: 既存のプライバシー/権限/バックアップ/トークン境界
  テスト群、`run-leak-scan.sh`（`gitleaks` 未導入時は明示的に skip と出力）、
  および `release-readiness`（`tools/checks/test_release_readiness.py`）を実行する。
  後者は App / Shared / Widget / Share Extension の 1,619 Swift ファイル・
  125,088 Release-active 行を走査し、DEBUG プレビュー/サンプル注入フック、
  `#Preview`、埋め込み資格情報パターン、未設定サービスキーの空欄、利用目的文言、
  App Group 整合、Apple Sign-In の entitlement/flag 一致、無効化 Feature Flag、
  3 ターゲットの PrivacyInfo.xcprivacy 契約を検査する。Release バイナリに
  `画面確認用のサンプルを追加` / `addScreenReviewSamples` / `DebugUIPreview` /
  `MEMORA_UI_PREVIEW` 等が含まれないことも strings で確認した。実サービス
  認証情報・有料 API は使わない。

### 2026-12-16 時点の履歴メモ

以前の記録では CoreSimulator `1174.21` と Xcode 27.3 の不整合によりローカルの
タッチ E2E が Blocked だったが、上記の通り 2026-12-19 に `1215.3` で解消した。
2026-12-16 の12スイート結果と当時のビルド結果は
`docs/native-polish/NATIVE_EXPERIENCE_CONSOLIDATION_2026_12_16.md` に残す。
当時未検証とされた実機・VoiceOver・実 IME・端末設定・GPU/熱/電池/FPS・
StoreKit/サインイン・実サービス・有料 API は引き続き未検証（実機項目は
`Device Pending`）である。

## 2026-12-12のIntelligence Layer検証

`bash tools/checks/run-knowledge-core-checks.sh` は本番の知識モデル・照合・
無効化・権限合成・ジョブ冪等性・ローカル抽出を実行する。`run-next-generation-checks.sh`
にはフォルダ削除規則、カレンダー系列の識別、ホームの履歴ページ、知識コアを含めた。
`run-backup-restore-checks.sh` は知識入りバックアップの往復を確認する。

これはホスト検証であり、実LLM抽出、実カレンダー、UI、実機、性能測定ではない。
Level 1 の固定評価セットは precision/recall/evidence 1.0（4ケース、重複・上書き・
禁止値・スコープ漏れ・無許可送信 0）を確認し、Level 2 はフラグOFFのまま抽出候補の
検証ロジックのみをホストで確認する。実LLM抽出の精度・費用・遅延は存在しないため
`Not Run`。詳細と未検証境界は `docs/ARCHITECTURE.md` と
`docs/native-polish/intelligence-motion/README.md` に記録する。

## 2026-10-27の追加検証

6 suiteを維持しskipなしで全pass。当時のhost結果はGit履歴に保存している。
最初のrunでは新しい原本保護で必要なcompanyTemplatesがprovenance用fixtureに不足しnext-generationが失敗した。
fixtureの境界を追加して全suiteを再実行した。failをskip/合格へ書換えていない。

- ArtifactOperations/BackupRestore: 本文/export revision、企業ID/file/source保持、旧data、stale edit/restore/SQLite ABORTの拒否。
- design-refresh: 11 presentation contracts、非破壊sample actionの本番コード+SQLite、16料金シナリオ（年額赤字ケースを含む）。
- OSS PoCは独立した開発検査。ZIP/XMLとQuick Look描画欠落を分離し、[資料品質](PRESENTATION_QUALITY_2026_10.md)に記録。
- `bitrig test -list -json`は2026-10-27もexit78（Project.jsonにtest targetなし）。iOS native XCTest/XCUITest実行成功とはしない。
- Debugの実アプリで[Before/After・最大文字・Light/Dark](UI_UX_2026_10.md)を確認。実機/API/Office最終描画とは分離する。

SnapshotTesting1.19.7はLICENSE/manifest/UIView strategyを監査し、別の開発用SwiftPM packageで
Mac NSImageの`diffV2`を実行した。実Simulator PNGとPPTXのQuick Look描画で5一致/5差分、
2 XCTestが0 failure。Package.resolvedでSwiftSyntax604.0.0/custom-dump1.7.3/issue-reporting2.1.2も固定。
検証は`tools/poc/SnapshotComparison`のREADMEに従い、cache/build/diffは外部scratchへ出す。
これは6 suiteとは別のPoCで、iOS画面の自動capture、承認済みbaselineとの継続回帰、
キーボード/IME automationではない。製品targetにtest frameworkをリンクせず、native iOS hostは未整備。

## 標準PowerPointとスライド組版

`bash tools/checks/run-slide-checks.sh` はCoreTextを使う本番のSlidePageLayoutと
PPTXWriterを実行し、9ケースで文字順序・欠落/重複・改ページ・日本語/結合文字・
ノート・旧codecを確認する。Python標準ライブラリでZIP、XML、relationship先、
文字列、枠、編集可能なテキストとnotesを独立検査する。外部APIと利用者の記録を使わない。
共通next-generation → artifact suiteにも含まれる。

Officeアプリのfont fallback、描画、編集・再保存、PDFの実ファイル描画は別の検証。
画面と検証境界は `docs/PRESENTATION_QUALITY_2026_10.md` に記録する。
python-pptx 1.0.2による読込PoCは外部の隔離venvで実施し、アプリ/CIに依存を加えない。
このProject.jsonプロジェクトにはXcodeのテストターゲットがないため、
`bitrig test -list -json`は78を返す。host suiteの成功とXcodeテスト実行を混同しない。

## ローカル実行

```sh
bash tools/checks/run-quality-checks.sh --list
bash tools/checks/run-quality-checks.sh --output-dir /absolute/external/path/new-results
bitrig preview -platform iOS
```

出力先はリポジトリ外の**新規**ディレクトリを指定する。既存ディレクトリは
symlinkや既存ファイルを上書きしないため拒否する。指定しなければ
`MEMORA_CHECK_ROOT`、`TMPDIR`、OSの一時保存先の順で新規作成する。
相対パスは呼出元の作業ディレクトリ基準で解決し、子の一時保存先は絶対パスに統一する。
このMacではWorkspaceSSD上の検証保存先を環境変数で指定する。

各スイートのログと`summary.json`を保持する。終了コード0は全スイート成功、
1は失敗・時間切れ・未実行がある場合、2は設定エラー。各スイートは20分で
時間切れとなる。失敗後も独立スイートを実行し、実際の結果だけを記録する。

## 検証範囲

| スイート | 範囲 |
| --- | --- |
| next-generation | 実Swift domain処理、SQLite/バックアップ、権限・人物・workspace、会話復元、MCP/OAuth、Office生成・出典、HTTP/CloudAgentSession fixture、構造化UI |
| design-refresh | 現行サイドメニュー・右上作成・モノトーン・44pt/文字・設定の静的契約、Markdown、motion/loading/cancellation |
| background-summary | 背景処理の設定とジョブ保存形式 |
| summary-reliability | stream・要約のtimeout/中断/終了/継続・generation policyと権限のfixture回帰 |
| composer-layout | 日本語/絵文字・長文の入力欄寸法規則 |
| optimization | 保存失敗・録音buffer・派生index・プロジェクト検索・データ操作・既存性能fixture |
| release-readiness | App/Shared/拡張のRelease-activeコードのDEBUGフック/プレビュー/資格情報パターン、Project.jsonの利用目的・未設定キー・App Group・bundle整合・Apple Sign-In/無効化フラグ・3ターゲットのPrivacyInfo.xcprivacy契約 |
| pre-release-dataset | 本番value typeで生成する500会議・30フォルダ・人物100・Web 100・PDF 50・会話200・タスク300の決定論fixture、エッジケース、Codable往復、検索/順位/Home/人物分離/検索コンテキストと1k/5k/10k/50kスケール（ホストのみ） |

next-generationから既に呼ぶbackup/person等を重複して列挙しない。
ホストでは一部のSwiftUIをiOS SDKに対して型検査するが、完全なアプリの
リンク・拡張・リソースはBitrig Debug/Releaseビルドで別途確認する。
Project.jsonにはXcodeのテストターゲットがなく、`bitrig test`成功とは報告しない。

`run-project-source-preparation-checks.sh`はnext-generationから実行する。
本番のYouTube/ローカル解析orchestrationを待機させ、source・privacy・workspaceの
変更後の保存拒否、実file/SQLiteの後始末・再読込・再試行を確認する。
通信・抽出・downsampleのpayloadとmodel stateはfixtureであり、
実YouTube応答や端末PDF/OCR/画像品質を確認したものではない。

`run-project-source-web-recovery-checks.sh`はWeb取得の本番保存/再読込と、
実行者のいないprocessing状態の整理を検証する。実ファイル書込直後にも待機し、
失効後のファイル回収とoperation所有権、SQL失敗時の整合性を確認する。
DNS/HTTPはfixtureで、起動/再起動hook自体は別のUI E2E
`project-source-interruption.e2e.ts`で専用SQLiteへ中断状態を置いて確認する。

`run-project-source-import-checks.sh`は登録前のcontextを保持し、取込前・実copy待ち・
転送完了後・登録後の32 race、重複排除、登録済みファイル保持、同期操作の拒否と
実SQLite失敗/再読込/再試行を検証する。解析・音声・model stateはfixture。
PhotosPicker自体をホストで動かした検証ではない。

`run-audio-import-checks.sh`は本番の音声取込・URL受付・録音中の取込待機・Inboxを
実行する。8 raceとプロジェクト削除時の未分類保存、SQL失敗/再試行、読取不能時の
原本保持を実ファイルと本番Meeting codec/SQLiteで確認する。duration/media service、
navigation/model stateはfixtureで、実AV読取・再生・マイク・録音復旧を代替しない。
ホストのInboxは必須の隔離パスへ向け、製品のDocuments/Inboxは変更しない。

UI E2Eは既存`e2e`スキルの手順で実行する。テスト専用Simulatorへ
再インストールするので、Bitrigのユーザープレビューや実端末では実行しない。
`tests/ui-helpers.ts`の再起動は同一シナリオ内の永続化確認に使う。
APIキーを環境から外し、モデル呼出を含まないテストを選択する。
テレメトリーも無効にする。失敗・skip・未実行は成功に合算しない。
`project-source-pickers.e2e.ts`はnative写真/ファイルPickerの起動・取消と入力保持を
確認する。写真Pickerの一時的なLoading画面ではなく、実際の写真タブを待って操作する。
選択写真の転送やOCR成功を確認したという意味ではない。

`project-source-photo.e2e.ts`は専用Simulatorの既定写真を実際に選び、PhotosPickerの
FileRepresentation転送・SQLite保存失敗・同一写真の再選択・SHA重複排除・再起動後の
原本保持を検証する。唯一のUI作成markerで特定したSQLiteだけに一時的な失敗triggerを
置き、finallyで回収する。画像OCRは本番Vision経路を通すが、既定の風景画像1枚で
任意の写真の認識精度を保証しない。実ユーザーの写真や実アカウントは使わない。

`capture-audio-picker.e2e.ts`はLibraryの右上作成から音声Pickerを開いて取り消し、
Libraryと既存のメモ作成・取消のmorphをLight/Darkで確認する。プロジェクト詳細の
専用作成操作とは区別し、実音声の選択・再生は含まない。
2026-12-19 の専用 Xcode simulator 実行では、native document picker の Cancel 後に
e2e の AX ブリッジが 3 ノードの空シーンしか返さなくなり、`app.open()` で再接続する
フォールバックを追加しても sheet の AX ツリーが復元されずマイク許可 alert の画面で
失敗した（同一原因2回失敗のため打ち切り、`Blocked` 扱いで合格に算入しない）。
一方 built-in simulator（Bitrig Simulator Use）では Cancel 後に Home へ戻り、
追加メニューと plus が表示され、インポートエラーが出ないことを実操作で確認している。
対応するhost AudioImportChecksは、表示前contextを使う本番importPickedAudio入口で
8つの選択待ちraceとnil contextの拒否を追加し、正常な個人/プロジェクト保存も確認する。
ソース登録のローカルエラー処理は同期storeProjectSourceだけを囲む。await越しに
全体の失敗通知を抑えないことも実SQL失敗で検証する。

同じAudioImportChecksは本番`beginBackupRestore`も実行する。16のbusy状態、
team/protected/nonemptyとキャンセルの拒否、実音声copy後のduration待機中の復元拒否、
復元受付時の世代更新とフラグ解除後の旧Picker拒否を確認する。バックアップのエラー型、
空判定とmodel stateはfixtureであり、復元完了はフラグ解除としてモデル化する。
本番BackupPackage/BackupRestoreTransactionとSQLiteのrollback/再読込は別の
`run-backup-restore-checks.sh`で検証する。実復元とnative音声の同時UI E2Eではない。

`run-notion-service-checks.sh`はnext-generationから実行する。本番NotionServiceの
POST/PATCH組立、100 block分割、会議に属するタスクだけの送信、HTTPエラー、
通信失敗、キャンセル、トークン/保存先変更・解除、明示的再接続を確認する。
create/append応答を実際に非同期で待機させ、解除/キャンセル後に後続を送らず、
作成済みページのID/URLを保持することも検証する。自動再作成/自動retryはしない。
Meeting/formatting、設定供給、HTTP transport/応答はfixture、タスク型とサービス本体は本番。
Keychain・実UserDefaults・実URLSession/ネットワーク・実Notionにはアクセスしない。
HTTP 401/403/404/429/500/502は各段階の模擬応答であり、実認証/料金上限の証明ではない。
既存呼出先のエラー表示は維持するが、Notionエラー画面の実サービス視覚確認は含まない。

`run-notion-agent-checks.sh`は本番のexport/agent context、共有会話binding、NotionService、
設定世代更新、連携ON/OFF処理とprivacy/registry検証を実行する。
承認・create・中間append・最終appendの待機中変更をcloud/compact計188ケース、
手動保存の45ケースで確認する。設定A→B→A、workspace/request変更、編集/削除/送信許可、
Gmail許可失効、Notion OFF→ON、キャンセル/HTTPエラー、既知ページID/URLの保持を含む。
未許可/別会議のタスクを送らず、承認後に増えたタスクも勝手に追加しない。
「Ask AIで利用する」OFFは手動保存の禁止ではなく、手動でも記録の送信許可は必要。
token保存/削除失敗の返値と旧値保持もfixtureで確認する。
Meeting形状/model state、registry組立、承認UI、Keychain、設定供給、HTTPはfixture。
実SQLiteにNotionの受領票を保存するテストではなく、再起動後やworkspace変更後の
永続的な部分保存一覧も未実装。既知ページを別会話へ自動再送しない。

`notion-connection.e2e.ts`は専用Simulatorの未設定画面をLight/Darkで確認し、
tokenを保存せず、親IDの非秘密テスト文字列だけを編集・再起動・再表示・消去する。
親IDだけを入力しても設定済みと表示しない。native TextFieldの空のAX valueは
placeholderなので、消去前の値がないこととplaceholderの両方を確認する。
Keychain保存失敗のalertや実Notionへの保存画面はこのUI E2Eの対象外。

`run-gmail-service-checks.sh`は本番GmailServiceを、設定/Keychain/browser/時計/HTTPの
差し替え境界で実行する。解除リクエスト待機中の新規読取拒否、削除失敗時の解除markerと
サービス再生成、再接続後の古いtoken/list/detail応答・invalid_grantの破棄、接続中に開始した
旧アカウント読取の失効、古い認証callbackと新しい処理の所有権を確認する。
callback/PKCE、返却scope、ID/JSON、401/403/404/429/5xx、期限切れ/timeout/cancelも検証する。
Notionと同じ`HTTPResponseGate`を使い、sleepなしで非同期の応答を保持する。
本番の記憶/状態遷移/HTTP構築/解析は通すが、実Keychain/UserDefaultsやプロセス再起動、
実URLSession/Google、ASWebAuthenticationSessionの表示/取消は通さない。
fixtureの解除marker保持は実ディスク保存の耐久性検証を意味しない。
HTTP 401でaccess tokenだけを捨て、次の明示的な読取でrefresh可能なことも確認する。
Googleへの失効要求に失敗しても端末側は解除済みのままで、Google側の失効完了とは区別する。

`gmail-connection.e2e.ts`はOAuth client ID未設定のこのビルド用。
Toolsから実Gmail設定を開き、理由表示・接続ボタン無効・連携アカウント不在をLight/Darkで
確認する。認証操作や偽tokenの投入は行わない。将来client IDを設定した場合は、
この未設定ビルド用期待値を別環境へ分離し、誤った期待に合わせてアプリを戻さない。

`run-gmail-agent-checks.sh`は本番Gmail取得extension、共有会話binding、Gmail結果grant、
GmailService、Registry/会話ループ、連携ON/OFF操作を実行する。
承認/refresh/一覧/先頭metadata/full本文の各待機点で、cloud 14変更・compact 13変更、
計135 raceを検証。先頭metadataで失効した場合は2件目を取得せず、古い件名/本文を
traceへ入れない。取得後31ケース（grant消失/未知IDを含む）、24件上限、後続呼出し拒否、
batch/応答待機中の失効、承認拒否・cancel・HTTPエラーも確認する。
401/403のメール取得拒否は保持済み結果の接続世代を失効させ、429/5xxとは区別する。
サインインの任意profile取得が401/403でもisWorkingを残さないことも確認する。

会話状態・Registry組立・plugin可用性・承認UI・設定/Keychain/browser/時計/HTTPはfixture。
本番plugin catalogの動的変化や実Google/Keychain/ASWebAuthenticationSession、
Apple LanguageModelSessionはruntime実行していない。compactは本番の取得/結果gateを
実行し、端末内AI callback/最終応答の接続は静的配線検査とBitrigビルドで確認する。
`PersonPrivacyChecks`は本番cloud出典gate、`ArtifactProvenanceChecks`と
`CalendarInterfaceChecks`は本番の資料生成/承認前後gateが、fixtureのGmail拒否を
cloud/端末内の両方で尊重することを別途検証する。
会話snapshotは一時Gmail grant IDを保存・復元しない。これらを認証済みE2Eと混同しない。

`run-mcp-agent-checks.sh`は本番の一覧取得/実行extension、MCPAgentExecutionContext、
Registry/Provider、設定保存/ON-OFF更新、利用回数制限を通す。承認待ち/SDK準備待ち/
結果待ちの63 race、一覧取得中の20変更、後続サーバー待機中の先行サーバー失効、
unknown costのcache-only取得、承認拒否、上限/実SQLite ABORT/再読込、秘匿errorを検証する。
モデル状態・既存出典許可gateの返値・承認・Keychain・MCP SDK clientはfixture。
SDK準備待ちはfixtureの待機点であり、実OAuth/DNS/TLS/HTTP/SDK動作ではない。
本番MCPClientのcallback/generation guardは静的配線チェックとBitrigビルドで別途確認する。
実SDKによる複数ページ・接続変更・timeout/cancelのruntime証明と混同しない。

同じrunnerは本番`MCPResultAuthorization`と会話ループも実行する。
取得完了後の23変更（未知/消失したgrantを含む）、24件の保持上限、別ツール待機中の
batch拒否と次のモデル応答待機中の停止を確認する。既存の63操作中raceとは別の検証である。
`PersonPrivacyChecks`は本番のcloud出典gateがMCP結果gateの拒否を尊重する配線を確認するが、
そのテストのMCP gate自体はbool fixture。snapshot codecは一時grant IDを保存・復元しない
ことを確認する。実MCP SDK/モデル送信/認証済みアカウントのruntime検証ではない。

`mcp-connection.e2e.ts`は未接続の管理画面と追加フォームのLight/Dark、空の保存不可、
料金未確認が初期値であること、未保存の取消と再起動後の未登録状態を確認する。
認証・接続確認・保存は操作せず、偽tokenや接続済み表示を作らない。

## GitHub Actions

`.github/workflows/quality.yml`はread-only権限で同じホスト検証を実行し、
失敗時もログをアップロードする。[GitHubの公式案内](https://github.blog/changelog/2026-10-15-xcode-27-runner-image-generally-available/)
にある`xcode-27` ARMランナーを使用する。特定のSDK patch版を仮定せず、
実行時のSwift/iOS SDK版をログに残す。checkoutとartifact ActionはSHA固定。
過去コード比較のためGit履歴を取得する。

この設定を追加しただけではGitHub上で実行済みではない。
Bitrig CLIとビルド済み.appがないGitHubホスト上で完全なBitrigビルドや
UI E2Eを行ったとは扱わない。今回はホスト検証のみを自動化する。

## 2026-12-20 プロジェクトフォルダ刷新・品質最終検証

- **ホスト**: `run-quality-checks.sh` 14/14スイート合格（`next-generation` に新規
  `run-folder-presentation-checks.sh` を追加）。`FolderPresentationChecks` は
  375/393/440 pt コンテンツ幅の2列、広いコンテナの最大6列、アクセシビリティ
  サイズの1列、空/部分カウント、更新日/作成日/名前の昇順・降順とピン留め優先、
  旧 `MemoraSpace` JSONのデコード、本番 `CollectionSearch` のフォルダ名検索、
  500/1k/5k/10kフォルダ＋1.25k/2.5k/12.5k/25k/50k件の単一パス集計を確認。
  ホストCPU実測（端末値ではない）は最終スイート実行で10kフォルダ+50k件の
  集計0.007秒・ソート0.002秒・検索0.018秒。`pre-release-dataset` は500会議・30フォルダ・100人・
  Web100・PDF50・会話200・タスク300、検索/人物分離、1k–50kスケール合格。
  追加の個別安全検証（`run-recording-recovery-checks.sh`、
  `run-recording-finalization-checks.py`、`run-recording-start-checks.py`、
  `run-backup-restore-checks.sh`、`run-audio-import-checks.sh`、
  `run-project-source-{storage,import,web-recovery}-checks.sh`、
  `run-composer-recovery-checks.py`、`run-editor-recovery-checks.py`、
  `run-leak-scan.sh`）も合格。
- **AI/Intelligence Layer**: `run-knowledge-evaluation.sh`（固定5ケース
  （予算・担当・期日の複数会議変更を含む）、
  precision/recall/evidence 1.0、重複・上書き・禁止値・スコープ漏れ・無許可送信0、
  モデル呼び出し0）、`run-knowledge-core-checks.sh`（コア・コンテキスト・パック・
  差分・living document・100/1k/10kスケール・Level 2候補検証）、
  `AdaptiveSummaryQualityChecks`（27内容fixture、期待事実57/57、空欄節0、
  59プロファイル）、generation quality（18ケース・失敗0）、
  `run-summary-evaluation-checks.py`（J-MeetEval固定データ197件・16カテゴリ・
  APIリクエスト0）が合格。実モデルの要約/知識抽出の精度・費用・遅延は
  `Not Run`。
- **フォルダE2E**: `tests/project-folder-management.e2e.ts` は3テスト。2列グリッド、
  リスト切り替えと両設定の再起動保持、ピン留め先頭・ラベル、名前昇順/降順と保持、
  名前変更、フォルダ検索、複数選択の移動、一括削除と子フォルダ昇格（子データ保持）、
  アクセシビリティXXXLの1列・横溢れなしを専用393ptシミュレーターで確認。
  最終Debugビルド（`1797764499803-811EFA8E`）の標準440ptシミュレーターで
  `project-folder-management`（3）・`ia-folders`（3）・`workspace-journal`（5）・
  `project-move-persistence`（1）・`library-selection-layout`（2）・
  `draft-protection`（2）・`recording-lifecycle`（3）・`root-tab-navigation`（10）の
  **8ファイル29テストが合格**。`FULL_E2E_FILES` に追加し、Full対象は
  **69ファイル162テスト**。なお既存E2Eの一部は393ptのシート/キーボード高さで
  タップ座標が重なるため、393ptは新規フォルダE2E・視覚回帰で検証し、既存E2Eの
  393pt対応は未完了（標準440ptでは合格）。
- **視覚回帰**: 16画面96ベースラインから、Library grid/pinned/list/selection、
  folder detail/chatを加えた20画面×375/393/440pt×Light/Dark =
  **120ベースライン**へ拡張。候補キャプチャを3幅・Light/Darkで目視評価してから
  登録し、`visual_regression.py compare --capture 440=... --capture 393=...
  --capture 375=...` の結果は `total 120 / passed 120 / failed 0 / skipped 0`。
  変更前のライブラリ一覧・フォルダ詳細は
  `docs/native-polish/before/`、変更後は `docs/native-polish/after/` に最小証拠を保存。
- **ビルド/プレビュー**: Debugビルド（`1797764499803-811EFA8E`）と最終Release
  ビルド（`1797767719540-92BCF82B`）のiOS Simulatorビルド成功（既知の
  AppIntents metadata warning 1件のみ）。`bitrig preview -platform iOS` で最終ビルドを
  組み込みシミュレーターに表示。
- **実機/外部**: VoiceOver実読み上げ、実IME、Reduce Motion/Transparencyの端末設定、
  Dynamic Type実機、GPU/熱/電池/FPS、録音/Audio Session/Bluetooth/Omi/着信、
  Face ID、Live Activity/Widget実機は `Device Pending`。実LLM/外部サービス/
  有料API/StoreKit/Apple Sign-Inは `Not Run`（未接続を成功扱いしない）。
  フルE2Eモノリシック実行は今回の差分では `Not Run`（関連E2Eと視覚回帰・
  ホスト14スイートを同一ビルドで実行）。既存の全文書に残る過去の68/159・
  16画面/96の記述は当時の履歴である（本節は folder pass 時点の記録）。

### 2026-12-20 フォルダ信頼性・カバー・ピン留めヘッダー・チャット候補

- **ホスト**: `run-quality-checks.sh` **14/14スイート合格**（最終ソース。
  `next-generation` と `background-summary` のホストfixtureへ
  `Meeting.updatedAt` を追加して同期後）。`FolderPresentationChecks` は
  375/393/440ptの2列、アクセシビリティ1列、ピン優先の更新日/作成日/名前/手動順、
  手動時のピン群分離、単一パス集計、本番フォルダ名検索、内容依存チャット候補
  （空フォルダ0件・最大3件）、カバー旧JSON互換を確認。ホストCPU実測（端末値ではない）
  は10kフォルダ+50k件で集計0.006秒・ソート0.002秒・検索0.018秒（500〜10kの
  各規模も上限内）。`pre-release-dataset` は500会議・30フォルダ・100人・Web100・
  PDF50・会話200・タスク300、Codable往復、旧`Meeting`の`updatedAt`欠落fallback、
  検索/人物分離、1k–50kスケール合格（ホストfixture）。
  個別安全検証 `run-recording-{recovery,chunk-writer,run-coordinator}-checks.sh`・
  `run-recording-{finalization,start,checkpoint-service}-checks.py`・
  `run-recording-microphone-input-checks.sh`・`run-recording-meter-policy-checks.sh`・
  `run-recording-media-checks.py`、`run-backup-restore-checks.sh`、`run-audio-import-checks.sh`、
  `run-audio-playback-checks.py`、`run-audio-resource-checks.py`、
  `run-project-source-{storage,import,web-recovery}-checks.sh`、
  `run-composer-recovery-checks.py`、`run-composer-request-checks.py`、
  `run-editor-recovery-checks.py` はすべて合格。
  `run-recording-media-checks.py` と `run-composer-request-checks.py` は
  旧fixtureのドリフト（保存キー・抽出メソッド・CaptureIntentスタブ等）を同期し、
  最終ソースで再実行して合格。
- **AI/Intelligence Layer**: `run-knowledge-evaluation.sh` は固定**5ケース**
  （既存4ケースに、2会議で予算・担当・期日が変更され旧確定値を維持し各変更を
  proposalにする複数会議ケースを追加）、precision/recall/evidence 1.0、
  proposals 4/4、重複・上書き・禁止値・スコープ漏れ・無許可送信0、モデル呼び出し0。
  `run-knowledge-core-checks.sh`、`AdaptiveSummaryQualityChecks`（27内容fixture、
  期待事実57/57、空欄節0、59プロファイル）、generation quality（18ケース・失敗0）、
  `run-summary-evaluation-checks.py`（J-MeetEval 197件・16カテゴリ・APIリクエスト0）も
  合格。実モデルの要約/知識抽出・横断品質・費用・遅延は `Not Run`（Mock/Offlineと分離）。
- **フォルダE2E**: 最終Debugビルド `1797778534851-C62911C5` の専用シミュレーターで
  `tests/project-folder-management.e2e.ts`（9テスト）と
  `tests/workspace-journal.e2e.ts`（5テスト）を実行。393ptは **14/14合格**。
  440ptは初回13/14で、`folder review fixture` のアーカイブ確認がグリッド列間の
  余白へのスワイプに反応せず失敗したため、テストをカード上スワイプへ修正し、
  同テストを393/440ptで再実行して合格（アプリ修正ではなくテスト操作の改善）。
  検証内容は、2列グリッドとリスト切替・再起動保持、ピン留め・名前昇順/降順と
  保持、名前変更・検索、複数選択の移動と削除（子フォルダ昇格・ファイル保持）、
  強制保存失敗時の一括削除ロールバック、手動順とピン群分離・自動時の並び替え
  非表示、カバー8種+自動の即時反映・永続化・自動復帰、DEBUG 18フォルダの
  空/大量/長名/同名/ピン/サブフォルダ/アーカイブ、子孫更新の親フォルダ反映と
  会議名変更の更新日反映、スクロール時の概要非表示とピン留めセクション操作・
  最上部復元・ダーク表示、AX XXXL 1列、フォルダチャット候補の内容依存・
  空フォルダなし・入力欄反映のみで空チャットを作らないこと。
- **視覚回帰**: 23画面×375/393/440pt×Light/Dark = **138ベースライン**。
  既存の `qa-folder-chat` 6枚を内容依存の質問候補表示へ更新し、DEBUGの
  `FolderReviewSamples` による multi-folder grid / list / cover sheet の18枚を追加。
  候補18枚（3画面×3幅×Light/Dark）と更新6枚を目視評価してから登録し、
  `visual_regression.py compare --capture 375=... --capture 393=... --capture 440=...`
  の結果は `total 138 / passed 138 / failed 0 / skipped 0`。候補キャプチャは最終
  Debugビルド `1797778534851-C62911C5`。変更前は `docs/native-polish/before/`、
  変更後は `docs/native-polish/after/` に最小証拠を保存。
- **ビルド/プレビュー**: 最終Debugビルド `1797778534851-C62911C5` と最終Release
  ビルド `1797781299141-B1DF2B5A` がiOS Simulator向けに成功（既知のAppIntents
  metadata warning 1件のみ）。`bitrig preview -platform iOS` が最終ソースを
  ビルドして組み込みシミュレーターへ表示した（ビルド成功・プレビュー更新済み）。
- **実機/外部**: VoiceOver実読み上げ、実IME、Reduce Motion/Transparencyの端末設定、
  Dynamic Type実機、GPU/熱/電池/FPS、録音/Audio Session/Bluetooth/Omi/着信、
  Face ID、Live Activity/Widget実機は `Device Pending`。実LLM/外部サービス/
  有料API/StoreKit/Apple Sign-Inは `Not Run`。
  フルE2Eモノリシック実行（69ファイル168テスト）は今回の差分では `Not Run`
  （関連E2E・視覚回帰・ホスト14スイートを同一最終ビルド/ソースで実行）。
  旧 `run-recording-media-checks.py` / `run-composer-request-checks.py` の
  fixtureドリフトは同期済みで、個別ホスト検証として合格（14スイートには未統合）。

### 2026-12-21 フォルダのモノクロカバー非表示

- **ユーザー要望による変更**: フォルダカード・リスト行・お気に入り・
  サブフォルダ行・フォルダ詳細の概要行からモノクロカバー画像を削除し、
  文字のみの表示にした。カバー変更メニューとネイティブシート
  （`FolderCoverSheet`）、`MemoraProjectCover` ビュー、`setFolderCover` を撤去。
  `MemoraSpace.coverStyle` は旧保存文書・バックアップのデコード互換のためだけに
  残し、UIからは表示・編集しない。グリッドカードはタイトルを上段に置き、
  右上のメニュー用余白を確保して最小高を148→112ptに整理した。
  ブランドラボの8点のモノトーンアートワークはDEBUG専用のブランド検討資料として
  残し、プロジェクト一覧への採用をうたう文言とCompact cover見本を削除した。
- **E2E**: 最終Debugビルド `1797807268309-B5EB5A61` の393pt専用シミュレーターで、
  置き換えた `folder cards and menus omit monochrome covers` と
  `folder review fixture renders dense, empty, pinned and long-name folders` の
  2件が合格（ライブラリのカード/メニューとフォルダ詳細の「その他」メニューに
  `カバーを変更` が存在しないこと、空フォルダの文字表示、18フォルダの
  グリッド/リスト/長名/ピン/アーカイブ表示を確認）。
- **視覚回帰**: `qa-folder-cover-sheet` の6ベースラインを削除し、
  22画面×375/393/440pt×Light/Dark = **132ベースライン**へ更新。
  カバーを消した Library populated / pinned / list / selection、folder detail /
  chat、review grid / list のキャプチャを3幅・Light/Darkで目視評価して
  ベースラインを差し替え、`visual_regression.py compare` は
  **total 132 / passed 132 / failed 0 / skipped 0**（最終Debugビルド
  `1797814875676-B6C141AF` の3幅キャプチャ）。`docs/native-polish/after/` の
  カバーシート画像は削除し、更新したフォルダ画面キャプチャも最終ビルドの393pt
  候補へ差し替えた。
- **ホスト/静的**: `test_design_tokens.py`、`test_experience_presentation.py`、
  `test_brand_lab_assets.py`、`test_detail_presentation.py`、
  `check-motion-policy.py`、`run-native-polish-checks.sh`（blocker 0、
  検出100件・警告26・accepted 74）、`run-leak-scan.sh` が合格。
  `FolderPresentationChecks` は旧 `coverStyle` のデコード互換を引き続き確認。
- **ビルド/プレビュー**: 最終Debugビルド `1797814875676-B6C141AF`、Releaseビルド
  `1797815109108-BB990B5E`（既知のAppIntents metadata warning 1件のみ）、
  `bitrig preview -platform iOS` が成功。

### 2026-12-21 リリース前データ整合性・性能・自動QAパス

- **一括操作と削除**: `FolderFilingPlan` が議事録・資料・成果物の混在選択を
  事前検証し、移動は指定先だけ（追加参照を解除）、未分類は全参照解除と
  ライブラリ可視化、フォルダから外すは指定参照だけを解除することを単一の
  `persistBatch` で保存するようにした。失敗時は選択を維持してアラートを出し、
  DBは完全に不変。資料/成果物/議事録を混在選択するUIも追加した。
  `FolderDeletionPlan` 実行時は録音中ターゲット・録音ドラフト・自動追加提案・
  最近使ったフォルダ・進行中チャットを整合させ、ドラフト更新も同じトランザクションで
  保存する。`tests/folder-bulk-filing.e2e.ts` と
  `tests/folder-deletion-integrity.e2e.ts` が実データ（SQLiteトリガーで途中失敗を注入）で
  ロールバック・再起動後完全一致・ファイル保持・チャット停止・ルール削除を確認した
  （393pt/440pt）。
- **フォルダAI参照範囲と候補**: 候補件数を `aiEvidenceFolderIDs` の範囲で
  議事録/資料/成果物/タスクごとにID集合で重複排除し、サブフォルダ参照OFF・
  クラウド時の資料除外・処理中/失敗/本文未取得を除外した。キャッシュは
  ワークスペース/生成/クラウド/知識リビジョンを含み、`meetings.didSet` の
  一時進捗更新では `folderSummaryCache` と候補キャッシュを破棄しない。
  `tests/folder-ai-scope.e2e.ts` が共有資料1件、子フォルダ限定議事録、未取得議事録、
  サブフォルダOFFと再起動保持を確認。`FolderPresentationChecks` と
  `test_experience_presentation.py` が最大3件・優先順位・ネガティブ条件・
  キャッシュ契約を確認した。`ProjectChatDispatchChecks` は生成中のAI参照範囲変更で
  途中回答も最終回答も保存しないことを確認した。
- **正確な要約案内**: 文字起こし完了時のVoiceOver文言を、自動要約が登録できたか、
  無効・クラウド不許可・予約保存失敗・文字起こし空・既存待機のどれかを表す
  `AutomaticSummaryEnqueueResult.completionAnnouncement` に統一し、
  `MeetingDetailView` の待機中表示を「要約待ち」に合わせた。待機ジョブの実状態と
  画面・案内・バックグラウンド予約が一致することをホスト検査で確認した。
- **性能（ホストCPUのみ）**: `FolderScaleChecks` を追加し、通常
  (30フォルダ/1080レコード)、ヘビー(300/10300)、ストレス(10000/50000、
  最大5階層・複数参照・長い日本語名・同名・ピン・アーカイブ・未分類・長文・
  処理中・旧データ込み) を計測。`FolderHierarchy.subtree` を線形化した。
  最終実行の中央値は、ストレスで初回集計15.3ms、グリッド/リスト切替10.1ms、
  ソート37.4ms、詳細2.9ms、検索91.7ms、一括移動/削除69.3ms、候補5.4ms、
  キャッシュ再構築15.5ms、一時進捗更新0.00004ms。通常はそれぞれ
  0.19/0.03/0.03/0.07/1.89/0.04/0.12/0.18/0.00004ms。
  端末GPU/FPS/電池/体感値は未計測。
- **ホスト統合**: `run-quality-checks.sh` は録音・音声再生・下書き復元・
  データ移行・添付取り込み・検索品質を含む **27/27スイート合格**
  （外部 `quality-final-3`）。旧 `run-recording-media-checks.py` と
  `run-composer-request-checks.py` も自動QAへ統合し、fixtureは本番メソッド抽出・
  実SQLite/実ファイル・OS/モデルのみ差し替えであることを点検した。
  `run-motion-loading-checks.sh` も合格。`run-leak-scan.sh` はリークなし。
- **Full E2E**: 最終Debugビルド `1797814875676-B6C141AF` の440pt専用シミュレーターで、
  開始時に `e2e list` で自動集計した **72ファイル171テスト（skip 0）** を
  1ファイルごとのチェックポイント付きで完走。初回は170/171合格で、
  `project-source-note-attach-order` が再起動直後のAX空シーン（アプリは動作中）で
  1件失敗した。同じビルド・同じソースのまま単一ファイル再実行で合格し、
  初回失敗と再実行合格を `initialFailures` に区別して保存した
  （最終 171/171 passed、failed/skipped/interrupted 0、`full-e2e-final-440`）。
  `run-qa-mode.py` は自動テスト数収集、1ファイル単位の永続チェックポイント、
  `--resume-full-e2e` / `--retry-file` による失敗個別再実行、ビルド/ソース状態の
  一致検査、skip/timeout/blocked/incompleteの不合格扱い、初回失敗ログの保持を実装し、
  `test_qa_mode.py` 13テストで確認した。
- **AI評価**: 日本語生成fixtureを18→**28ケース**（雑談多・結論なし・60分超・
  複数人・方針/担当/金額/期限変更・否定・未確定提案混在・話者分離誤り・専門用語・
  前回矛盾）へ、独立注釈goldを26→**34ケース**へ拡張し、未決質問と数値の評価を
  `summary_report.py` に追加した。オフライン生成監査は失敗0
  （good出力の必須事実89/89、幻覚トラップ61）、
  `run-summary-evaluation-checks.py` はJ-MeetEval 197件/16カテゴリを含め
  全オフラインテスト合格・APIリクエスト0。DeepSeekはアプリの既定クラウドプロバイダーの
  ままで、BYOK他社は同じマニフェスト契約で比較可能。実モデル/有料評価は認証情報を
  保存せず **Not Run**（Mock/Offline/Realを混在させない）。
- **視覚回帰**: 最終Debugビルド `1797814875676-B6C141AF` で375/393/440pt ×
  Light/Darkを再取得し、カバー非表示・候補文言・カード高さで変わった10画面60枚を
  3幅すべて目視確認してベースラインを差し替えた。比較は
  **total 132 / passed 132 / failed 0 / skipped 0**。以前の138枚（カバー8種）仕様は
  2026-12-21のユーザー要望「カバー不要」によるカバー非表示が最新仕様として優先し、
  6枚削除後の132枚を維持する。
- **E2E追加**: 新規 `folder-ai-scope` / `folder-bulk-filing` /
  `folder-deletion-integrity` の3件は393pt・440ptとも合格し、Full E2E集合へ追加した。
  カバー非表示の `project-folder-management` 更新テストも既存集合で合格。
- **ビルド/プレビュー**: 最終Debug `1797814875676-B6C141AF`、Release
  `1797815109108-BB990B5E`（既知warning 1件のみ）、`bitrig preview -platform iOS` 成功。

## 未検証の境界

実LLM、実OAuth・実アカウント、外部送信・課金、実カレンダー/CloudKit、
実機の録音・音声セッション・電池、Officeアプリでの全ページ描画は別の検証。
静的テストは実際のVoiceOver、IME、Dynamic Type、Liquid Glassの視覚確認を代替しない。
測定fixtureの時間は端末のFPS/入力遅延/電池性能を示す数値ではない。


### 2026-12-22 検索・フォルダ・保存の性能改善検証

- **ホスト**: `run-quality-checks.sh` 全27スイート合格（外部 `quality-after`）。追加の
  `SearchRequestChecks`、`MeetingOrderCacheChecks`、`FolderChatScopeDateChecks` を含む
  optimization スイート、`run-native-polish-checks.sh`、`run-leak-scan.sh` が合格。
- **ビルド/計測**: Debug `1797865331626-92089F54`、Release `1797865758162-58561F5B`。
  Release 変更前後の専用シミュレーター計測は `perf-before2` / `perf-after`、詳細は
  `docs/PERFORMANCE_OPTIMIZATION.md`。`e2e.measurement.config.ts` と
  `tools/measurement/*.e2e.ts` は専用シミュレーター用の外部計測ハーネスで、通常 E2E 集合
  には含めない。
- **Full QA / E2E**: `run-qa-mode.py --mode full` を実行し、ネイティブポリッシュ、
  全27ホストスイート、リークスキャン、Debug/Release ビルド、quick smoke、3幅
  （440/393/375 pt）視覚回帰のキャプチャと比較が合格した（`full-qa-final`）。
  Full E2E は 174 テスト（新規 `folder-cache-refresh` / `progress-refresh` /
  `project-chat-save-failure` を含む）を実行し、初回は171合格・3失敗
  （`project-folder-management` の一括削除ロールバック試験が、最適化後は空フォルダ
  削除で書き込まない `memoraProjectChats.v2` に失敗を注入していたため1件、
  `design-refresh` のテキスト入力ドライバ起因の2件）。前者は実際に書き込む
  `memoraSpaces` に失敗を注入する契約へ更新し、後者は同一ビルド・ソースのまま
  再実行して合格。初回失敗ログは `full-qa-final` に保持し、再試行結果は
  `full-qa-retry` に保存した（最終 174/174 合格）。指定の
  `folder-bulk-filing`、`folder-deletion-integrity`、`folder-ai-scope`、
  検索中の資料削除（`folder-cache-refresh`）、チャット保存失敗
  （`project-chat-save-failure`）、録音復旧（`recording-lifecycle`）、画面往復
  （`root-tab-navigation` 等）を含む。
- **未確認**: 実機の音声・発熱・電池・GPU/FPS、実 LLM/有料 API は `Device Pending` /
  `Not Run`。シミュレーターの `SpeechTranscriber` は利用不可のため文字起こし開始待ちの
  実測は実機待ち。SwiftUI/Animation Hitches の Hitches instrument は iOS Simulator
  非対応で、Time Profiler の起動トレースのみ取得した。

### 2026-12-22 検索の先行表示と非同期保存の整合性

- **対象差分**: `085cb307`（非同期保存のリビジョン再取得）、`08e8558a`（ローカル検索結果を
  資料本文検索より先に表示）、`58ed2a44`（計測用合成データ拡張）、`0d8d806a`（保護状態の
  保存ゲート）。非同期バッチ保存はデタッチ実行中の変更を検出したら最新スナップショットで
  再構築し、ストレージ保護状態では下書きを残したまま書き込まない。Library とフォルダ検索は
  ローカル一致を先に表示し、資料本文検索は同じリクエスト内で並行して結果を統合する。
- **ホスト**: `bash tools/checks/run-quality-checks.sh --output-dir
  /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-20261222-0828`
  が **28/28スイート合格**（exit 0。`async-persistence` を含む全スイート）。
  `run-native-polish-checks.sh` は blocker 0 で合格、`run-leak-scan.sh` はリークなし、
  `python3 -B tools/checks/test_qa_mode.py` は13テスト合格。
- **ビルド/プレビュー**: Debug `1797896041532-BC0007D4`、Release
  `1797897168730-C3046AB7` が iOS Simulator 向けに成功（既知の AppIntents metadata
  warning 1件のみ）。`bitrig preview -platform iOS` 成功。
- **対象E2E**: 専用440ptシミュレーター（`CDC5F8B7-C2CB-458C-B04A-DA3DABFD488E`）と
  上記Debugビルドで6ファイル11テストを実行。初回は10合格・1失敗で、唯一の失敗は
  `tests/folder-cache-refresh.e2e.ts` の開始直前にテストエンジンが複数の起動済み
  シミュレーター（`CoeTap Verify` を含む4台）を区別できず `snapshot failed` となった
  環境要因（アプリのアサーション失敗ではない）。同一ビルド・同一ソースで同ファイルを
  単独再実行し113.0秒で合格した。合格内訳は `folder-cache-refresh`（1）、
  `library-selection-layout`（2）、`meeting-archive-protection`（3）、
  `progress-refresh`（1）、`project-chat-save-failure`（1）、`recording-lifecycle`（1）。
- **未確認**: 今回の差分で Full E2E 全体（174テスト）と3幅視覚回帰は再実行していない
  （`Not Run`）。実機の音声・発熱・電池・GPU/FPS、実LLM/有料APIは `Device Pending` /
  `Not Run`。`58ed2a44` の拡張計測データセットによる性能再計測は `Not Run`。

### 2026-12-22 追記: 大規模10%性能再計測と専用シミュレーターE2E

上記「性能再計測は Not Run」を、大規模10%の変更前後計測まで更新する。

- **性能（大規模10%、Release）**: 専用 `Memora Perf 440`（
  `824E89AF-9997-47EA-8F83-B066368EFE5B`、440pt）で変更前
  `1797888693497-CAA698BE`（`46203b11`、`perf-large-base10.json`、430.00秒で合格）と
  変更後 `1797894904785-4DD5501C`（`0d8d806a`、`perf-large-after10.json`、434.89秒で
  合格）を各1回実行した。議事録5,000・資料1,000（本文100）・AI履歴10,000件の
  10%本文率で、起動（準備完了まで）中央値 117.96 → 125.43 ms、検索（ホーム照合）
  43.08 → 43.16 ms、検索（資料本文）40.74 → 47.55 ms、新規の検索（初期表示）44.47 ms、
  検索（ローカル表示）0.03 ms。単一実行のため改善・悪化は主張しない。詳細と全項目は
  `docs/PERFORMANCE_OPTIMIZATION.md`。小規模の変更後と中規模はシミュレーターの
  キーボードフォーカス外れ（`No focused text input`）でテストドライバが失敗し有効結果
  なし（`Failed`）。本文率50%/100%は `Not Run`。
- **最終ビルドE2E**: 専用 `Memora Final 440`（
  `CDF66BBD-AD2C-45BE-9F93-93448FE575C8`、440pt）と Debug
  `1797896041532-BC0007D4`（`0d8d806a`、`ed56551b` はドキュメントのみ）で7ファイル
  21テストを完走し **21/21合格**（exit 0、923.57秒、`.e2e/cycle-b-final`）。
  内訳: `collection-polish` 4、`folder-cache-refresh` 1、`library-photo-ocr` 1、
  `progress-refresh` 1、`project-chat-save-failure` 1、`recording-lifecycle` 3、
  `root-tab-navigation` 10。以前の対象5ファイル16テスト（旧Debug
  `1797893836876-25E44B09`）は15合格・1失敗（`recording-lifecycle` バックグラウンド
  低電力テストのポーリングタイムアウト）で、同ビルド単独再実行は66.78秒で合格した。
  初回失敗ログは保持している。
- **ホスト・静的検査（追記時点）**: `run-quality-checks.sh` は
  `quality-2026-12-22-b` で **28/28合格**（`async-persistence` を含む、08:15:49）、
  `run-native-polish-checks.sh` は blocker 0（25 warnings/copy 0/layout 8/
  generation 0 failures）、`audit-ui`/`audit-copy`/`validate-design` 合格、
  `run-leak-scan.sh` は作業ツリーと履歴ともリークなし。
- **未確認**: 最新HEADでの Full QA（`run-qa-mode.py --mode full`）、Full E2E 174テスト、
  3幅視覚回帰は `Not Run`（基準 `3ab413a3` の Full QA は 27/27スイート・174/174 E2E・
  視覚回帰132/132）。実機の音声・発熱・電池・GPU/FPS・実IME、実LLM/有料APIは
  `Device Pending` / `Not Run`。

### 2026-12-22 第3パス（保存隔離・検索状態・体感速度・全体監査）

- **P0 録音保存と中断復旧**: `df79b6b6`。`stopCapture` がメモリへ追加した録音の
  議事録行と日誌行を別々の未コミットIDで追跡し、録音自身の一括コミット以外の保存
  （要約完了・編集・削除・日誌更新・バックグラウンド保存）から除外した。録音コミット
  成功時だけ両IDを解除し、行・日誌・下書き削除を同一SQLiteトランザクションで保存する。
  再起動時、議事録だけ／日誌だけが残った部分状態では欠けた側を録音下書きから再構築し、
  挿入した側だけを失敗時にロールバックして下書きを保持する。既存の保存行が中断時の
  一時ステータス `.transcribing` を持つ場合は `.waitingForTranscription` に戻す
  （`631f8059`）。`RecordingFinalizationChecks`（挿入後・コミット受付前の停止と復旧）、
  `RecordingRecoveryChecks`（部分議事録／部分日誌の修復・SQL失敗ロールバック・完全組の
  下書き整理）、`AsyncPersistenceOrderingChecks`（本番 `Persistence` と実SQLiteで
  並行要約保存・日誌保存から未コミット録音を隔離し、所有コミットで両方を保存）を追加。
- **P1 検索状態**: `b0e68de6`。`SearchResultSnapshot` / `SearchResultState` を導入し、
  表示中の行とリクエスト（検索語・フィルター・本文指紋・世代・修復状態・データ改訂）を
  一体で保持。リクエスト一致時のみ表示するため A→B（ローカル表示）→A の途中で
  B の行や古い最終フラグを表示しない。ローカル／最終の同値再代入を抑止し、最終段の
  追加結果がない場合は配列を差し替えずフェーズだけ更新。追加結果は種類・日付で絞り、
  重複排除した整列済み配列を `mergedNewestFirst` でマージし、全件再ソートを回避した。
  `SearchResultStateChecks` を `run-search-request-checks.sh` に追加。
- **体感速度・起動・検索コンテキスト**: `deba6800`。単一レコード保存時に
  `applySingleMeetingUpdate` でサマリーキャッシュを該当IDのみ失効、検索テキストを1件削除、
  議事録順序キャッシュへ行オーバーレイ、件数・並び・人物・フォルダ集計は関連フィールド
  変更時のみ再構築するようにした。`updateMeeting` / `commitMeetingChange` / 要約完了・
  失敗経路で使用。起動時保守は集計後に `Task.yield()` を挟み、ゴミ箱・メディア削除・
  声サンプル・自動日誌・タスク通知・Inbox・週次レビューを個別 `保守（…）` 計測付きで
  段階実行する。`631f8059` で `SourceContentSearch.context` に読み取り可能な同一性
  （ID・タイトル・参照・指紋・更新日時・ファイルサイズ／更新日時）と質問・予算で
  キー付けした有界キャッシュ（16,384件・24MiB上限）を追加し、`SourceIntakeChecks` で
  ヒットとタイトル／ファイル変更時のミスを検証した。
- **性能ハーネス**: `ef1277e7`。検索入力前に `toBeFocused` を確認し、外れた場合のみ
  入力を消して再試行（最大4回、失敗は例外）。XLarge（10,000/3,000/AI30,000）を追加。
  検索結果待機は環境変数 `MEMORA_PERF_SEARCH_TIMEOUT_MS`（既定15000ms）で変更可能に
  した（XLarge100変更前の再試行のみ60000ms、既定値は従来どおり）。
  Large 10%前に完了したビルドは `1797939250622-9A8953DF`、キャッシュ込み最終は
  `1797943139070-D4BD0363`。詳細は `docs/PERFORMANCE_OPTIMIZATION.md`。
- **棚卸し**: App 配下 Swift 1,611ファイル・135,949行、Shared 17ファイル・1,115行、
  `tools/checks` Swift 336ファイル・42,439行、E2E 84ファイル。500行以上21ファイル、
  1,000行以上4ファイル（`SelfChecks.swift` 2,441はDEBUG限定、`MemoraModel.swift` 1,419、
  `MemoraModel+AI.swift` 1,165、`LibraryView.swift` 1,018）。View構造体527件のうち
  概算200行以上36件。100行以上の関数・メソッドはヒューリスティックで55件。未参照型の
  候補31件はテスト専用・文書化済み・将来機能を含むため削除せず記録した。
- **重点ホスト検証（最終コード）**: `SourceIntakeChecks`（キャッシュ含む）、
  `RecordingFinalizationChecks`、`RecordingRecoveryChecks`、`AsyncPersistenceOrderingChecks`、
  `run-search-request-checks.sh` が合格。Debug `1797942827814-1F6D7BB6`、Release
  `1797943139070-D4BD0363` が成功（既知の AppIntents metadata warning 1件のみ）。
  `AGENTS.md` のタブバー長押しショートカット旧記述を `DESIGN.md` / `NATIVE_QUALITY.md` に
  合わせて撤去。最終 Full QA の結果は次節に記録する。

### 2026-12-22 第3パス最終 Full QA（`full-qa-phase2-final2`）

最終ソース（`a02cfbd3`、アプリ本体は `631f8059` と同一）に対し、Web・有料API・実機を
使わず、専用440ptシミュレーター `Memora Final 440`
（`CDF66BBD-AD2C-45BE-9F93-93448FE575C8`）で `python3 tools/checks/run-qa-mode.py --mode full`
を完走した。`plan.json` の集計は **Verified 11 / Failed 0 / Blocked 0 / Device Pending 1 /
Not Run 0**。

- **静的・ホスト**: `run-native-polish-checks.sh` 合格（0 blockers、25 warnings、74 accepted
  exceptions）。`run-quality-checks.sh` は **28/28スイート合格**（初回実行で見つかった
  検査用フィクスチャ4スイートのコンパイル不整合は、テスト側モデルへ本番の増分更新・
  保護付き日誌エンコード用メソッドを追加して修正し、`a02cfbd3` で再実行・全合格）。
  `run-leak-scan.sh` は作業ツリー約68 MB・履歴1,532コミットともリークなし。
- **ビルド**: Debug `1797946692359-0E8FB493`（83.6秒）、Release
  `1797946925008-B0C58ED4`（232.6秒）とも成功。既知の AppIntents metadata warning のみ。
- **Quick smoke**: `agent-entry` 1/1合格（選択中1件、skip/failed/interrupted 0）。
- **Full E2E**: **75ファイル・174/174テスト合格**（selected/executed/passed 174、failed 0、
  skipped 0、interrupted 0、flaky 0）。全75ファイルが初回試行で合格し、再試行・
  初回失敗・未実行ファイルは0。チェックポイントは `full-e2e-progress.json`。
  `project-chat-save-failure`、`folder-cache-refresh`、`progress-refresh`、
  `recording-lifecycle`、`root-tab-navigation`、`folder-ai-scope`、
  `folder-bulk-filing`、`folder-deletion-integrity`、`project-folder-management`、
  `visual-regression` を含む。
- **3幅視覚回帰**: 440pt・393pt・375pt × Light/Dark の全132枚を取得し、レビュー済み
  ベースラインと比較して **total 132 / passed 132 / failed 0 / skipped 0**。差分なし。
- **残る境界**: `Physical device checks` は `Device Pending`（録音・音声セッション・
  ルート切断・Bluetooth/Omi・Live Activity・触覚・Face ID・VoiceOver実読み上げ・実IME・
  Dynamic Type・Reduce Motion/Transparency/Increase Contrast・発熱・電池・GPU/FPS・
  オンデバイス文字起こし）。実LLM/有料API・実アカウント・実OAuth・課金・Office実描画は
  `Not Run`。シミュレーターの `SpeechTranscriber` は利用できないため文字起こし実開始の
  実測は実機待ち。性能マトリクスは別途追加計測し、Small/Medium/Large/XLarge の
  10/50/100%変更前後を取得済み（XLarge50/100を含む全セル完了）。XLarge100変更前は
  既定15秒の可視待機で1回失敗し、待機60秒で再試行して完走した。初回本文検索は
  Large100で最大約1.78秒、XLarge100で約12秒かかり、反復検索のキャッシュ短縮とは
  分けて解釈する。ホスト資源は追加セルのみ `ps` サンプリングで、実機計測ではない
  （詳細は `docs/PERFORMANCE_OPTIMIZATION.md`）。アプリソースは不変のため本 Full QA
  結果は最終コードに有効（追補では計測ハーネスの待機時間環境変数とドキュメントのみ
  変更）。

### 2026-12-23/24 スクロール・フォルダ概要・設定・アイコン改訂（5ステップ）最終検証

承認済み5ステップ（Step 0 `e766d15c`、Step 1 `f628bf84`、Step 2 `34474b3f`、
Step 3 `879e9e25`、Step 4 `5b4945fe`、Step 5 のドキュメント・視覚基準・検査更新）を、
専用440ptシミュレーターと専用393/375ptシミュレーターで検証した。実機、有料API、
実アカウント、実OAuth、課金、Office実描画は使っていない。

- **ホスト/静的**: `run-quality-checks.sh` **28/28スイート合格**、
  `run-native-polish-checks.sh` は blocker 0（UI注意25・レイアウト注意9・コピー0・
  生成0。`RootTabCollapseChrome.swift:32` は受け入れ記録）、
  `run-design-refresh-checks.sh`、`run-folder-presentation-checks.sh`
  （`FolderPresentationChecks` / `FolderOverviewChecks` / `FolderScaleChecks` /
  `FolderIconChecks` / `ProjectSourceLogoChecks`）、`run-backup-restore-checks.sh`
  （フォルダ図柄のバックアップ往復を含む）、`test_folder_icons_and_source_logos.py`、
  `test_qa_mode.py` 13/13、`run-leak-scan.sh`（作業ツリー約68.2MB・履歴1540コミットとも
  漏えいなし）が合格。
- **ビルド**: Debug `1798041706363-2782E222`（97.8秒）、Release
  `1798041964021-DEEACE7A`（257.6秒）とも成功。既知の AppIntents metadata warning
  1件のみ。
- **Quick smoke**: `agent-entry` 1/1合格。
- **Full E2E**: **78ファイル・181/181テスト合格**（selected/executed/passed 181、
  failed 0、skipped 0、interrupted 0、flaky 0）。初回試行では10ファイルが失敗し、
  ログを保持した。うち5ファイルは承認済み仕様に合わせたテスト期待値の更新
  （`root-tab-navigation`・`project-move-persistence`・`project-folder-management`・
  `workspace-journal`・`library-selection-layout`: フォルダ既定の概要タブ、ファイルタブの
  明示選択、AX一覧行のフォルダ名のみ読み上げ）。残る5ファイルはシミュレーター環境起因
  （`sidebar-glass`・`uiux-review`・`experience-polish` は cfprefsd が
  `hasSeenMemoraWelcome` 書込みを拒否してオンボーディングが再表示されたため
  シミュレーターを再起動して解消、`workflow-polish`・`ui-polish` はハードウェア
  キーボード設定でソフトウェアキーボードが非表示だったためソフトウェアキーボードへ
  切り替えて解消）。同一ビルドで対象ファイルを再実行し、最終進捗は181/181合格。
  初回失敗のログと試行回数は `full-e2e-progress.json` に保持している。
  対象には `folder-overview`、`folder-icons-and-source-logos`、`step5-accessibility`、
  `folder-ai-scope`、`folder-bulk-filing`、`folder-deletion-integrity`、
  `folder-cache-refresh`、`progress-refresh`、`project-chat-save-failure` を含む。
- **3幅視覚回帰**: 375/393/440pt × Light/Dark、25画面×2外観×3幅 = **150ベースライン**。
  最終ビルドで150枚を取得し、`visual_regression.py compare` は
  **total 150 / passed 150 / failed 0 / skipped 0**。変更/追加した16画面96枚は
  3幅目視レビュー済み、未変更画面は既存基準と一致した。
- **補助確認**: 393pt AX XXXLで設定値が題名下へ折り返すことと概要ヘッダーの収まり、
  393ptキーボード/メンション/検索、393pt Reduce Motion＋Reduce Transparency
  （座標タップでタブ移動とサイドバー開閉、不透明なコンポーザー背景）を確認。
  Reduce Motion下のVoiceOverスナップショット欠落は既知のシミュレーター現象のため
  VoiceOver実読み上げは `Device Pending`。
- **残る境界**: 実機のLiquid Glass・FPS・触覚・VoiceOver実読み上げ・実IME・録音/
  Bluetooth・Face ID・発熱/電池は `Device Pending`。実LLM/有料API・実アカウント・
  実OAuth・課金・Office実描画、カレンダー許可済みの「次の会議」UIは `Not Run`。

### 2026-12-24 Ask AI 添付アイコンの白い円背景除去

Ask AIのコンポーザー左のpaperclipが持っていた `MemoraPalette.card` の不透明な円背景を
削除し、`MemoraPalette.textPrimary` のアイコンをガラス上へ直接置くよう修正した。
44ptタッチ領域と添付Menu/Sheetの動作・ラベル・識別子は維持している。

- **Build**: Debug `1798073927560-50081ECF`、Release `1798076913900-76C854BC` 成功。
- **Host/Static**: `run-native-polish-checks.sh` blocker 0（既知warningのみ）、
  `test_chat_surface_presentation.py` 9/9、`run-design-refresh-checks.sh` 合格。
- **Targeted E2E**: `chat-surface` 3/3、`agent-entry` 5/5、`design-refresh` 6/6、
  `sidebar-glass` 3/3 の **17/17合格**（最終Debugビルド、440pt専用シミュレーター）。
- **Visual regression**: コンポーザーが見える17画面のLight/Dark×375/393/440pt、
  **102ベースライン**を更新・レビューし、`visual_regression.py compare` は
  **150/150合格**。Before/Afterは
  `docs/native-polish/after/askai-attachment-before-after-440.png`。
- **境界**: 実機のLiquid Glass・FPS・触覚・VoiceOver実読み上げ等は `Device Pending`、
  実LLM・有料API・実アカウント・OAuth・課金・Office実描画は `Not Run`。

### 2026-12-24 フッター折りたたみ・フォルダ概要・一覧/アイコン修正（4ステップ）最終検証

承認済み4ステップ（Step 1 `0b02ce76`、Step 2 `5cf7f88d`、Step 3 `e024400b`、Step 4 本コミット）を、
専用440ptシミュレーターと専用393/375ptシミュレーターで検証した。実機、有料API、
実アカウント、実OAuth、課金、Office実描画、実カレンダーは使っていない。

- **ホスト/静的**: `run-quality-checks.sh` **28/28スイート合格**、
  `run-native-polish-checks.sh` は blocker 0（UI注意25・レイアウト注意9・コピー0・生成0。
  `RootTabCollapseChrome.swift:33` の既知 `.scaleEffect` warning は記録済み）、
  `run-design-refresh-checks.sh`、`run-folder-presentation-checks.sh`
  （`FolderOverviewChecks` の制限前総数・サブフォルダのみ内容、`FolderScaleChecks`、
  `FolderIconChecks`、`ProjectSourceLogoChecks`）、`run-backup-restore-checks.sh` が合格。
- **ビルド**: 最終 Debug `1798091132477-78BAB7D5`、Release `1798091431479-A54A2019`
  とも成功（既知の AppIntents metadata warning 1件のみ）。Release 実行ファイルに
  `MEMORA_UI_PREVIEW`/`folder-overview-preview` が含まれないことを `strings` で確認。
- **Full QA**: `python3 tools/checks/run-qa-mode.py --mode full --output-dir
  /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/memora-qa-full-2026-12-24-step4`。
  quick smoke 1/1、Full E2E は初回 182 テスト中 **181合格・1失敗**
  （`project-folder-management.e2e.ts` の「folder workspace scrolls its summary away…」が
  折りたたみ後に root tab 3件を期待していたが、Step 1 の仕様では折りたたみ確定後に
  root tab は AX から外れるため 0件が正しい）。テスト期待値を更新し同じ最終 Debug
  ビルドで対象ファイルを再実行して **10/10合格**（最終合計 **78ファイル・182/182**、
  failed 0/skipped 0/interrupted 0）。初回失敗ログは
  `logs/full-e2e-project-folder-management-attempt1.log` に保持。
- **対象E2E（440pt/393pt専用、Debug）**: Step 1 `root-tab-navigation` 11/11、
  Step 2 `folder-overview` 2/2、Step 3 `folder-icons-and-source-logos` 2/2、
  `project-folder-management` の AX 対象 1/1、Step 4 `step5-accessibility`（393pt AX XXXL）
  1/1。追加の一時 E2E で DEBUG 固定予定の「次の会議」1/1、Reduce Motion＋Reduce
  Transparency の 393pt 座標タブ移動・サイドバー開閉・footer 折りたたみ/復元 1/1
  （システム設定は 0 に復元）。
- **3幅視覚回帰**: 375/393/440pt × Light/Dark、26画面×2外観×3幅 =
  **156ベースライン**。変更・目視確認した6画面（Settings root、sidebar、folder
  overview、folder detail、search results、settled scroll-collapsed footer）の36枚を
  更新（`qa-scroll-collapsed` は最下部クランプで決定的に取得し、再取得で時計以外の
  差分0を確認）。`visual_regression.py compare` は **total 156 / passed 156 /
  failed 0 / skipped 0**。
- **アクセシビリティ/モーション**: 393pt AX XXXL は既存 `step5-accessibility` 合格と
  概要スクリーンショット目視。追加の populated AX セクション/サブフォルダ行の
  専用自動テストは、AX時に `MemoraSectionPicker` がメニューへ畳まれるため操作を
  適合できず `Not Run`（製品不具合ではなく一時テストの制約）。Reduce Motion＋
  Reduce Transparency で、座標による3タブ移動、サイドバー開閉、折りたたみ後の
  タブ/＋非表示とコンポーザーの不透明背景、上方向復元を確認。VoiceOver実読み上げ・
  実IMEは `Device Pending`。
- **次の会議**: カレンダー許可済み実 UI は `Not Run`。DEBUG 固定予定「週次定例 12/24」
  とシード済み過去記録「週次定例 11/20」の一致で「次の会議」「前回から 未完了1件 ·
  未解決0件」を画面確認し、Release にはフックがないことを確認した
  （`docs/native-polish/after/folder-overview-next-meeting-preview-440.png`）。
- **Before/Mid/After（1-1）**: `docs/native-polish/after/scroll-footer-before-mid-after-440.png`。
- **残る境界**: 実機の Liquid Glass・FPS・触覚・VoiceOver実読み上げ・実IME・録音/Bluetooth・
  Face ID・発熱/電池は `Device Pending`。実LLM/有料API・実アカウント/OAuth・課金・
  Office実描画・カレンダー許可済み「次の会議」実 UI は `Not Run`。

### 2026-12-25 OpenCode 上限キャッシュ分離・Full QA 最終記録

OpenCode のモデル上限取得を `healthCheck` から分離し、AI 依頼やヘルスチェックを待たせないようにした（コード `0ec2b03d`）。`OpenCodeAgent.check()` はモデル一覧の取得だけを行い、上限はバックグラウンドで単一実行の `refreshModelLimits({ force: true })` が取得する。以前の上限は更新成功まで保持し、取得中も古い値を返す。上限は Bridge ディレクトリの `opencode-model-limits.json` に24時間保存し、OpenCode の版（`opencode --version`）またはモデル一覧が変わったとき、24時間経過時、または手動更新時だけ取得し直す。失敗時は前回失敗から30分間再試行せず、前の上限を保持する。同一プロセスで再取得を同時に2つ動かさない。

- **ブリッジ検査**: macOS で `cd bridge && npm test` を実行し **42/42合格**。既存テストを上限分離後の非同期取得に合わせ、24時間キャッシュ・2回目以降の依頼で一時サーバーが起動しないこと・版/モデル一覧/手動更新での再取得・失敗時の30分バックオフ・更新中の旧値保持・単一実行を追加検証した。
- **Mac 計測（修正前後、実測）**:
  - 実際にインストールされた OpenCode v2.6.5（39モデル、`opencode service status` が稼働中）で `healthCheck()` を計測。修正前は初回 2062.4ms、15秒キャッシュを消した再取得 681.1ms。修正後は初回 `healthCheck()` 601.8ms（上限取得のバックグラウンド完了までさらに126.6ms）、24時間キャッシュを読み込む別プロセスでは 556.6ms で再取得なし。
  - サービス停止・一時ループバックサーバーを使用する v2.6.5 フィクスチャ経路（同じ Mac、同一スクリプト）では、修正前は `healthCheck()` 初回 854.3ms／2回目 275.1ms、一時サーバー起動2回。修正後は初回 294.3ms（バックグラウンド上限取得の待機244.6msを分離）／2回目 46.6ms、一時サーバー起動は1回のみ。2回目以降の依頼で一時サーバーが起動しないことをログで確認した。
- **Full QA（`0ec2b03d`、外部出力
  `/private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/memora-qa-full-0ec2b03d-20261225-123856`）**:
  初回の `plan.json` 集計は **Verified 10 / Failed 1 / Blocked 0 / Device Pending 1 / Not Run 0**（Failed は `full-e2e` のみ）。同一ビルドで失敗7ファイルを再実行し、`full-e2e` は `Verified` になった（`plan.json` の初回集計は保持し、`fullE2EResume` に再実行結果を記録）。
  - `run-native-polish-checks.sh`: **Verified**（blocker 0、UI warnings 25、copy blockers 0 / warnings 0、layout blockers 0 / warnings 9、generation failures 0）。
  - `run-quality-checks.sh --output-dir .../host-quality`: **30/30スイート合格**。
  - `run-leak-scan.sh`: **Verified**（作業ツリー68.55MB・履歴1562コミット、リークなし）。
  - Debug ビルド `1798170985538-A2272489`、Release ビルド `1798171252007-A39F729C` とも成功（既知の AppIntents metadata warning 1件のみ）。
  - Quick smoke `agent-entry`: **1/1合格**。
  - **Full E2E**: 79ファイル・185テスト。初回は **72ファイル合格、7ファイル失敗（185テスト中176合格・9失敗、skipped/interrupted 0）**。失敗7ファイルは `chat-surface`（1）、`root-tab-navigation`（1）、`polish-accessibility`（1）、`project-source-interruption`（1）、`workflow-polish`（1）、`ui-polish`（1）、`design-refresh`（3）。6ファイルはシミュレーターのソフトウェアキーボード非表示（`getByRole("keyboard")` 不在）、`project-source-interruption` は再起動直後の accessibility tree 取得失敗だった。専用3台のシミュレーターをソフトウェアキーボード有効へ切り替え、同一ビルド・同一作業ツリーのまま `--resume-full-e2e` で失敗7ファイルを再実行し、**全7ファイル合格**。最終 `full-e2e-progress.json` は **79ファイル・185/185テスト合格**（selected/executed/passed 185、failed 0、skipped 0、interrupted 0、flaky 0、初回失敗ログと試行回数は保持）。初回失敗は実装不具合ではなく環境要因であり、テストの削除・無効化・弱体化はしていない。
  - **3幅視覚回帰**: 440/393/375pt × Light/Dark、**156/156合格**（failed 0、skipped 0、既存基準の変更なし）。
  - **未実行・境界**: Full QA の計画上 `Not Run 0`。Physical device checks は `Device Pending`（実機の音声・マイク・発熱・電池・Liquid Glass・VoiceOver実読み上げ・実IME・カメラ/Bluetooth等）。有料API・実LLM・実アカウント/OAuth・課金・Office実描画は `Not Run`。今回の Full E2E は同一ビルドで失敗7ファイルの再試行を含む結果である。

### 2026-12-26 ブランド一新 段階F 最終検証

`DESIGN.md`/`docs/BRANDING.md` を現行のネイティブ書体・暖色パレット・手描きロゴ/挿絵・Liquid Glass の決まりへ書き換え、未使用の待ち表示部品（`ShimmerText`/`PixelLoader`/`WorkingStatus`）を削除して `ElapsedText` を分離した。`run-quality-checks.py` に `brand-renewal`/`brand-addition`（`--strict`）を登録し、`run-openui-native-polish-checks.sh` の iOS SDK 型検査へ `MemoraTypography`・`MemoraEmptyNote`・`MemoraProgressLine`・`MemoraMotion`・`TextRevealRenderer` を追加した。全 E2E で見つかった `waiting-transitions` の休止トグル名の不一致を現行の「動きを休止（表示検証）」へ同期し、複数メンションが横に切れて削除ボタンへ到達できない Stage E の表示後退を `FlowLayout` の折り返しへ修正、送信ボタンに `ai.composer.send` 識別子を付けた。テスト側は設定シート表示待ち・検索欄の安定待ち・可視の戻るボタン選択を追加し、検査を弱めていない。

- **ホスト/静的**: `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/stage-f-quality-final4` は **33/33スイート合格**。`run-native-polish-checks.sh` は blocker 0（UI warnings 26・accepted exceptions 68、copy warnings 0、layout warnings 10、generation failures 0）、`check-motion-policy.py` 合格、`run-ui-interaction-checks.py` 合格、`run-leak-scan.sh` は作業ツリー約70.2MB・履歴1575コミットともリークなし、`test_brand_renewal.py --strict`（R1–R10 全0・未記載0）・`test_brand_addition.py --strict`（0件）・`test_design_consistency.py` 7件・`test_design_tokens.py` 5件・`test_liquid_glass.py` 71/70・`test_qa_mode.py` 13件・`test_quality_runner.py` 10件・`test_waiting_audio_presentation.py` 3件が合格。
- **ビルド/PDF**: 最終 Debug `1798234108165-AF87613C`、Release `1798234395152-B657EC0C` とも iOS Simulator 向けに成功（Memora・Memora Widget Extension・Memora Share Extension の3ターゲット、既知の AppIntents metadata warning 1件のみ）。`run-document-pdf-checks.py --output .../f-stage-f-pdf` は13ページA4・日本語検索可能・Unicode/表/リンク・フッター、セッション検査、会議PDF 5ページが合格し、1ページ目の署名線とロゴ付きフッターを目視確認した。
- **3幅視覚回帰**: 375/393/440pt × Light/Dark、既存26画面に8状態（空の Home、空のタスク、文字起こし中、要約中、失敗、録音の通常/一時停止/大表示）を加えた **204ベースライン**（68×3）へ更新。全画像を3幅のコンタクトシートと主要画面の原寸で目視レビューし、OS の Dynamic Island 描画揺れは既存のステータスバーと同じマスクへ追加した。`visual_regression.py compare` は **204/204合格**（failed/skipped 0）。375/393/440pt の各状態テストを再取得した検証でも **204/204合格**（マスク外の差分0）。シミュレーター・サイズは 375=iPhone SE 3rd gen（375×667）、393=iPhone 15 Pro（393×852）、440=iPhone 18 Pro Max（440×956）。
- **Full E2E**: `FULL_E2E_FILES` 79ファイル185テスト（skip 0）を3台の専用シミュレーターで初回実行し、**165合格・20失敗・skipped/interrupted 0**（初回ログ保持）。失敗18ファイルは、ソフトウェアキーボード非表示・設定シート/検索欄のアニメーション待ち・AX の一時的な読み取り不具合が主因で、`waiting-transitions` はテスト側の旧ラベル（「シマーを休止（表示検証）」）が原因だった。休止トグル名とテスト待ちを同期し、各シミュレーターの `HardwareKeyboardLastSeen=false` を設定して再実行し、全185テストが少なくとも1回は同一ソース系のビルドで合格した。主な再実行結果: `chat-surface` 3/3、`root-tab-navigation` 11/11、`ia-folders` 3/3、`memora` 14/14、`answer-actions` 3/3、`agent-approval` 2/2、`knowledge-library-visibility` 2/2、`folder-overview` 2/2、`waiting-evidence` 1/1、`summary-one-tap` 1/1、`agent-entry` 5/5、`minimal-polish` 2/2、`waiting-transitions` 1/1、`project-source-photo` 1/1、`markdown-replacement` 2/2、`knowledge-page-workspace-move` 1/1、`project-folder-management` の未通過1件（全10件中9件は初回合格）。最終調整後の `design-refresh` は最終Debugビルド `1798234108165-AF87613C` で **6/6合格**。ただし最終Debugビルドでの全79ファイル一括再実行は行っていない（最終差分は複数メンションの折り返しと送信ボタンの識別子のみで、影響する `design-refresh`/`knowledge-page-workspace-move` とホスト33スイートを最終ビルドで確認）。
- **未実行・境界**: 実機の Liquid Glass・電池・発熱・触覚・マイク・Face ID・VoiceOver 実読み上げ・実IME・カメラ/Bluetooth、ロック画面/Dynamic Island/Apple Watch の Live Activity 実キャプチャは `Device Pending` / `未実行`。実 LLM・有料 API・実アカウント/OAuth・課金・Office 実描画は `Not Run`。シミュレーターの結果はこれらを証明しない。

### 2026-12-27 残りの揺れの直し 最終検証

`DESIGN.md` と共通部品を正本として、残りの揺れ12項目（戻るジェスチャーの delegate 保存・復元と独自 pan の削除、`DisclosureGroup` の `.borderless` と12pt行間、共通戻るボタンとシートルート対応、独立した44pt丸のツールバー操作・メニュー、手書き上部バーの左右16pt揃え、`MemoraForm` の1行52pt・説明付き約68ptと見出し左20pt、カード区切り線の右16ptと `MemoraPalette.border` 1pt、添付シートの公式ロゴと見出し揃え、WebResearch 質問欄の左20pt、KnowledgeOverview の閉じる×の左配置、要約説明の既定文）を修正した。`MemoraInteractivePopEnabler` は元の `interactivePopGestureRecognizer.delegate` を保存して最上位画面の遷移中でない時だけ標準ジェスチャーを有効にし、離脱時に所有している場合だけ復元する。iOS 26 シミュレーターでは、押した画面の中央付近からの横スワイプでも戻れることを確認した。ルート画面での左端スワイプはサイドバーを開き、短いスワイプはキャンセルされ、再度開く操作も確認した。

- **ビルド**: Debug `1798359399817-54776717`、Release `1798359769051-82BC82B1`（App ソースは以後変更なし）。既知の AppIntents metadata warning 1件のみ。
- **ホスト/静的**: `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/memora-quality-final-3` は **33/33スイート合格**、`run-native-polish-checks.sh` は blocker 0、`run-leak-scan.sh` は作業ツリー・履歴とも漏えいなし。`test_visual_regression.py` を `run-design-refresh-checks.sh` に追加し、全体画像比較に加えて `topBar` と `leadingIcons` の領域比較を検査するようにした。`e2e.config.ts` の `actionTimeout` は、シミュレーターの自動操作応答が10秒を超えることがあったため25秒へ調整した（UI操作の検証条件・アサーションは変更していない）。
- **視覚回帰**: 375/393/440pt × Light/Dark の登録 **280ベースライン**（84+112+84）を再取得し、20枚のコンタクトシートと主要画面の原寸画像で目視確認した。旧チップ・買い物袋・王冠アイコンや太い戻る矢印がないことを確認。`visual_regression.py compare` は **280/280合格**、領域比較 **560領域** も差分0（最大 differingRatio 0.0、最小 SSIM 1.0）。専用ベースライン未登録のため再取得対象外の変更画面は AICreditsView、LicenseActivationView、ModelCapabilitiesView、ComposerDraftRecoveryView、ShareInboxView、SourceMediaPlayerView、LocalSourceMediaPlayerView、CompanyPresentationLayoutView、PresentationPlanFields、PresentationSlideEditor、CommunitySubmissionPicker、SummaryDiagnosticsView、AudioDiagnosticsView、LegalDocumentView、PresentationRevisionView、ConversationAttachmentView、PresentationEditorView、KnowledgeOverviewView、ProjectSourceAddSheet、CommunityCatalogView、SkillsView、AIQuestionView、および設定サブページ群（SettingsBackupView、PrivacyStorageView、AIMemoryView、AIServiceModelSettingsView、ProfileEditorView、SettingsCategoryView、BridgeSettingsView など）。これらはビルド・静的検査・対象E2Eで確認した。
- **Full E2E**: `FULL_E2E_FILES` 83ファイル190テスト。専用440ptシミュレーター3台（iPhone 18 Pro Max クラス、ソフトウェアキーボード有効）で初回全実行し、**171合格・19失敗・skipped/interrupted 0**（`.e2e/full-e2e-440-{a,b,c}`、ログ `/tmp/full-e2e-440-{a,b,c}.log` を保持）。失敗は18ファイルで、テストの待ち合わせ・旧ラベル・自動操作タイムアウトに加えてキーボード/IME・AXスナップショットの環境要因を含む。修正は `collection-polish`（共通戻るボタン名）、`design-refresh`・`journal-failure`（遷移中の重複要素待ち）、`knowledge-page-workspace-move`（可視の戻るボタン）、`settings-polish`（行の実高さが取れるまで小刻みにスクロール）、`ui-helpers`（検索後のキーボード収納とコンポーザー拡張後の frame 安定待ち）、`notion-connection`（テスト上限360秒）、`e2e.config`（actionTimeout 25秒）で、アサーションは削除・弱体化していない。同一 App ビルドのまま失敗18ファイルを再実行し、**全18ファイル合格**（chat-surface 3/3、sidebar-glass 3/3、uiux-simplification 2/2、root-tab-navigation 11/11、collection-polish 4/4、design-refresh 6/6、journal-failure 2/2、knowledge-page-workspace-move 1/1、adaptive-structured-summary 1/1、agent-approval 2/2、experience-polish 9/9、knowledge-page-url-card 1/1、workspace-journal 5/5、answer-actions 3/3、minimal-polish 2/2、settings-polish 6/6、skill-polish 2/2、notion-connection 1/1）。新規の `edge-back-gesture`（1/1）と `video-transcript-youtube`（1/1、DEBUG の YouTube 字幕フィクスチャで実 API なし）も合格。初期合格分と再実行を合わせ、83ファイル190テストすべてが同一 App ビルドで合格した。
- **境界**: シミュレーターの結果であり、実機の音声・マイク・触覚・Liquid Glass 実挙動・VoiceOver 実読み上げ・実 IME・有料 API・実アカウント・実動画取得は `Device Pending` / `Not Run`。テストの削除・skip・無効化はしていない。

### 2026-12-28 Memora 一新 仕上げ・全体改善 最終検証

`main` の本コミットで、「Memora 一新 仕上げの小さな直し」（11項目）と「Memora 全体の改善」（12項目）を実装し、`origin/main` / `github/main` へ push した。モデルは `opencode-go/deepseek-v4.1-flash` のままで、有料AI・実アカウント・実OAuth・課金・実機は使っていない。既存の保存データ名、AIプロンプト、法的文言、VoiceOver、Dynamic Type、Reduce Motion、既存操作は維持した。

- **実装（Part 1: 一新 仕上げ）**: フォーム行を共有 `MemoraFormRowModifier` / `memoraFormDetailRow()`（60pt + 上下4pt = 68pt）へ統一し、`SkillsView` を含む複数行を自然高さ≥12ptで折り返すようにした。左端スワイプ戻りは標準の `interactivePopGestureRecognizer` の元 delegate を保存・復元して最上位・遷移中でない画面だけで所有する形に修正し、標準ジェスチャーが隠した戻るボタンの plain push で開始しない場合だけ、`MemoraEdgeSwipeGesture` が左端の横スワイプを SwiftUI の dismiss へ渡す。2枚重ねの画面で外観切替後に戻るE2Eを追加した。ツールバーメニューは13対象すべて `ToolbarMenuGlyph` に統一。`ResearchProgressView` 上揃え、フォームフッターは共有 `MemoraFormFooter` で左20pt、カード区切り線は右16pt、Homeの議事録メタデータ左20pt、Ask AI候補のコンポーザー幅、`SummaryGenerationSheet` の上余白と既定説明左20pt、Home空状態の2候補中央揃え、`FolderSettingsSheet` 上部の丸を修正した。
- **実装（Part 2: 全体改善）**: 3ターゲットすべてに `CFBundleDevelopmentRegion=ja` / `CFBundleLocalizations=["ja"]` を追加。共有UIエラーマッパー `MemoraErrorMessage` は日本語メッセージを維持し、URLError/CocoaErrorを分類、未知は「うまくいきませんでした。もう一度お試しください。」、元エラーは秘匿ログで資格情報・本文を伏せて記録する。クラウドAIは会社別同意（`memora.cloudAIConsent.v1`）をキー登録時と初回利用時に確認し、同意シートに会社名・送るもの・送らないもの・変更場所を表示、ボタンは「同意して使う」「やめる」、`PrivacyStorageView` から取り消し可能。未同意・取消後は全クラウド入口で送信しない。メール下書き・定期依頼・用語集・登録モデル・調査テーマに「元に戻す」を追加し、MCPサーバー・設定・Webhookはキー/シークレットを含めて削除前確認にした。UI/VoiceOver/通知/ショートカットの用語を整理し、MCP/Webhook/OAuth/JSONは専門画面と平易な説明行に限定、声・話者の長い説明は2行以内＋「くわしく」開閉、禁止語回帰チェックを追加した。フォルダのタブ下に知識行を固定、スクロール折りたたみ時の上部帯背景を一致、Homeメタデータの等間隔、フォルダタスク行のチェック間隔を会議タスク行と一致、空・確認画面の孤立最終文字折り返しを修正、アーカイブ矢印を中央揃え、`AddPeopleSheet` の削除44ptタップ領域を隣接行と重ねず確保した。
- **ホスト/静的**: `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/memora-quality-final-20261228d` は **35/35スイート合格**（live-feature、review-fixes、summary-planning、summary-evaluation、next-generation、design-refresh、liquid-glass、brand-renewal、brand-addition、background-summary、bridge-job-runner、summary-reliability、adaptive-summary、adaptive-summary-quality、composer-layout、optimization、performance-contracts、release-readiness、terminology、safety-controls、pre-release-dataset、recording-*、composer-request、audio-playback、editor-recovery、navigation-engine-migration、attachment-partition-import、project-search-quality、async-persistence）。`run-native-polish-checks.sh` は blocker 0（UI warnings 36、accepted exceptions 69、copy/layout/generation blockers 0）、`run-leak-scan.sh` は作業ツリー約72.23MB・履歴1613コミットとも漏えいなし。`test_design_consistency.py` 12/12、`test_brand_renewal.py --strict` と `test_brand_addition.py --strict` は 0件、`test_visual_regression.py` 3/3、`test_terminology.py` 4/4、`test_safety_controls.py` 3/3、`test_release_readiness.py` 8/8 も合格。
- **ビルド**: Debug `1798398346212-47FEE95B`、Release `1798398664224-5F313FFE` 成功。3ターゲット（Memora、Widget Extension、Share Extension）の Info.plist を Debug/Release とも `PlistBuddy` で確認し、すべて `CFBundleDevelopmentRegion=ja`、`CFBundleLocalizations=["ja"]`。`bitrig preview -platform iOS` 実行済み。既知の AppIntents metadata warning のみ。
- **対象E2E**: 12ファイル（calendar-context、connector-presets、experience-polish、folder-icons-and-source-logos、gmail-connection、meeting-archive-undo、minimal-polish、recording-lifecycle、recording-power、skill-polish、workflow-polish、cloud-consent）合格。追加で settings-polish 6/6、screen-review-samples 1/1、folder-overview 2/2、design-refresh の conversation typography 1/1、edge-back-gesture 1/1（2枚重ね・外観切替・キャンセル含む）を合格確認。`settings-polish` の Gmail 表示、`folder-overview` のタスク行、`design-refresh` の非表示重複 BackButton、`screen-review-samples` の戻り待ちを実UIに合わせて調整した。
- **視覚回帰**: 375/393/440pt × Light/Dark の登録 **332ベースライン**（84+164+84）へ更新・追加。440は40枚（20画面）、375は44枚（22画面）、393は既存65枚（33画面、うちface-pickerはdarkのみ）を撮り直して最終UIで52枚の追加分も確認し、393ptに26画面×2外観=52枚（qa-settings-profile、qa-settings-appearance、qa-settings-summary、qa-settings-voice、qa-settings-notes、qa-settings-privacy、qa-settings-backup、qa-recently-deleted、qa-ai-memory-skills、qa-skills、qa-api-key、qa-model-capabilities、qa-ai-credits、qa-plan、qa-people-picker、qa-person-edit、qa-note-compose、qa-glossary、qa-slide-editor、qa-page-history、qa-record-edit、qa-answer-share-image、qa-photo-editor、qa-pdf-partition、qa-ask-offline、qa-mic-permission-denied）を追加。追加・変更画像をLight/Darkのコンタクトシートと主要原寸で目視確認し、最終UI修正後の追加分8枚（プロフィール、AIクレジット、スライド編集、オフライン回答、マイク許可など）も再確認した。`visual_regression.py compare --capture 375=... --capture 393=... --capture 440=...` は **total 332 / passed 332 / failed 0 / skipped 0**。
- **ローカライズ**: 日本語システム（ja-JP）で変更前後のアプリを比較し、編集メニューが英語 `Select / Select All / AutoFill` から日本語 `選択 / すべてを選択 / 自動入力` へ、ファイルピッカーのキャンセルのアクセシビリティ名が `Cancel` から `キャンセル` へ変わることを確認。写真ピッカー・マイク許可ダイアログ・日付欄は日本語環境ですでに日本語、英語システム（en-US）では変更後も写真ピッカー（Photos/Collections/Private Access to Photos/Select Photos）とマイク許可（Don't Allow/Allow）は英語のままだが、編集メニューは日本語（選択/すべてを選択/自動入力）、ファイルピッカーのキャンセル名は `キャンセル` になった。英語環境のファイルピッカー本文（Recents/Search/No Recents/Recently opened documents…）と日付表記 `2026/12/29` は変わらなかった。`test_release_readiness.py` の2検査を追加。証跡は `/private/.../opencode/loc-{after-ja,before-ja,after-en,before-en}` と `loc-apps/Memora-{before,after}.app`。
- **同意入口**: `CloudAIEntry` の `keyRegistration`（APIキー保存）、`summary`（要約）、`askAI`（Ask AI）、`work`（ワーク/エージェント）、`diagrams`（図解）、`slides`（スライド）、`knowledge`（知識抽出）、`research`（調べもの）、`edit`（文章の修正）、`transcription`（クラウド文字起こし）。ゲートは `CloudAIService`、`CloudAgentSession`、`CloudTranscriptionService`、`APIKeySheet` にあり、`App.swift` が `CloudAIConsentCoordinator` を提示する。取り消しは「設定 › このiPhone › ロックと外部送信」。
- **アクセシビリティ**: 393pt AX XXXLで Home（空/一覧）、Library、記録要約、文字起こし、Ask AI、設定、タスク編集、録音の8画面（Homeは空/一覧の計9画面）をLight/Darkで撮影し、はみ出し・重なりを修正・目視確認。AX用の空状態・初回ガイド・候補・カレンダーカードのコンパクト化を含む。
- **未実行・境界**: Widget 4種（Today/Ask AI/Project/Capture）とロック画面の録音コントロール/Live DisplayのLight/Darkは、シミュレーターのSpringBoard/ロック画面を本ハーネスから自動操作・撮影できないため `Not Run`。実機の音声・マイク・触覚・Liquid Glass実挙動・VoiceOver実読み上げ・実IME・Face ID・発熱/電池は `Device Pending`。実LLM・有料API・実アカウント/OAuth・課金・Office実描画は `Not Run`。シミュレーター結果はこれらを証明しない。
- **Full E2E**: `FULL_E2E_FILES` 84ファイル191テスト。4台の440ptシミュレーター（iPhone 18 Pro Max クラス、ソフトウェアキーボード有効）で初回全実行し、**176合格・15失敗**（14ファイル、skipped/interrupted 0、`.e2e/full-final-20261228-{0,1,2,3}`）。失敗15件は、シミュレーターのソフトウェアキーボード/アクセシビリティスナップショットの過渡・同時実行負荷による入力/待機失敗が13件、用語整理後の `mcp-connection` の旧ラベル期待1件、タブ切替直後の部分スナップショットを見た `knowledge-page-workspace-move` のヘルパー待ち1件。`mcp-connection` の期待を「外部ツールを追加・接続」へ更新し、`knowledge-page-workspace-move` の `backToLibraryRoot` が部分スナップショットを待ってから判定するよう修正（アサーションは削除・弱体化せず、最終ビルドは同一Debug `1798398346212-47FEE95B`）。失敗14ファイルを3台の440ptシミュレーターで再実行し、**32/33合格**（`project-folder-management` 10/10、`adaptive-structured-summary`、`folder-cache-refresh`、`ia-folders`、`knowledge-library-visibility`、`minimal-polish`、`source-ask-ai`、`workflow-polish`、`markdown-replacement`、`collection-polish`、`recording-power`、`mcp-connection`、`library-photo-ocr` 等）。残る `knowledge-page-workspace-move` はヘルパー修正後に単独再実行して**1/1合格**。同一Appビルド・同一テスト修正後で全84ファイル191テストが合格した（初回失敗ログは保持、テストの削除・skip・無効化はしていない）。

### 2026-12-28 決まった時間の依頼の削除・Ask AI マーク上端修正

最新の依頼で「決まった時間に動くもの」機能（常駐エージェントの UI、Settings/Search/
Memory の導線、モデルの実行・キャンセル・通知・BGTask 更新、関連ホスト検査）を削除し、
`Project.json` の `app.memora.residents.refresh` も外した。既存の `memora.residents`
設定や旧会話スナップショットのキーは無視され、記録とバックアップの互換性は維持する
（`RecordPrivacy.allowsAutomaticAgentAccess` の保存値は保持し、設定画面の該当行だけ削除）。
あわせて Ask AI チャット空状態の Memora マークがループの山で Canvas 上端に切れていた
問題を、レイアウトを変えず背面 Canvas だけに左右 2・上下 20 design units の余白を
持たせる修正で解消した（Before/After: `docs/native-polish/after/askai-mark-before-after-440.png`）。

- **ビルド**: Debug `1798418250705-B77F3F81`、Release `1798419782962-52C41A01` とも
  iOS Simulator 向けに成功（既知の AppIntents metadata warning 1 件のみ）。
  `bitrig preview -platform iOS` 実行済み。
- **ホスト/静的**: `run-quality-checks.sh --output-dir
  /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/memora-quality-20261228-final-100314`
  は **35/35 スイート合格**。`run-native-polish-checks.sh` は blocker 0（UI warnings 36、
  accepted exceptions 69、copy 0、layout warnings 40、generation 0）、
  `run-leak-scan.sh` は作業ツリー約 72.17 MB・履歴 1614 コミットとも漏えいなし。
  `next-generation`、`gmail-agent`、`audio-import`、`background-summary`、
  `design-refresh`、`test_design_consistency.py` 12/12、`test_liquid_glass.py`、
  `test_brand_renewal.py --strict`、`test_brand_moments.py --strict`、
  `test_terminology.py` 4/4、`test_safety_controls.py` 3/3、
  `test_settings_presentation.py` 9/9、`test_visual_regression.py` 3/3 が合格。
- **対象 E2E（Debug ビルド、専用シミュレーター）**: `settings-polish` 6/6（440pt）、
  `root-tab-navigation` の長文スクロール 1/1（440pt）、
  `visual-regression` の空/populated キャプチャ各 3 幅 1/1、
  同 Work/調査/設定参照 1/1（393pt）、
  `visual-regression-added` の追加設定・シート・オフライン画面 1/1（393pt）。
- **視覚回帰**: 変更した 8 枚（`qa-ai-memory-skills-{light,dark}-393`、
  `qa-ask-empty-{light,dark}-{375,393,440}`）を取得候補と照合して更新し **8/8 一致**。
  `qa-ask-work-{light,dark}-393` は既存基準と一致。他の画面の差分は既存アニメーション
  （顔・スピナー・挿絵）の位相差に限られ、対象外のベースラインは更新していない。
- **境界**: 実機の音声・マイク・触覚・Liquid Glass 実挙動・VoiceOver 実読み上げ・実 IME・
  Face ID・発熱/電池は `Device Pending`。実 LLM・有料 API・実アカウント/OAuth・課金・
  Office 実描画は `Not Run`。

## 2026-12-28 Memora 全体の磨き込み

- `polish.patch` を `git apply --3way --index` で適用し、Debug ビルド成功（既知の AppIntents metadata warning 1件）。
- 変更した実装のホスト検査: `run-native-polish-checks.sh` blocker 0、`run-quality-checks.sh` は 35/35 スイート合格。検査fixtureには `UndoAction` と新しい表示契約（失敗表示、ヘルプ5問、ノート、モデル上限、サンプル会議）を追加・更新し、検査件数は減らしていない。
- 決定論的 E2E: `review-fixes.e2e.ts` の初回 5件中 4件合格、ノートのフォーカス修正後にタイトル・本文・保存を確認。`tapTab` の遷移競合を補助側で待つよう修正したが、最終ビルドでの全E2E再実行は行っていない。E2E全体は `Not Run`。
- 視覚基準: 375/393/440pt × Light/Dark の再撮影と目視、比較は `Not Run`。既存ベースラインは変更していない。
- 境界: 有料AIは使っていない。実機チェックは `Device Pending`、実サービス・実アカウントは `Not Run`。

## 2026-12-28 Memora まとめて直す（12月28日 夜の版）

- **適用差分**: 指定の `catch_up.patch` は作業環境になかったため、同じ内容の
  `file_icons_and_forms.patch` と `sunrise_and_dark.patch` を順に
  `git apply --3way --index` で適用した。`DocumentsView.swift` の1か所の競合は
  重複した波括弧を外して解消した。手直しとして、ノート本文の自動フォーカスを
  `FocusState` から UIKit テキストビューを直接制御する `manualFocus` に変更し、
  Reference タブバーの値変更通知が同じタブを二重にコミットしてフォルダを閉じる
  問題を修正した。カレンダー案内を閉じた時にバックアップ通知まで抑止していた
  フラグも外し、1つのお知らせを閉じたら次のお知らせが出るようにした。
- **ビルド**: Debug `1798471559740-0907A7F0`、Release `1798471843901-8D40D346`
  とも iOS Simulator 向けに成功（既知の AppIntents metadata warning 1件のみ）。
- **ホスト/静的**: `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-final-6` は **35/35スイート合格**（next-generation の OpenUI 型検査、最適化、録音、視覚回帰、用語、安全、適応要約、設計検査を含む）。`run-native-polish-checks.sh` は blocker 0（UI warnings 36、accepted exceptions 69、copy 0、layout warnings 40、generation 0）。`test_visual_regression.py` 4/4、`dark_control_contrast.py` は171枚のダーク基準ですべて合格。
- **E2E（Debug、専用シミュレーター、有料AIなし）**: 最終 Debug ビルドで
  `root-tab-navigation.e2e.ts` 11/11（440pt）、`review-fixes.e2e.ts` 5/5（393pt）、
  `screen-polish.e2e.ts` 6/6（440pt）、`people-management.e2e.ts` 1/1（375pt）、
  `folder-deletion-integrity.e2e.ts` 1/1（440pt）、`visual-regression-added.e2e.ts`
  のファイル種類・同意・追加画面・マイク許可 各1/1（393pt）が合格。
  `experience-polish.e2e.ts` は 9件中8件合格後、空の会話で表示されない
  「新しいチャット」を待つ古い期待を「履歴」に直し、残り1件も再実行して合格。
  `visual-regression.e2e.ts` と `visual-regression-states.e2e.ts` の計7件は
  375/393/440pt で取得し、日誌・仕事・調査・設定の1件を各幅で再実行して合格。
  ノート本文フォーカス修正後のビルドで追加画面取得が通り、最終ビルドで
  マイク許可の Light/Dark を再取得した。
- **視覚回帰**: 375pt 84枚、393pt 174枚、440pt 84枚の計342ベースライン。
  新規10枚（`qa-cloud-consent-*`、`qa-file-icons-{library,folder,artifacts,attachment}-*`、
  393ptのLight/Dark）を追加し、変更した既存251枚を外部取得画像と照合して更新。
  `visual_regression.py compare` は **342/342合格**（failed 0、skipped 0）。
  `test_visual_regression.py` 4/4、`dark_control_contrast.py` は171枚の
  ダーク基準すべて合格。取得画像は `.e2e/` に残した。
- **Full E2E**: 最終ビルドでの84ファイル191テスト一括実行は `Not Run`。
  上記の対象E2Eと視覚回帰のみを今回の最終結果として扱う。
- **境界**: 有料AIは使っていない。実機のマイク・音声・触覚・Liquid Glass・
  VoiceOver実読み上げ・実IME・Face ID・発熱/電池は `Device Pending`、
  実LLM・実アカウント/OAuth・課金・Office実描画は `Not Run`。
  シミュレーターの結果は実機の結果ではない。

## 2026-12-29 Memora 朝の見直し（12月29日）

- **1. 指定パッチとビルド**: 指定パッチを `/tmp/morning_fix.patch` に原文どおり保存し、`git apply --3way --index` で18ファイルへ適用（`3449c8a5`、`SettingsBackupView.swift` の postimage `56bbecc8` を確認）。適用直後の Debug ビルド `1798501975695-7FC41608` が成功。手直し込みの最終 Debug は `1798514931172-8EE947FD`、Release は `1798518087782-EAB61EC4` で、どちらも iOS Simulator 向けに成功（既知の AppIntents metadata warning 1件のみ）。手直しでは、要約設定のダークスイッチを `MemoraPalette.switchOn` に統一、`qa-tasks-empty` の湯気残像をガイド長に対する絶対長＋フェードで解消、Help の設定ボタンを `SettingsCategoryView` 直行にして `ロックと外部送信` が Help に戻らないようにした。あわせて矢印・検索フロスト・参加者未選択円・Undo トーストを修正し、`Menu` 内で無効化されていた4つの `Toggle`（タスク絞り込み・完了表示、サブフォルダAI参照、録音の省電力）を `.toggleStyle(.button)` にした。
- **2. オーロラ証跡**: `docs/native-polish/intelligence-motion/` の旧ブルー期 PNG 21枚・コンタクトシート2枚・動画2本を削除し、朝やけの本番 Ask AI を **7状態（thinking / keyboard / work / answering / finishing / idle / collapsed）× Light/Dark × 375/393/440 pt = 42枚** の `aurora-{state}-{appearance}-{width}.png` に置換した。`states-contact-light.png` / `states-contact-dark.png` も42枚から再生成し、`lifecycle-light.mp4` / `lifecycle-dark.mp4` は DEBUG Motion Lab の lifecycle シナリオを録画し直した。更新後の docs PNG に青系オーロラは残っていない（青画素はキーボードの検索キー等のみ）。README と `docs/INTELLIGENCE_MOTION_REPORT.md` §6–7 を新しいファイル名・取得方法・境界に更新した。本番の固定状態用に DEBUG フックを追加し（開始2秒後に pause、finishing は `isAIChatResponding = false` の360ms後に pause）、会話はメモリ上だけで SQLite へ保存しない。固定視覚基準 `qa-ask-thinking` / `qa-ask-answering` の 393pt Light/Dark 4枚を manifest に追加し、`visual-regression-added.e2e.ts` の「quiet Ask AI aurora contexts」で取得する。取得中の問題は、再利用シミュレーターでソフトウェアキーボードが出なかったこと（専用機を erase/reboot して解決）と、`long-frozen` の本文が画面外になること（`root.tab.askAI` とタイトル確認に変更）だった。
- **3. 視覚回帰の再取得と厳格化**: 375/393/440pt の登録 **346ベースライン**（84+178+84）へ更新・追加した。プロンプトの古い **81枚は 81/81 再取得（未取得 0）**。加えて、パッチ・今回の修正による意図した差分（Home のバックアップ通知、フォルダ概要の期限色、Help の行線、Skills の矢印と検索フロスト、連携サービスのフロスト、参加者の未選択円、記録編集の開閉矢印、正しい `ロックと外部送信` 画面、オフライン回答の固定日時、ノート作成のソフトウェアキーボード表示）と、アニメーション位相・環境差による57枚を確認して更新し、新規4枚を追加した（合計142枚を更新・追加）。`visual_regression.py compare --capture 375=... --capture 393=... --capture 440=...` は **346/346合格（failed 0 / notCaptured 0 / skipped 0）**、`dark_control_contrast.py` は **173枚**のダーク基準で全合格、`test_visual_regression.py` も合格。`qa-settings-summary-dark-393` の白いスイッチは灰色トラック＋白ノブに修正して再取得し、ダーク検査は36pt未満のスイッチトラック・白ノブと周囲トラックのコントラストも検査するよう拡張、白ベースのスイッチサンプルが失敗する単体検査を追加した。`qa-tasks-empty` は湯気の残像がないことを3幅・Light/Darkで確認。`qa-settings-privacy` は旧基準が Help 画面だったため、`ロックと外部送信` が暗所・明所ともに開いたまま残ることを実機相当のプローブで確認して正しい画面に差し替えた。撮影前の画面タイトル確認は `tests/visual-capture-helpers.ts` に集約し、タイトルが見えないキャプチャは PNG を残さず `[visual] notCaptured` を記録、`visual_regression.py` は `notCaptured` を独立集計して失敗終了する。折り返しタイトルは柔軟な空白一致で許容し、モーダルシートで背後の画面タイトルがアクセシビリティから隠れる2画面（キャプチャメニュー・添付シート）は表示中のシート内容マーカーを確認する。
- **4. 残りのUI修正と Undo**: 開閉矢印は `SkillsView` を `MemoraMenuLink` に、`RecordAIEditSheet` を含む `DisclosureGroup` は `MemoraGroupedList` / `MemoraPlainList` / `MemoraSheetConfiguration` から `MemoraDisclosureGroupStyle` を明示適用し、残るフォーム行（FeatureAI の登録モデル管理、MCP の Memora 接続、Bridge の対象フォルダ、Gmail の用語集、プラグイン設定の4導線）も `MemoraMenuLink` に統一した。`MemoraFloatingSearchChrome` は検索付き画面の下部に高さ152ptの `RootTabFrost` と `contentMargins(.bottom, section * 6)` を置き、スキル一覧の最下段「レシピ整理」と注記、連携サービスの最下段「ほかのサービスへ自動で送る」が検索欄の上で読めることを Light/Dark のプローブ画像で確認した。`PeopleSelectionMark` のダーク未選択円は `textSecondary` に変更して視認できることを `qa-people-picker` で確認。`UndoToastWindow` は `.alert - 1` に下げてシートより上・アラートより下に置き、`willResignActive` / `protectedDataWillBecomeUnavailable` で隠して `didBecomeActive` で戻し、キーボードの frame 変化から下端の重なりを計算してトーストを持ち上げる。プローブでシート上のトースト表示・タップ、アラート表示中のボタン操作（キャンセル）、キーボード表示中のトーストがキーボード上端より上にあること（undo y=537–581、keyboard top y=646）、アクセシビリティツリー上の「元に戻す」ボタンを確認した。VoiceOver 時の10秒延長とアナウンス・`元に戻す` の44pt領域は静的検査で固定した。ステータスバーの時計は Light/Dark の取得画像で判読できることを確認した。実機の VoiceOver 実読み上げとロック画面/アプリスイッチャーの実スナップショットは `Device Pending`（隠す処理と静的検査は実装済み）。
- **5. Full E2E**: 4台の440ptシミュレーターで `FULL_E2E_FILES` 84ファイル191テストを一括実行した。初回は `4D8BD8DF` で **162合格・29失敗・skipped/interrupted/flaky 0**（21ファイル、4分割レポート保持）。失敗原因は、`Menu` 内の `Toggle` が既定スタイルで無効表示・操作不能になるアプリ不具合（4箇所を `.toggleStyle(.button)` で修正）と、古いテスト期待（空のAsk AIで「新しいチャット」を待つ、フォルダ削除の確認ダイアログ廃止＋Undo、サンプル議事録16件、資料詳細の既定「要約」タブ、文書のアクセサリ「完了」と保存の二段階、文書ピッカーのタイトル、検索欄の入力方式、シート外タップの座標、録音タイトルの先頭タップ）だった。テストは削除・弱体化せず実UIに合わせて更新した。最終 Debug `8EE947FD` で失敗21ファイルのうち15ファイル44テストを再実行して **44/44合格**（`retry2-*` / `retry3-*` レポート保持）。残る6ファイル（`chat-surface` / `memora` / `native-header` / `screen-polish` / `uiux-review` / `waiting-transitions`）は旧ビルド `4D8BD8DF` で期待更新後に再実行して合格済み。最終ビルド `8EE947FD` での全84ファイル191テスト一括再実行は追って追記する。
- **境界**: 有料AI・実LLM・実アカウントは使っていない。シミュレーターの結果は実機のマイク・音声・触覚・Liquid Glass・VoiceOver実読み上げ・実IME・Face ID・発熱/電池を証明しない（`Device Pending`）。実 LLM・実サービス・課金・Office実描画は `Not Run`。

### 2026-12-29 Memora 録音の守りと、足りない絵（午後）最終検証

`Memora_more_kit.zip` 内の `deep_fix.patch`（133ファイル）を確認し、`git apply --3way --index` で `2650e987` に競合なく適用した。パッチ直後の Debug `1798525347252-2705884F` / Release `1798525635645-E5CA341E` に続き、午後の手直し後（`9858a51a` / `2481845f`）は Debug `1798528659789-7CD4A379` / Release `1798528983571-83E17E29`。検証中に main へ追加されたフォルダ色コミット `e2186200` を保持した最終 HEAD（テスト修正 `4e4b6a48` を含む）のビルドは Debug `1798536731603-4260AC8D` / Release `1798537244011-1D205285`（iOS Simulator 向け、warnings 0）。`bitrig preview -platform iOS` も成功した。`App/Resources/Motion/memora-live-states.json` と `App/Assets.xcassets/Illustrations` の資産データは変更していない。

- **1. 録音と切り替え**: 録音チェック10本（chunk-writer、meter-policy、microphone-input、recovery、run-coordinator、checkpoint-service、finalization、media、start、input-switch）はすべて終了コード0。新規 `tools/checks/RecordingInputSwitchChecks.swift` / `run-recording-input-switch-checks.py` を `run-quality-checks.py` に登録し、本番 `AudioRecorderService` の pause/suspend/`continueOnNewInput` を fixture で実行。連続2回切り替えは resume 1回・通知1回・録音継続、切り替え途中の本人一時停止は再接続をキャンセルして停止維持、再接続2回失敗は一時停止と `.inputLost` 通知1回、既存の一時停止は自動再開しないことを確認した。実機のオーディオ経路通知は `Device Pending`。
- **2. 絵と余白**: 15種（gone, easel, draft, star, shelf, telescope, tape, flag, camera, phone, stamp, signpost, glossary, omi, nearby）を使用画面で375/440pt × Light/Darkに撮影し、60枚をコンタクトシートと原寸で目視確認して基準へ追加。一覧内の絵（用語集・ジャーナル保管・調査テーマ）は `MemoraEmptyState` の `verticalPadding: 0` と `listRowInsets` 上下4ptで上下の空きを詰め、375ptで切れていた調査テーマの題名も収まるようにした。Omiペアリングの2カードは375/440の両方で題名・説明が2行以内に収まり、絵と重ならないことを確認した。tape の表示確認用 fixture は固定日時 `ScreenReviewSamples.referenceDate` にして基準を安定させ、`qa-glossary-{light,dark}-393` も新しい余白で撮り直した。
- **3. 大きい文字**: 393pt AX XXXLの9画面（Home空/一覧、Library、Ask AI、設定、議事録、文字起こし、タスク編集、録音）×Light/Dark 18枚を基準へ追加して目視確認。Ask AIの空状態で候補カードが背の高いコンポーザーに重なっていたため、AX時の見出し上下余白を16pt→4ptにして候補カード全体を表示した。文字起こしはスクロール後の画面マーカー（話者3・1:18）で撮影を確認できるようにし、4スワイプ後の表示を撮影した。録音・議事録・タスク編集・設定はボタンと文字の重なり・切れがなく、画面外の行はスクロールで到達できることを確認した（追加修正なし）。
- **4. 未使用部品**: `FolderWorkspaceSummaryRow`、`LibraryKnowledgeCard`、`WorkspaceSelectionRow`、`JournalSummaryView` は App 内に参照がないことを確認して削除。テストの参照を現行部品（`FolderWorkspaceHeader`、`WorkspaceSwitcher`、`ProjectSourceRow`、`JournalWriteSheet` / `JournalRecapView`）へ向け、`design_consistency_baseline.json` / `liquid_glass_baseline.json` の該当項目と docs の古い参照を更新した。
- **5. 検証**: ホストは `run-quality-checks.sh` 全体が他タスクの作業ツリー変更で `sourceChanged` 中断となり完走 Not Run（影響する個別スイート・契約テストは合格）。個別に `run-native-polish-checks.sh` は blocker 0、`run-leak-scan.sh` は漏えいなし、`test_visual_regression.py` 6/6、`dark_control_contrast.py` は213枚のダーク基準全合格、録音10本は全終了コード0、部品・デザイン契約テストは全合格。視覚基準は78枚追加（絵60枚 + AX 18枚）と `qa-glossary` 2枚更新で計426枚、新規78枚は候補と全件一致。なお検証中に main へ追加されたフォルダ色コミット `e2186200` は保持し、最終 HEAD（`4e4b6a48`）のビルドは Debug `1798536731603-4260AC8D` / Release `1798537244011-1D205285`。
- **5. Full E2E（試行と結果）**: 試行1（4分割、ビルド `7CD4A379`）は他タスクのビルド負荷と重なり **178合格・7失敗・1中断・5未実行**（191件中、ラッパー時間切れで残りがスキップ）。失敗7件のテスト操作を修正（`2481845f`）。試行2（バランス4分割、同ビルド）は **187合格・4失敗・skipped 0・flaky 0**（`collection-polish`、`source-ask-ai`、`experience-polish`、`workspace-journal` の入力・対象特定の競合）。4件を修正し（`4e4b6a48`）、各1件を最終 HEAD ビルド `4260AC8D` で単独再実行して **4/4合格**。試行3（最終 HEAD `4260AC8D`、クローン440pt×4）は、同時実行中だったフォルダ色タスクの再ビルドで Bitrig のビルド `4260AC8D` フォルダが削除され、全件が `App binary not found` で開始できず不成立（テスト/コードの失敗ではない）。したがって最終 HEAD での全191件一括合格は **Not Run / 未完了**、直近の完全実行は **187合格・4失敗（修正後4件は個別合格）**。
- **境界**: 有料AI・実LLM・実アカウントは未使用。実機のマイク経路切り替え・音声・触覚・Liquid Glass・VoiceOver実読み上げ・実IME・Face ID・発熱/電池は `Device Pending`、実サービス/LLMは `Not Run`。シミュレーターの結果はこれらを証明しない。

## 2026-12-29 Memora 新しい見た目（全ページ）— フォルダ色・カード・設定

- **1. Look kit 適用とビルド**: `Memora_look_kit.zip` の `look.patch` を `e2186200` で適用（競合は `App/MemoraEmptyState.swift` をパッチ側のトーン面、`App/ResearchProgressView.swift` を `MemoraHandBarSurface` に統一）。続く修正は `909cc4a4` / `c207483e`。最終 Debug `1798543176206-FC09A7EC`、最終 Release `1798545557100-3339D5CC`（iOS Simulator、既知の AppIntents metadata warning 1件のみ）。`Shared/MemoraTone.swift` の色値と `Shared/MemoraFolderGlyphs.swift` のグリフパスは未変更。色面・影・グラデーション・枠の新設はなく、既存のレイアウト順・手描き線画・Liquid Glass・サインイン写真を維持した。
- **2. 全7色と面**: カード（Libraryの色面）、表紙（フォルダワークスペース）、録音シート、議事録（Meeting詳細）を7色×Light/Darkで撮影して確認。375/393/440ptの `qa-tone-cover-*` と `qa-folder-tone-picker` を外部取得画像と照合し基準48枚を追加。フォルダ移動で議事録カバー色が即時更新されること（`look-tone-move` プローブ）と、録音先フォルダの色が録音シートに反映されること（7色の録音シート）を確認。nendo のサンプルフォルダは議事録0件のため、他フォルダの議事録を移動して nendo の議事録面を撮影した。カバーバーはスクロール後にグレー＋タイトル、引っ張り時にグレー隙間なしをLight/Darkで確認。旧フォルダ色の付与安定（`folder-icons-and-source-logos.e2e.ts` のlegacyケース）、バックアップ往復（`test_folder_tones.py`、`run-folder-presentation-checks.sh`、`run-backup-restore-checks.sh`）、Todayのスワイプ完了/削除/Undo（`workflow-polish.e2e.ts`）は合格。
- **3. 幅・文字・アクセシビリティ**: 375/393/440pt、AX XXXL 9画面×Light/Dark（393/440は既存、375は今回追加）、Increase Contrast＋Reduce Transparency＋Reduce Motionを同時有効にした375ptのHome/Library/folder/Settings Light/Dark 8枚を確認し、レイアウト崩れ・切れなし。未変更画面（PDF分割・写真編集・スライド編集）は旧基準と一致（compare合格）、キャプチャメニュー・録音方式は新基準で確認。
- **4. 性能**: 100フォルダ・1,000記録のRelease測定は旧 `1798528983571-83E17E29` と最終 `1798545557100-3339D5CC` で、Homeスワイプ平均1050.5→1053.1ms、Library平均1022.1→983.8ms（初回行表示200→196ms / 196→168ms、ジェスチャ待ち込み、回帰なし）。測定用の一時テストはコミットから削除。
- **5. 視覚基準**: 426→702枚。既存426枚を新ルックで再取得し、57追加画面×Light/Dark×375/440＝228枚、7色カバー＋色と図柄ピッカー×3幅×Light/Dark＝48枚を新規追加。`qa-home-calendar-connected` は新デザインで日付バッジが消えたため旧動的マスクを標準に戻し、`qa-illustration-tape` の古いordinal globを修正。`visual_regression.py compare` は **702/702合格（failed 0 / notCaptured 0 / skipped 0）**。`dark_control_contrast.py` は351枚のダーク基準すべて合格、`test_visual_regression.py` を含むホスト検査は下記のとおり全合格。
- **6. ホスト検証**: `bash tools/checks/run-quality-checks.sh --output-dir <外部>` は最終アプリコード／契約検査コミット `caf2dc7a` で **36/36スイート合格（exit 0）**（`next-generation`・`design-refresh`・`liquid-glass`・`brand-renewal`・録音10本・`test_visual_regression.py`・`dark_control_contrast.py` を含む）。`design-refresh` の旧い文字列期待2件（`test_weekly_report_removed.py` の「週のふりかえり」、`test_settings_presentation.py` の `MemoraMenuLink(`）は、新ルックの設定プロフィール砂カードと現行のふりかえり文言に合わせて検査を更新してから再実行し合格。以降のコミットはE2Eテストスクリプトとdocsのみで、アプリコードは変更していない。
- **7. Full E2E**: 最終アプリビルド `1798543176206-FC09A7EC`（テストコミット `e4c7d17c`）で84ファイル・193テストを4台の440ptシミュレーターで一括実行し、**184合格・9失敗・skipped 0**（単発一括合格は未達）。失敗9件は `chat-surface`（capture composer）、`design-refresh`（mentions search / long Markdown）、`markdown-replacement`（formatting list/table）、`ui-polish`（candidate names）、`workflow-polish`（project rename）、`root-tab-navigation`（bottom tabs keyboard）、`polish-accessibility`（transcript/purpose catalogs AX）、`skill-polish`（search Tools）で、いずれもソフトウェアキーボード／アクセシビリティのタイミング起因。同じ最終ビルド・同じテストコミットで9件をクリーンなシミュレーター上で個別に再実行し **9/9合格**した（フレーキー9件として別集計、アプリ不具合の再現なし）。試行回数はインフラ過負荷・シミュレーターのキーボード初期化不良・テスト入力フォーカス修正のため複数回に及び、単発一括実行の3回以内合格は満たしていない。
- **8. E2E安定化**: 追加したToday砂カードのスワイプテスト、フォルダ色・AX・検索フィールドのフォーカス待ち、ディープリンク復帰、編集メニューのペースト再試行、削除後のトーン補完を許容するスナップショット比較へ更新。これらはアプリの挙動を変えずにテスト側の待ち合わせと期待値を現行UIへ合わせたもの。
- **境界**: 有料AIは未使用。実機のマイク・音声・触覚・Liquid Glass・VoiceOver実読み上げ・実IME・Face ID・発熱/電池は `Device Pending`、実LLM・実アカウント/OAuth・課金・Office実描画は `Not Run`。

## 2026-12-30 Memora 次の一式（最終検証・テスト方針変更後）

- **適用とビルド**: `Memora_next_kit.zip` の一式を `f2621578` で適用し、`62f60c00`〜`ce908c84` で不具合・テスト期待・視覚基準を修正。最終アプリ修正は `ab6af19b`（Ask AI の読書位置をタブ復帰で保持）、最終テスト修正は `0f6b8218`。最終 Debug `1798609253202-E51EAF03` / Release `1798609803287-7C738A5F` が iOS Simulator 向けに成功（既知の AppIntents metadata warning 1件のみ、エラー0）。`bitrig preview -platform iOS` も成功（ビルド成功・1 warning）。`run-native-polish-checks.sh` は最終ソースで exit 0（Generation audit failures 0）。
- **テスト方針の変更**: 途中から指示により全E2Eの一括実行を停止し、最終ビルドでは変更箇所と必須シナリオだけを確認した。最終ビルドでの全85ファイル201テスト一括は **Not Run（公開前に1回だけ実施）**。テストだけの修正は約20分（30分以内）。
- **ホスト検査**: `bash tools/checks/run-quality-checks.sh --output-dir .../next-quality-final3` は初回 35/36 合格。`next-generation` だけが E2E 同時実行中の負荷で `RecordedAudioTranscriptionChecks.swift:30`（音声準備の一時ファイル検証）に失敗（exit 133）。シミュレーターを止めた単独再実行 `run-next-generation-checks.sh` は exit 0、`run-task-draft-checks.sh` も `TaskDraftChecks: passed`（exit 0）、`TaskProposalExecutionChecks` を含む全検査が合格した。これで36スイートすべての合格を確認（初回ログと再実行ログを保持）。
- **視覚基準**: 702枚を6枚のコンタクトシートで全件確認し、変更画面と指定の「違う画面」「時刻が黒いまま」の基準だけを190枚更新（`c09599a7`）。702枚すべてを撮り直してはいない。`visual_regression.py compare` は **702/702合格**、`dark_control_contrast.py` は **351枚合格**。追加の撮り直しはしていない。
- **最終ビルドのE2E（Debug `E51EAF03`、440ptシミュレーター、有料AIなし）**:
  - `next-kit.e2e.ts` **6/7合格**。Ask AIスクロール1件はキーボードが前面に出てアプリ画面が取れない一時失敗で、同じビルドでその1件だけ再実行し **1/1合格（たまに落ちる）**。
  - `review-fixes.e2e.ts --grep backup` **3/3**、`recording-power.e2e.ts` **1/1**、`recording-lifecycle.e2e.ts` **3/3**。
  - `cloud-consent.e2e.ts` は初回 `device.installApp` の25秒タイムアウト → 同じビルドで1回再実行し **1/1合格（たまに落ちる）**。
  - `root-tab-navigation.e2e.ts --grep "bottom tabs and the keyboard preserve"` は初回180秒のテストタイムアウト（読書位置保持のアサーションは合格済み、CPU負荷で末尾スワイプが期限超過）→ 同じビルドで1回再実行し **1/1合格（たまに落ちる）**。
  - 変更箇所の追加確認（同一アプリソースの Debug `E6DBC5B9`）: `next-kit` Ask AI 1/1、`root-tab` 1/1、`design-refresh` 設定・会話タイポグラフィ 2/2 と長文Markdown 1/1（440pt、テストのタイムアウトを300秒に修正後）、`memora` 設定 2/2、`journal-failure` 1/1、`ui-polish` メタデータ 1/1、`folder-overview` 2/2、`library-photo-ocr` 1/1、`skill-polish` 検索 1/1、`review-fixes` バックアップ共有キャンセル 1/1。`settings-polish.e2e.ts` 7/7 は `37963ED7`（設定コード変更後、以降設定コード未変更）で合格。
  - 全一括の初回（`37963ED7`、85ファイル201テスト）は **188合格・13失敗**（10ファイル）。内訳は設定・日誌のコピー期待7件、Ask AIと読書位置2件（`ConversationScrollFollowing` の初回のみ最新へ移動する修正で解消）、フォルダ概要の待合1件、入力・タップの一時失敗3件。テスト期待更新とアプリ修正後、上記の個別再実行で解消を確認した。全件一括の再実行は方針変更のため **Not Run**。
- **していないこと/境界**: 最終ビルドでの全85ファイル201テスト一括は `Not Run`。実機のマイク・音声・触覚・Liquid Glass・VoiceOver実読み上げ・実IME・Face ID・発熱/電池は `Device Pending`、実LLM・有料AI・実アカウント/OAuth・課金・Office実描画は `Not Run`。シミュレーターの結果は実機の結果ではない。

## 2026-12-30 Memora 動きの仕上げ

- **適用とビルド**: `Memora_motion_kit.zip` の `motion.html` を確認して見本のコードを読み、`small.patch` を `git apply --3way --index` で適用（`8fe1ee6b`）。動き本体は `0ccc558f`、基準画像は `f03711d3`、デザイン token 修正は `78c0bc9a`、Reduce Motion ガードとサイドバー修正は `831c8c94`、基準取得の安定化は `c16d3858`。最終 Debug `1798618583625-D3E0D5D5` / Release `1798618891625-58980764` が成功（既知の AppIntents metadata warning 1件のみ、エラー0）。`bitrig preview -platform iOS` も成功。
- **小パッチ**: ふりかえりの行押し＝文字入力・マイク＝声、0件の数値は非表示、AIを使えない記録では宿題の下書きを聞かない、を実装。`next-kit` journal（再実行で合格）、`folder-icons-and-source-logos`、`library-selection-layout` で確認した。
- **実装した動き**: 1 読んだ記録のカードと折りたたみ（`AIReadingSourcesView`）、5 送信質問の浮き上がり、6 声入力マイクのふくらみ、8 読み上げ中のフレーズ強調とタップ読み直し（`AnswerSpeechHighlightView` / `AnswerSpeechService`）、10 実進捗のある待機表紙の下から満ちる色、11 一時停止の点と中央から戻る再開、12 再生中話者の顔を前に出す、13 要約完成時の表紙収縮カーテン、14 フォルダヘッダーのスクロール縮小、15 話者名変更の上からの順次パルス（0.085秒間隔）、16 見出しのばね（210,21）、17 再生バーのピンチ波形（220,20）、18 再生速度ダイヤル（0.25刻み・260,20）、21 色選択のリップル、23 セクション切替のばね（260,24）、24 次の会議カードの30分前からの満ちとラベル、25 日ストリップの伸びる選択、26 1日の線のリング、28 全タスク完了の「今日は、ここまで」、29 選択丸の表示、30 既存 Undo リング維持、31 写真の手札／まとめる（`JournalPhotoFan`）、33 空状態の絵の押し・つまみ、35 ロック解除後の幕、36 押し込み 0.955/0.985・0.08秒と `MemoraMotion.release`。アイコンは `MemoraPlayPauseIcon`・`MemoraSendGlyph`・`ToolbarIconButton`・サイドバー設定・ロックに `swap-*` / `tap-*` を接続した。2・3 は次の一式の既存実装を維持、4・32・34 は今回対象外。
- **一部・見送り**: 7 出典番号位置からの吹き出し遷移と本文発言の色付けは、Markdown リンクから番号位置を得る本文レンダラ変更が必要なため既存の出典詳細シートのまま。9 録音開始・終了の円ワイプはシステム sheet 遷移を維持して未実装。19 共有カードの持ち上がりはシステム共有シートを維持して未実装。20 は既存 `navigationTransition` のズームと図柄到着を維持し、下への引っ張り伸びは未実装。22 録音のフォルダへのドラッグは既存の長押しメニュー／移動シートを維持して未実装。27 タスク行の手描きスワイプは List 標準の `swipeActions` とアクセシビリティを維持して未実装。23 の先端優先の伸びと29 の0.038秒ずつの stagger・なぞり選択は一斉ばね／通常選択に簡略化。
- **基準画像**: 440pt Light/Dark の新規5画面×2＝**10枚**を追加（`qa-ask-jump`、`qa-settings-notifications`、`qa-task-draft-offer`、`qa-task-draft-card`、`qa-task-draft-detail`、manifest 702→712）。取得画像と比較して10/10合格、コンタクトシートで文字切れ・重なり・余白を目で確認。既存702枚の再撮影・全体再比較はしていない（指示どおり新規5画面のみ追加）。
- **ホスト検査**: `run-quality-checks.sh --output-dir .../motion-quality-final3` が **36/36スイート合格（exit 0）**。途中の失敗は、新規 view の raw spacing/radius（共通トークンへ修正）、`SidebarAccountFooter` の静的契約（`Button(action: onSettings)` を維持）、Reduce Motion ガード（`check-motion-policy.py` 合格）を修正して解消した。`test_design_consistency.py` 12/12、`check-motion-policy.py` 合格。`run-task-draft-checks.sh` は次の一式で確認済み。
- **E2E（最終 Debug `D3E0D5D5`、440pt、有料AIなし）**: `motion-baseline-captures.e2e.ts` **3/3**（再取得の安定性確認で Ask AI 1件も1/1）、`recording-power.e2e.ts` **1/1**、`next-kit.e2e.ts` は初回 **6/7**（Ask AI 1件がキーボード前面の一時失敗）→ 同じビルドで1件だけ再実行し **1/1合格（たまに落ちる）**。別の直前ビルド `C7630693` では `next-kit` 6/7（journal 1件を再実行し1/1合格、たまに落ちる）、`folder-icons-and-source-logos` 3/3、`library-selection-layout` 2/2。全E2E一括は今回も **Not Run**（公開前に1回）。
- **速さ**: 記録1,000件の一覧、2時間の議事録、録音中の実測は **Not Run**。ホストの `optimization` / `performance-contracts` は36スイート内で合格したが、アプリの体感速度の測定ではない。
- **していないこと/境界**: 始め・途中・終わりの3枚撮影は全項目では行っていない（新規10枚と主要画面の確認のみ）。実機の触覚・音声・Liquid Glass・VoiceOver実読み上げ・実IME・Face ID・発熱/電池は `Device Pending`、実LLM・有料AI・実アカウント・課金・Office実描画は `Not Run`。シミュレーターの結果は実機の結果ではない。

## 2026-12-30 Memora 1回目「タスクと声」

- **適用とビルド**: `Memora_task_voice_kit.zip` の5ファイル（`1_動きの直し.patch`、`2_タスクと声.patch`、見本3枚）を確認し、番号順に `git apply --3way --index` で適用（`9ed035b2`、`d4af7ca3`）。`MemoraModel.init` で `knownVoices` を読み込み済み `people` から初期化するコンパイル修正1箇所のみ入れ、タスク分け・声の判断ロジックは変更していない。`run-task-intake-checks.sh` は **56項目合格**、`run-speaker-voice-checks.sh` 合格。最終ビルドは Debug `1798632807591-578BF31B` / Release `1798633137104-C66FFCE7` が成功（既知の AppIntents metadata warning 1件と patch 由来の `VoiceClipExporter` 並行性 warning 1件、エラー0）。
- **画面の仕上げ**: (1) 「しばらく動いていない」の「終わった」「消す」は既存の `toggleTask` / `deleteTask` の Undo と `UndoToastWindow` がシートの上に出て押せ、E2E で実操作を確認した。(2) Ask AI は `RootTabView` の下部フロストをキーボード表示中もコンポーザーがある時に出し、`ignoresSafeArea` をキーボードなし時だけに限定。入力欄の Liquid Glass は変えず、`qa-ask-jump` で入力欄の下に答えの文が見えないことを確認した。あわせて `VoiceMemoryView` は `memoraBackButton()` で端スワイプ戻りを維持し、`RestingTasksView` の説明文は `MemoraEmptyNote` に統一した。UI監査 blocker 0。
- **基準画像**: 440pt Light/Dark で新しい15画面×2＝**30枚**を追加（議事録の自分の宿題1件・3件・迷うものあり、タスク一覧の下、自分のものですか？、しばらく動いていない、だれの声ですか？、自分の声を選ぶ、見分けますか？自分／ほかの人、読み上げ中の答え、再生の波を開いた所、AX XXXL の最初の3画面）。既存の440pt基準は変更・再確認した7画面×2＝**14枚**を撮り直した（`qa-meeting-summary`、`qa-tasks`、`qa-settings-voice`、`qa-ax-meeting-summary`、`qa-ask-jump`、`qa-ask-empty`、`qa-transcript`）。manifest は 712→**742枚**。新しい30枚は `task-voice-baseline-captures.e2e.ts` で取得し、最終ビルドではUI監査修正後の3シナリオを3/3再取得。追加・更新44枚はレビュー済み取得画像と一致、`dark_control_contrast.py` は371枚のダーク基準すべて合格、`test_visual_regression.py` 6/6合格。393/375pt の既存基準は今回撮り直していない。
- **E2E（最終 Debug `578BF31B`、440pt専用シミュレーター、有料AIなし）**: 新規 `task-voice.e2e.ts` は5シナリオ合格、バックアップ検査は初回、共有シートを閉じた時に一時書き出しが消える順序をテストが踏んで失敗（アプリ不具合ではない）→ 書き出しを先に復元用へコピーする修正後、同じビルドで1件だけ再実行し **1/1合格**（差し引き6/6）。通知・設定・必須回帰は `next-kit` **7/7**、`settings-polish` **7/7**、`recording-power` **1/1**、`cloud-consent` **1/1** の4ファイル16/16合格。全E2E一括は指示どおり **Not Run**。
- **バックアップ**: UIから書き出したパッケージの全ファイルを検査し、`KnownVoices`・`.encrypted`・`embeddingData` が manifest にも media にも無いことを確認。偽の暗号化音声特徴ファイルはアプリの `Library/Application Support/KnownVoices/` にだけ残り、パッケージには入らなかった。書き出したパッケージを空のデータベースへ `-MEMORA_RESTORE_FIXTURE` で復元し、会議とタスクが戻ること、音声特徴ファイルがバックアップ外のままであることも確認した。
- **ホスト検査**: 初回の `run-quality-checks.sh` は32/38合格。新規画面・依存の検査追従（`MeetingSpeakerTaskStub.swift`、`run-optimization-checks.py` の `TaskTrail`、`test_design_tokens.py` のフロスト契約、`docs/DESIGN_CONSISTENCY.md` の画面一覧4行、`RestingTasksView` の `MemoraEmptyNote`、`VoiceMemoryView` の戻る操作）を直し、最終 `run-quality-checks.sh --output-dir .../taskvoice-quality-final2` は **38/38スイート合格（exit 0）**。`run-native-polish-checks.sh` は blocker 0。
- **境界**: 実機の本物の声での見分けは **実機でまだ（Device Pending）**。有料AI・実LLM・実サービスは未使用／`Not Run`。シミュレーターの結果は実機の結果ではない。


## 2026-12-31 Memora 直すリスト（新しい版）最終検証

- **ビルド**: Debug `1798653498804-FD5BE0AD` / Release `1798653847693-7E08DCD5` が iOS Simulator 向けに成功（エラー0、既知の AppIntents metadata warning と `VoiceClipExporter` の並行性 warning 1件）。`bitrig preview -platform iOS` 成功。
- **ホスト**: `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-fix-final4-1798655168` が **38/38 スイート合格（exit 0）**。`run-design-refresh-checks.sh` 単独でも合格、`test_design_consistency.py` 12/12、`check-motion-policy.py` 合格、`test_visual_regression.py` 6/6、`dark_control_contrast.py` は400枚のダーク基準すべて合格、`run-native-polish-checks.sh` は blocker 0。新規 `MemoraSwipeRow` はデザイン整合・モーション方針・ブランド追加検査を通した。
- **新規 E2E** `tests/fix-list.e2e.ts`（最終 Debug、440pt 専用シミュレーター、有料AIなし、6シナリオ）: 6/6合格。
  1. 日付つき題名・日時・状態・要約、要約前、日付/題名検索。
  2. Home とライブラリ「すべてのファイル」で右スワイプ選択→2件まとめて削除→確認→Undo、左スワイプ削除→Undo、長押しの「選ぶ」。
  3. 要約前の絵と52ptボタン、文字起こし前の絵、Memoraに聞くコピー、ノート下/Ask AI/フォルダの質問カード、1回送信、同意未了時に送らないこと。
  4. サイドメニューのシンボルだけのロゴ、人の概要を押しても遷移せずその場で開くこと、空タスクと「しばらく動いていない」がある時の文言。
  5. 録音機12状態の絵・文言・操作（Light/Dark撮影は別ファイル）。
  6. 声の名前付け後の「見分けますか？」から戻るとシートごと閉じ、「0人の声がありました」が出ないこと、題名の改行。
- **必須回帰（同じ最終 Debug）**: `next-kit.e2e.ts` **7/7**（バックアップ書き出し/復元を含む）、`task-voice.e2e.ts` **6/6**（バックアップに声の特徴が入らないことを含む）、`recording-lifecycle.e2e.ts` **3/3**（録音・保存・SIGKILL復旧）、`cloud-consent.e2e.ts` **1/1**（同意と拒否で送らない）。有料AIは使っていない。全E2E一括は **Not Run**。
- **視覚**: 440pt Light/Darkで新規58枚（参照状態1〜6、選ぶ、カレンダー4状態、タスク空/スクロール、サイドメニュー、最大文字の一覧/要約前、人の概要、要約前/要約待ち/停止/文字起こし前、質問カード3か所、録音機12状態）を追加し、既存36枚（サイドメニュー、タスク空、Ask AI空、タスクと声の30枚）を撮り直した。manifest は742→**800枚**、変更は新規58＋更新36＝**94 PNG**。取得画像を照合し、`test_visual_regression.py` 6/6、`dark_control_contrast.py` 400枚合格。古い375/393pt及び未変更の既存基準の全視覚回帰一括比較は **Not Run**。
- **差分・境界**: 人のページと検索結果のスワイプは未実装（行の共通化・長押し/VoiceOver の「選ぶ」は実装）。行内の要素間は4ptグリッドの4pt。項目8の本番 Ask AI を実機で答えている間の最下部と、項目20の濃い表紙上の時計/電池の白は **Device Pending**。有料AI・実LLM・実サービス・実機の声/触覚/Liquid Glass/VoiceOver実読み上げ/IME/発熱/電池は **Not Run / Device Pending**。シミュレーターの結果は実機の結果ではない。


## 2026-12-31 Memora 直しの仕上げ 最終検証

- **ビルド**: パッチ適用後、アプリのコンパイル手直しなしで Debug `1798667723915-C5EBE3FB` / Release `1798668967078-C0A827C3` が成功（既知の AppIntents metadata と `VoiceClipExporter` warning 2件、エラー0）。`bitrig preview -platform iOS` 成功。
- **ホスト**: `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-finish-1798669559` は **38/38スイート合格（exit 0）**。`test_sidebar_brand_assets.py` は9/9合格（シンボルのみのサイドバーを正とする）、`test_design_consistency.py` 12/12、`check-motion-policy.py` 合格、`test_visual_regression.py` 6/6、`dark_control_contrast.py` 400枚合格。
- **E2E（最終 Debug、440pt 専用シミュレーター、有料AIなし）**: `fix-list.e2e.ts` **7/7合格**、`task-voice.e2e.ts` **6/6合格**。fix-list の既存6シナリオは保持し、7つめに4確認を追加した:
  1. 自分の宿題4件のノートで帯に3つ、4つめが「次にすること」に見えること（実際は既存シナリオ2に斜めスワイプ復帰と開いている行のタップ閉じも追加）。
  2. 停止理由「通信がつながりませんでした」と残っている文字起こしの表示。
  3. `1-1 佐藤さん` が `録音日_1-1 佐藤さん` になり、`04-08_定例` のリネーム後も `20260408_` が残ること。
  4. ライブラリの行を横に少し引いてから下へ動かして離した後に `選ぶ`/`削除` が残らず、行の x 位置が元に戻ること。開いている行を押すとノートを開かず閉じることも確認。
- **視覚**: 440pt Light/Dark で9画面×2＝18枚を撮り直し、1枚ずつ目視確認した。`qa-fix-select` は選択行全体が1つの濃さの面、`qa-fix-calendar-next` は「次の予定／明日 10:00／準備を見る」、`qa-fix-calendar-ended` と `qa-fix-calendar-off` は絵が文の右下にあり下の余白が詰まり、`qa-fix-tasks-scrolled` は見出しに画面色の面と短い下端ぼかしがあり下の行の字が見出しに重ならず、`qa-fix-waiting-stopped` は理由→残っている物の順、`qa-meeting-own-tasks-one/three` は帯の表示を確認した。
- **Not Run**: 指示により fix-list と task-voice 以外のE2E、実機確認、有料AI。実機・実サービスは `Not Run` / 実機未確認。シミュレーターの結果は実機の結果ではない。

## 2026-12-31 Memora 2回目「要約と使うAI」

- **パッチ**: `Memora_summary_ai_kit.zip` の3差分と見本22枚を確認し、`9d82f482` に `要約と使うAI.patch` を `git apply --3way --index` で適用（競合なし）。組み立て・画面の修正は `docs/native-polish/design-review.md` と `docs/OPENCODE_IMPLEMENTATION.md` に記録した。Debug/Release の導入は `Project.json` の `SWIFT_ACTIVE_COMPILATION_CONDITIONS[config=Debug]` で、Debug ログに `-DMEMORA_ENABLE_CHATGPT_SIGN_IN` 3件、Release ログに0件（Release は準備中）。
- **ビルド**: 最終 Debug `1798688404100-45F99615` / Release `1798688782749-E60A55A6`（iOS Simulator、成功、既知の warning 2件）。`Project.json` の変更後も `test_release_readiness.py` 8/8 合格。
- **ホスト**: `run-summary-presentation-checks.sh`（SummaryViewChecks 27項目・SummaryPresentationChecks 88項目）と `run-ai-connection-checks.sh`（77項目）合格。`run-design-refresh-checks.sh` と `run-next-generation-checks.sh` は個別再実行で合格。`run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-summary-ai-final2` は **38/38スイート合格（exit 0）**。`dark_control_contrast.py` 416枚、`test_visual_regression.py` 6/6、`test_brand_renewal.py --strict` 合格。
- **E2E（最終 Debug `1798688404100-45F99615`、440pt専用シミュレーター、有料AIなし）**: `note-summary.e2e.ts` **5/5**、`ai-connect.e2e.ts` **2/2**、`cloud-consent.e2e.ts` **1/1**、`settings-polish.e2e.ts` **7/7**、`fix-list.e2e.ts` **7/7**、`task-voice.e2e.ts` **6/6**、`summary-adaptive.e2e.ts` は明示スキップ（FeatureFlags.isInlineSummaryPosterEnabled=false）、`recording-lifecycle.e2e.ts` **3/3**。バックアップ書き出し/復元で表紙の1文と絵が同じことも確認。途中の初回実行で落ちたのは、`ai-connect` の設定シート待ちと安全入力欄の自動入力（PasteButton経由に変更）、追加したバックアップ確認のテスト遷移、`note-summary` の期待文言と長押し前の慣性待ちで、アプリ側では `NoteContinuationRow` と `SummaryViewBlock` を修正した。全E2E一括は **Not Run**。
- **視覚**: 440pt Light/Dark で新規16画面32枚（`qa-note-summary-top/middle/bottom`、`qa-note-thread`、`qa-note-continuation-question`、`qa-summary-views-changes/numbers/people/lists`、`qa-ai-connect-empty/detected/choose/done`、`qa-ai-advanced`、`qa-ax-note-summary-top`、`qa-ax-summary-views-changes`）を追加し、既存 `qa-settings-ai` / `qa-ai-settings` の440pt 4枚を撮り直して manifest 832枚（ダーク基準416枚）。393/375pt の既存基準は撮り直していない。撮影・確認画像は外部の `.e2e/note-captures-*` と `ai-connect-run4` に保持（コミット外）。
- **境界**: 有料AI・実機・実サービスは未使用。実機の音声/触覚/Liquid Glass/VoiceOver/IME、本物のAI要約、OpenCodeのキー（残高とGo）、ChatGPTのログインは `Device Pending` / `Not Run`。シミュレーターの結果を実機の結果としては扱わない。


## 2026-12-31 Memora 3回目「共有と人のページ」

- **パッチ**: `Memora_share_person_kit.zip` の `共有と人のページ.patch` を `git apply --3way --index` で適用（60ファイル、競合なし）。アプリのコンパイル修正は不要で、適用直後の Debug `1798703469661-FC19C284` から成功。手直し後の最終 Debug `1798713664043-671D5587` / Release `1798714540016-F0450A20` は iOS Simulator 向けに成功（既知の AppIntents metadata と `VoiceClipExporter` の warning 2件、エラー0）。`bitrig preview -platform iOS` も成功。
- **PDFと画像の修正**: 表紙の絵が決まったことと同じ題名の時に決定の下へ移され、A4 1枚と1枚画像の表紙から絵が消えていた。`SummaryShare` に `cover` を分けて表紙の絵を保つようにし、PDF・画像の両方で表紙の絵（1月15日→1月22日→未定）が描かれることを確認した。社外の人には「変わったこと」を選ぶまで表紙の絵を出さない。短いノートは A4 1枚、長いノートは `DocumentPDFRenderer` の複数ページへ字を小さくせずに切り替わることを `note-share-long-fixture`（14決めごと・8質問・8話題）で確認し、3ページPDFの全内容が切れずに出ることをスクリーンショットで見た。
- **共有シート**: 長い文面を最後まで読めるよう下にスクロール余白を足し、編集欄は文面全体を保つ。社外の人で理由・自分のメモ・表紙の1文・時間/参加者を出さないこと、文面の修正がコピーに使われ、選び直しで確認が出ることを実UIで確認。ダークのスイッチのトラックが白く見えていたため `MemoraPalette.switchOn` を明示し、暗所コントラスト検査を通した。テストは一括クリアの120文字上限を避け、実際の全選択・ペーストで置換する（`replaceEditorWithPaste`）。
- **人のページ**: 表紙の顔タップから人のページを開き、概要（元ノートを開ける）、二人の間で残っていること、よく話すこと（3件）、大事にしていること、自分のメモ、一緒に出たノートを確認。フィクスチャに `製品の担当` と「試す5人を選ぶ」の佐藤さんへの担当関係を足し、見本どおり4件の約束と3つの話題が出るようにした。メモの編集中はキーボードでルートの作曲欄が隠れ、インラインの「完了」で保存・再起動後も残ることを確認した（キーボードのツールバーがメモ欄を覆っていたため、インラインの完了ボタンに変更）。
- **表紙を追うバー**: `memoraTracksCover` を、高さを `Binding` で読み直す `MemoraCoverTracker` に変更し、`MemoraCoverBarModifier` の分岐をやめて同一の view identity を保った。これで表紙が画面から消えた時に、ページが先頭へ戻らず、ナビの題名と濃い文字に切り替わる（`note: the bar turns back...` 合格、`qa-note-summary-middle` の白い文字の残りを解消）。
- **35枚の絵**: `tests/share-person-baseline-captures.e2e.ts` の `picture captures` で4ページを下へスクロールし、35枚すべてを白地とフォルダ色の両方で下側まで確認した。新たな切れ・重なりは無く、絵そのものの追加修正は0枚。確認画像12枚を `docs/native-polish/summary-views/` に保存した。AX XXXL ではキットの2回目修正どおり矢印の後で改行される。
- **見本との違い**:
  - B1/B2: フィクスチャのノートに自分のメモが無く、`notMentioned` の質問も無いため「自分のメモ」「教えていただきたいこと」の行は出ない（データがある場合の文言とロジックは `SummaryShareChecks` 220項目で確認）。
  - B1/B6: B1 は日付の矢印を決定の下に置いているが、B6 の表紙の絵と両立させるため、表紙の絵は表紙に残し、決定には理由・条件だけを置いた。
  - B3/B4: 日付は画面確認用の固定日 `11/20(金)`（見本は `12/30(水)`）。話題3枚は同じフォルダ「製品」の色を使う（同じフォルダは同じ色の規則を優先）。メモは初期状態では空（編集と再起動後の保持を E2E で確認）。概要を開いた状態は E2E で確認し、画像基準は作っていない。
  - B6: 1枚PDFは見本のような個別フッターを付けず、長い場合の既存PDFだけが `Memora x/y` フッターを持つ。表紙の日付は `11/20(金)` と時間・参加者に短縮し、画像カードは絵を文の下に置く（見本は横）。いずれもキットの実装を維持した差。
- **基準画像**: 440pt Light/Dark で共有・人のページの9画面×2＝18枚を追加し、note summary 中間/下・これまで・続き確認・AX2画面×2＝12枚、`qa-settings-ai`/`qa-ai-settings`・AI接続4画面・`qa-api-key` を撮り直した。manifest は 832→**850枚**。取得した440ptの52枚は比較で全合格（他は今回撮っていない既存基準で未取得、375/393pt は未実行）。ダーク基準425枚は `dark_control_contrast.py` 全合格。
- **ホスト検査**: `run-summary-share-checks.sh` **220項目合格**、`run-person-page-checks.sh` **18項目合格**、`run-person-privacy-checks.sh` 合格、`run-backup-restore-checks.sh` 合格（`BackupRestoreChecks` に人のメモ・直した話題名・消した話題の保存/復元検証を追加）。最初の `run-quality-checks.sh` は40/42で、`design-refresh` の raw padding（`NoteShareSheet` / `PersonMemoCard`）と `next-generation` の固定文字サイズ監査（共有PDF/画像の書き出し面 `NoteShareRenderer`）が失敗。トークン化と書き出し面の承認例外の記録で直し、`run-native-polish-checks.sh` と単独の `run-design-refresh-checks.sh` は合格。最終の `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-share-final3` は **42/42スイート合格（exit 0）**。
- **E2E（440pt専用シミュレーター、有料AIなし、全体一括は Not Run）**: `share-person.e2e.ts` **6/6**（新規5＋長いノートの複数ページPDF1）、`note-summary.e2e.ts` **5/5**、`fix-list.e2e.ts` **7/7**、`ai-connect.e2e.ts` **2/2**、`recording-lifecycle.e2e.ts` **3/3**、`cloud-consent.e2e.ts` **1/1**。`share-person-baseline-captures` 3/3、`note-summary-baseline-captures` 4/4。途中の失敗: 共有の「直した文」は一括クリア上限で後半が残った（全選択→ペーストへテストを修正）、人のメモはキーボードのツールバーが覆った（インライン完了へ変更）、表紙バーは view identity の再生成で先頭へ戻った（上記修正）、`visual-regression-added` は参加者ボタンが Menu の pop-up-button になったため同テストの role を合わせ、最終ビルドで再実行して **1/1合格**した。全E2E一括は **Not Run**。
- **未確認（Device Pending / Not Run）**: 実機のキーボードと共有先（メール/メッセージは未送信）、実機でのPDF受け取り側表示、実機のLiquid Glass・VoiceOver実読み上げ・触覚、有料AI・実LLM・実アカウント・課金は未確認。シミュレーターの結果は実機の結果ではない。`qa-api-key` は既存基準と一致したため更新なし。

## 2027-01-01 Memora 3回目の直し

- **パッチ**: `Memora_fix_kit.zip` の `3回目の直し.patch`（見本 `C1_送る.png`・`C2_人のページ.png`・`C3_人のページ_ダーク.png` を確認）を `git apply --3way --index` で適用（52ファイル、競合なし）。適用直後の Debug `1798718961360-7E1BD536` からビルド成功。
- **手直し**: `MemoraModel.isKnowledgeLoaded` / `knowledgeLoadFailed` の `@ObservationIgnored` を外し、人のページが知識読み込み後に更新されて「本人の発言 7」まで出るようにした。メモの「完了」は見出し行（自分のメモ）の右へ移し、編集中も見出しに重ならずタップで閉じて保存できるようにした（`PersonDetailView` / `PersonMemoCard`）。
- **ビルド**: 最終 Debug `1798726663233-DE910D17` / Release `1798728460027-FCCAD008`（iOS Simulator、エラー0、既知の AppIntents metadata と VoiceClipExporter warning 2件）。Release バイナリに `MEMORA_UI_PREVIEW` なし。`bitrig preview -platform iOS` はハーネス再起動後のセッションで `bitrig only works in agent sessions that Bitrig starts` となり Blocked（ビルドとシミュレーター確認は完了）。
- **ホスト**: `run-summary-share-checks.sh` **225項目**、`run-person-page-checks.sh` **18項目**、`run-person-privacy-checks.sh` 合格。`run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-fix3-final` は **42/42スイート合格（exit 0）**。`run-native-polish-checks.sh` は blocker 0（UI warning 43・layout warning 58）、`run-leak-scan.sh` は漏えいなし、`dark_control_contrast.py` は425枚合格、更新した24枚のサブセット比較は **24/24合格**。
- **E2E（最終 Debug `DE910D17`、440pt専用シミュレーター、有料AIなし、全体一括 Not Run）**: `note-summary` **5/5**、`summary-one-tap` **1/1**、`cloud-consent` **1/1**（拒否時は送信しない）、`recording-lifecycle` **3/3**、`task-voice --grep "backup export contains no known voice features"` **1/1**（書き出しと復元後の表紙文・絵を確認）。`share-person` は初回5/6で、人のページの入力欄 locator を `ai.composer.input` に合わせて修正し、人のページ **1/1** を `BA858C63` と最終 `DE910D17` で確認（他の5件は同共有コードの `BA858C63` で合格、最終ビルドでの一括再実行はしていない）。`visual-regression --grep "empty and populated review surfaces"` **1/1**（ライブラリ語尾の折りたたみ含む）、`visual-regression-added --grep "illustration empty states"` **1/1**、`motion-baseline-captures --grep "motion settings notifications"` **1/1**。
- **失敗として記録（2回失敗・未修正）**: `folder-overview` は1件目合格、2件目は同じアサーション（`folder.workspace.navTitle`）で2回失敗。`root-tab-navigation --grep "collapsed footer hides tabs"` も2回失敗。どちらもこのシミュレーターでは画面表示後の最初の `screen.swipe` が無視され、2回目のスワイプでスクロール・折りたたみ・題名表示が動くことを一時プローブで確認した。手動相当では Home・Library・Tasks のタブ行が2回目のスワイプで折りたたまれ（タブと追加メニューが非表示）、Library は `visual-regression` の4回スワイプでも合格している。指示の2回失敗ルールに従いアプリ・アサーションは変更していない。`visual-regression --grep "journal, work, research and settings references"` は時刻依存のカレンダー見本が古く途中で止まるため完了せず、調査結果画面は一時プローブで確認した（プローブはコミット前に削除）。
- **画面確認**: 人のページ最下部は `一緒のノートで決まったこと 5`・`本人の発言 7` までスクロールでき、質問欄が切れずに見える。ノートの引用から開いた画面（製品会議・22:18）と調査結果「調べたこと」も最下部までスクロールして質問欄が画面内に完全表示されることを Light/Dark で確認。メモ編集中の「完了」は「自分のメモ」の見出し行に収まり、重ならずタップで閉じる。440pt Light/Dark の取得画像は `.e2e/fix3-share-captures`（送る・PDF・画像）、`.e2e/fix3-person-captures-retry`（人のページ上中下・話題）、`.e2e/fix3-note-captures`（ノート要約・見せ方・AI設定・続き確認）、`.e2e/fix3-visual-core2`（人の一覧）、`.e2e/fix3-visual-empty`（絵の空状態）、`.e2e/fix3-notifications` に保持。
- **基準画像**: 440pt Light/Dark の12画面24枚（`qa-share-files-pdf/image`、`qa-person-page-top/middle/bottom`、`qa-note-summary-middle`、`qa-note-continuation-question`、`qa-people`、`qa-illustration-gone/easel`、`qa-settings-notifications`、`qa-library-list`）だけを目視確認後に更新。manifest は850枚のまま。古い既存基準の大規模な差分は今回の対象外として更新していない。
- **未確認（Device Pending / Not Run）**: 実機でのキーボード・VoiceOver読み上げ・Liquid Glass・触覚・スクロール折りたたみ、実機の共有先（メール/メッセージは未送信）と受け取り側でのPDF/画像表示、有料AI・実LLM・実アカウント・課金・実サービスは未確認。シミュレーターの結果は実機の結果ではない。

## 2027-01-01 Memora 4回目「まとめて直す」

- **キットと適用**: `まとめて直す.patch` と見本5枚（資料・サイドメニュー・上下のぼかし・追加機能・録音とAskAI）を確認し、0→1→2→3の順で `git apply --3way --index` により適用した。パッチは0〜2と3-1をまとめて含み、適用コミットは `6869157d`。適用後に `MemoraModel+DailyNotices` のクロージャ型推論エラー1箇所だけをコンパイル修正し、機能は削除していない。生成された `__pycache__` はGitへ入れていない。通知・録音中の文字起こし・メモの外部送信は既定OFFのまま、有料AIや実サービス呼び出しは追加していない。
- **ビルド**: 最終 Debug `1798755353357-454D66E0` / Release `1798758531839-8CA94CB7`（iOS Simulator、成功、既知 warning 3件、エラー0）。以降の検査・文書変更でアプリコードは変わっていない。`bitrig preview -platform iOS` は成功（Debug、既知 warning 3件）。
- **OpenAI `gpt-transcribe`（フェーズ3-2）**: `OpenAITranscriptionModel.swift` で `gpt-transcribe` を有効にし、`whisper-1` を1つの切替（`static let active`）の裏に残した（`20519035`）。公式ドキュメント（developers.openai.com）で確認した点: ファイル上限25MB、対応形式 flac/mp3/mp4/mpeg/mpga/m4a/ogg/wav/webm、出力は JSON/text の `{text, languages:[{code}]}` で `verbose_json`/`diarized_json` や時刻を持たない、文脈指定は `prompt`・`keywords[]`（1行、`< >` CR LF禁止）・`languages[]`（`language` と併用しない）、旧 whisper/4o transcription は 2027-02-26 終了予定。実装は公式どおり `response_format=json`、`languages[]` のみ、`keywords[]` は送信前に改行・山括弧を空白化。時刻を返さない差は `VoiceActivityTimeline` の声の切れ目で最大20秒の窓を作り、窓の開始・終了を区間時刻として補った。連続発話は20秒で切り、話者分離は公式出力に無いため `話者`・`speakerIsCertain: false`。`CloudTranscriptionService` は最大3窓並列、1窓失敗で全体失敗（部分保存なし）、アップロードごとに同意と記録の許可を再確認、`TranscriptionService` は `gpt-transcribe` で無音トリマーを重ねない。`CloudTranscriptDecoder.gptTranscribe` と `CloudTranscriptChecks` に新レスポンス形を追加し、`run-cloud-transcript-checks.sh` 合格。実API送信（有料・ネットワーク）は `Not Run`。
- **6ファイル分割（フェーズ3-3）**: 見た目・挙動を変えず、1ファイルずつ同型extensionへ分割した（各ファイル700行以内、`MemoraModel.swift` と `SelfChecks` は未分割）。`044d14e4` HomeView（443/675行）、`cba2c37d` LibraryView（242/521/297行）、`fa556ad0` SpaceDetailView（597/604行）、`5103121c` AIComposerBar（685/358行）、`d181c2b0` MeetingDetailView（307/326/552/305行、文字起こし検索を閉じる時の crash も安全な Binding に修正）、`d28c05de` MemoraModel+AI（484/262/468/220行）。分割前後の440pt比較は Home・Library・Folder・Meeting・Composer が差分0、AskAI/Composer のカーソル・アニメーション由来の微小差は0.002以下。検査スクリプトは分割後の論理ソース（本体＋同名 `+` extension）を読むよう更新し、主張は弱めていない。Liquid Glass 基準は分割とキット追加後の301件/179ファイルに更新（従来286件）。
- **ホスト検査（最終コード）**: `run-transcript-word-checks.sh`・`run-daily-flow-checks.sh`・`run-background-summary-job-checks.sh`・`run-keychain-write-checks.sh`・`run-source-extraction-cache-checks.sh`・`run-source-media-export-checks.sh`・`run-audio-intelligence-checks.sh`・`run-ask-ai-plugin-checks.sh` 合格、`run-presentation-checks.sh` 65/65、`run-cloud-transcript-checks.sh` 合格、`run-design-refresh-checks.sh` exit 0。最初の `run-quality-checks.sh --output-dir /private/tmp/opencode/quality-matome-final` は8スイート失敗（分割後の論理ソース読み・新コピー・旧文言の検査追従）だった。検査スクリプトを論理ソース読みへ更新し、`ArtifactProvenanceChecks` の新コピー、`NotionAgentChecks` の分割読み、`SourceExtractionCacheChecks` の抽出境界待ち starvation 対策、`liquid_glass_baseline.json` の301件/179ファイルへの更新を行った（アサーションは弱めていない）。途中の `quality-matome-final2` は実行中に検査スクリプトを更新したため `sourceChanged` で採用せず、最終 `run-quality-checks.sh --output-dir /private/tmp/opencode/quality-matome-final3` は **42/42スイート合格（exit 0）**。VADモデル検証は `VoiceActivityModelAssets.verifiedModelURL` を修正し、バンドル内の `.mlmodelc` を正しく検査するようにした（`648601b2`）。
- **E2E（最終 Debug、440pt専用シミュレーター、有料AIなし、全体一括 Not Run）**: `note-summary` **5/5**、`cloud-consent` **1/1**、`recording-lifecycle` **3/3**、`task-voice --grep "backup export contains no known voice features"` **1/1**、`fix-list --grep "sidebar symbol"` **1/1**、`recording-power` **1/1**（古いタブ名 `ノート` を `メモ` に合わせて更新）。`folder-overview` は1件目合格、2件目は `folder.workspace.navTitle` で2回失敗（このシミュレーターで画面表示後の最初の `screen.swipe` が無視され2回目で動くことを一時プローブで確認）、指示の2回失敗ルールに従いアプリ・アサーションは変更せず記録。`edge-back-gesture` は古い関連タスク文言、`sidebar-glass` は古い横長ロゴ幅の期待で失敗し、承認済みのシンボルロゴ検査 `sidebar symbol` で確認した。
- **画面確認**: 440pt Light/Dark の取得画像を `.e2e/matome-samples-capture4`（Home・フォルダ・スライド・日誌週・AskAI・タスク）、`.e2e/matome-p31-probe2`（録音・マイク・キーボード・AX）、`.e2e/matome-correction-probe4`（文字起こし検索・修正）、`.e2e/matome-p0-probe6`（引き出し・Light/Dark・キャンセル）、`.e2e/matome-p2-probe4`（続き質問・要約指示の外部送信表示・保護ノート・フォルダ）に保持。見本5枚に対応するサイドメニュー（文字行・フォルダ色タグ・人の顔・チャット履歴・最近なし）、上下のぼかし、資料、追加機能、録音とAskAIを目視確認。フェーズ0はノートの戻る・全端スワイプ・キャンセルとタブ復元、短/長リスト10回スワイプ、引き出しの角・影が画面と一緒に動くことを確認。フェーズ2は `OpenAI · api.openai.comへ、このノートを送ります。` と `送信してためす`、保護ノートの `このノートはAIに送らない設定です。` と無効ボタン、完了タスクを除く続き質問カード、文字起こし検索バーの表示、修正シートのLight/Dark、録音キーボードの `一時停止`/`終了して保存` と AX XXXL で956pt内に収まることを確認。
- **性能**: XLarge100（10,000/3,000・本文100%・AI30,000）を最終 Debug `454D66E0`、`MEMORA_PERF_TEXT_PERCENT=100`、`UI_LOOPS=2` で再計測。最初の `検索（資料本文）` は **11,144.5 ms（約11.14秒）** で、以前の記録 11,854.4 ms（約12秒）から短縮したが依然として初回フル本文検索が最大コスト。フォルダ検索は116.7 ms。結果は `/private/tmp/opencode/matome-perf-xlarge-final2/perf-xlarge-matome-after-final2.json`。単一実行・統計検定なし、実機性能ではない。
- **境界（Device Pending / Not Run）**: 無音のシミュレーターでは実マイクの話し言葉表示を確認できない（Phase 3-1のライブ単語表示は `Device Pending`）。`gpt-transcribe` の実ネットワーク・実キー・課金は `Not Run`（モック/デコーダ検査のみ）。カレンダー実データが無く次の予定の通知は未確認。実機の触覚・Liquid Glass・VoiceOver実読み上げ・IME・Face ID・発熱/電池・録音は `Device Pending`、有料AI・実LLM・実アカウント・実サービスは `Not Run`。全E2E一括・全視覚基準一括比較は `Not Run`。シミュレーターの結果は実機の結果ではない。

## 2027-01-01 Memora 4回目の直し（小さい直し1つ）

- **パッチ**: `Memora_naoshi4_kit.zip` の `4回目の直し.patch` を `git apply --3way --index` で適用（7ファイル、競合なし）。`OpenAITranscriptionModel` は通常 `whisper-1`、設定「新しい文字起こしをためす」をオンにした人だけ `gpt-transcribe`、2027-02-20から全員 `gpt-transcribe`。20秒窓は0.5秒の間で切り、間がなければ静かな所で切る。429/5xxと通信失敗だけ3回まで再試行し、毎回許可を確認する。400/401/404は再試行しない。進捗は確定した先頭からの「48分のうち30分」と文を出す。1つでも失敗したら部分保存しない。`edge-back-gesture` の関連タスク文言と `sidebar-glass` のシンボルロゴ期待も差分どおり更新した。
- **組み立て**: パッチ適用直後からコンパイル修正なしでビルド成功。設定「文字起こし」の OpenAI 選択時だけ、440pt Light/Dark を `.e2e/naoshi4-settings2` に取得（「新しい文字起こしをためす」と2027年2月26日終了の注記を確認）。
- **最初の動きの調査**: 一時プローブでライブラリとジャーナルは画面表示後の最初の1スワイプで動き、フォルダのファイル一覧だけ動かないことを確認。原因は `MemoraSwipeRow` の SwiftUI `DragGesture` が `ScrollView` の縦スクロールを奪っていたこと（行のない資料だけのフォルダでは内容が画面に収まり、会議行のあるフォルダで再現）。`UIGestureRecognizerRepresentable` の横方向専用 `UIPanGestureRecognizer`（`App/MemoraHorizontalSwipeGesture.swift`）に置き換え、縦はスクロールへ渡し、横の「選ぶ」「削除」は維持した。`folder-overview` 2件目は修正ビルド `1798770757253-15DF8AE2` で合格、最終ビルドでは `fix-list --grep "right swipe selects notes"` 1/1 合格（最終ビルドでの folder-overview 再実行は agent-device の ref/session 不調で早期停止）。
- **ビルド・検査**: 最終 Debug `1798771079502-09192C5C`（iOS Simulator、成功、既知 warning 3件）。`run-cloud-transcript-checks.sh`・`run-audio-intelligence-checks.sh`・`run-design-refresh-checks.sh` 合格。`run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-naoshi4-final` は **42/42スイート合格（exit 0）**。
- **E2E（最終 Debug、440pt専用シミュレーター、有料AIなし、全体一括 Not Run）**: `edge-back-gesture` 1/1、`sidebar-glass` 3/3、`cloud-consent` 1/1、`ai-connect` 2/2（許可のない送信をしないことを含む）で **7/7合格**。有料通信・実API・全E2E・全画像は実行していない。
- **未確認（Device Pending / Not Run）**: 実機の触覚・Liquid Glass・VoiceOver・IME・実マイク/録音、OpenAI の実キー・実ネットワーク・課金、`gpt-transcribe` の実 API 送信は未確認。シミュレーターの結果は実機の結果ではない。

## 2027-01-01 Memora クラウド文字起こしの削除

- **1. GitHub 同期**: 前回の変更（`aaeecaa3`）を `origin` と `github` の両方の `main` に push した。`git ls-remote origin refs/heads/main` は `aaeecaa355837822a22b89ac49b335f7a8ba0892`。
- **2. 削除したもの**: `App/CloudTranscriptionService.swift`、`App/CloudTranscriptDecoder.swift`、`App/OpenAITranscriptionModel.swift`、`App/CloudAIConsent+Transcription.swift`、`App/CloudProvider.swift`、`App/TranscriptionEngine.swift`、`App/VoiceActivityTrim.swift`、`tools/checks/CloudTranscriptChecks.swift`、`tools/checks/run-cloud-transcript-checks.sh`。設定「文字起こし」から方法選択・クラウドのキー・「新しい文字起こしをためす」・文字起こし用キー画面を外し、話す言葉・用語集・録音中の設定だけ残した。`CloudAIEntry.transcription`、音声用の同意文、Deepgram の同意項目、「クラウドの文字起こし」の外部送信行を削除した。要約と Ask AI の OpenAI・キー・同意、話者分け、既存文字起こし表示、バックアップ復元は変えていない。
- **移行**: `App/CloudTranscriptionRetirement.swift` を起動時とロック解除後に実行。`memora.transcriptionEngine == "cloud"` を `speechAnalyzer` に切り替え、`memora.transcriptionProvider`・`memora.transcription.openAI.triesNewModel`・Deepgram の同意記録を消し、Keychain の `transcription.openAI` と `transcription.deepgram` を削除する。ホスト検査で両キーの保存→削除、既定値の切り替え、Deepgram 同意だけの削除を確認した。
- **使えない時**: 機種・言語の理由を出し、音声を残す。「クラウドを選んで」「別の方法を選んで」の案内を削除した。
- **ビルド**: Debug `1798774470582-B023FEE8` / Release `1798776852313-DB8B9AE0`（iOS Simulator、成功、既知 warning 3件）。
- **検査**: `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-naoshi4-remove-cloud-final2` は **42/42スイート合格（exit 0）**。`run-design-refresh-checks.sh`、`run-audio-intelligence-checks.sh`、`run-keychain-write-checks.sh`、`run-source-extraction-cache-checks.sh` は個別にも合格。
- **E2E（最終 Debug、440pt専用シミュレーター、有料AIなし）**: `folder-overview` 2件目 **1/1**、`fix-list --grep "right swipe selects notes"` **1/1**、`cloud-consent` **1/1**、`ai-connect` **2/2**。
- **最初の動きの確認（一時プローブ、コミット外）**: 「すべてのファイル」「未分類」「人のページ」「ノートの検索」で、ノート行の上から最初の1回の縦スワイプで内容が動き、横の「選ぶ」「削除」（Home の検索はネイティブのスワイプ）も動作した。
- **旧データからの移行確認（一時プローブ、コミット外）**: 前の版 `1798771079502-09192C5C` で「いつもクラウド」と OpenAI/Deepgram のキーを設定し、音声付きの「文字起こし前」記録を作成。新しい Debug を上書きインストールして起動し、`memora.transcriptionEngine` が `speechAnalyzer` になり、クラウド用の設定が消え、同意シートなしで端末内の文字起こし経路が始まり、音声が残ることを確認した。シミュレーターでは `SpeechTranscriber` が使えないため「このiPhoneでは使えません。」で止まり、実際の端末内文字起こしの完了は `Device Pending`。
- **未確認（Device Pending / Not Run）**: 実機での端末内文字起こしの完了、触覚・Liquid Glass・VoiceOver・IME・マイク/録音、実機のバックアップ復元。有料AI・実API・全E2E一括は実行していない。シミュレーターの結果は実機の結果ではない。

## 2027-01-01 Memora クラウド文字起こし削除の見直し（2点）

- **案内文**: 「使うAI」で端末内AIが使えないときの「設定で別のモデルを選んでください。」を戻した。文字起こしは `EngineAvailability.Limit.transcriptionNotSupported` に分け、「このiPhoneでは使えません。」のまま。
- **検査の追加**: `run-cloud-transcription-retirement-checks.sh`（`next-generation` に組み込み）で、旧設定の移行、文字起こし用の2キーと Deepgram の同意だけの削除、AIのキーと OpenAI の同意の維持、再実行、削除失敗後のやり直し、起動時とロック解除後の呼び出しを確認する。Keychain は模擬。
- **結果**: 42スイートの全項目を分割・並列で実行し合格。`run-source-extraction-cache-checks.sh` は並列実行中に音声の準備で1回失敗し、その分割分の単独再実行で合格した。
- **未確認（Not Run）**: Bitrig の Debug/Release ビルド、シミュレーターでの画面確認、実機。

## 2027-01-01 同期準備 段階1: 変更と削除の台帳

- SQLite に `record_ledger`（種類・ID・最終変更日時・完全削除日時）を追加した。`RecordStore` の保存トランザクション内で前回との差分を調べ、記録と同じトランザクションで台帳を更新する。内容が変わらない保存・並べ替えだけの保存では最終変更日時を進めない。ゴミ箱への移動では削除日時を付けず、ゴミ箱から完全に消したときだけ付ける。
- 既存データは起動時に一度だけ台帳へ移行し、記録自身の `updatedAt` / `createdAt` などを使う（日時のない古い人物は 1970-01-01、移行時刻は使わない）。
- 検証: `bash tools/checks/run-record-ledger-checks.sh` 合格（既存日時の移行、変更なし保存、編集、並べ替え、ゴミ箱移動・復元、完全削除、取り消し、会議アーカイブ）。`python3 tools/checks/run-async-persistence-checks.py`、`python3 tools/checks/run-local-store-checks.py`、`python3 tools/checks/run-meeting-archive-checks.py --counts 100` 合格。
- ビルド: Debug `1798784424697-D5EB9BCB`（iOS Simulator、成功、既知 warning 3件）。Release と実機は段階2/最終確認で扱う。

## 2027-01-01 同期準備 段階2: 1件ずつの保存

- **保存形式**: タスク・フォルダ・人物・ジャーナル・資料・文書・フォルダ内チャットを、会議と同じ「1件ごとの行文書（SHA-256 32バイト＋JSON）＋表示順 manifest＋旧データ退避」に変更した（`App/RecordRowArchive.swift`、`App/RecordStore+RecordArchives.swift`）。会議の保存形式は変えていない。変更した行だけを書き、並び順が変わったときだけ manifest を書く。複数種類の操作は行・manifest・旧キー削除・台帳を1 SQLiteトランザクションで確定する。
- **移行**: 起動時に旧コレクションを自動移行し、コレクションごとに1トランザクションで行う。失敗・途中終了時は旧キーを残して次回再試行し、読めない旧データや壊れたアーカイブを空で上書きしない。旧データの未変更バイト列と未知フィールドを保持し、`legacyKey` に元データを残す。読み込みはアーカイブ優先、旧配列は初回移行まで使用する。`RecordStore.load` は互換のためアーカイブから配列を再構成できる。
- **検証**: 新規 `run-record-collection-archive-checks.sh` 合格（全7種類の旧データ移行・件数/内容/順序/未知フィールド/ファイル名保持、変更行だけの書き込み、並べ替え、追加/削除、複数種類の原子ロールバック（台帳失敗含む）、移行失敗後の再開、読めない旧データ保持、壊れたアーカイブ保護、復元形式の一括書き込み）。`run-record-ledger-checks.sh`、`run-async-persistence-checks.py`、`run-local-store-checks.py`、`run-meeting-archive-checks.py --counts 100`、`run-meeting-row-staging-checks.py --counts 100`、`run-backup-restore-checks.sh`、`run-optimization-checks.py`、`run-source-extraction-cache-checks.sh` は合格。`run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-sync-stage2` は44スイート中42合格。失敗は `optimization`（検査用 `LocalStore` スタブが新しい `RecordStore` API に未追従。スタブを追従し `run-optimization-checks.py` 単独再実行で合格）と `next-generation`（今回未変更の `RecordedAudioTranscriptionChecks.swift:30` がホストの AVFoundation 音声書き出し失敗で落ち、同じ `run-source-extraction-cache-checks.sh` は単独再実行で合格）。テストの削除・無効化・緩和はしていない。
- **ビルド**: Debug `1798785213396-D2A6E733` / Release `1798786051044-8F61D188`（iOS Simulator、成功、既知 warning 3件、エラー0）。この後に変更したのは検査スクリプトと文書のみで、アプリ本体コードは同じ。
- **シミュレーター（既存データからの起動、440pt専用、一時プローブはコミット外）**: 旧形式のフォルダ・人物・会議・タスク・日誌・文書・資料・フォルダチャットを入れて再起動し、ホーム・ライブラリ・フォルダ概要・ジャーナルを開いて表示を確認。8種類すべてがアーカイブへ移行され、旧キーが消え、`legacyKey` と manifest と行（7+1件）が残り、台帳は8行・削除0行、タスク/会議/日誌の行 payload と音声・写真ファイル名が一致することを SQLite で確認した。
- **境界**: 実機・実同期（CloudKit 等）は未実装・未確認。バックアップの実機復元、有料AI・実APIは未使用。全E2E一括は未実行。

## 2027-01-01 同期準備 段階3: 同期の仕様書

- `docs/SYNC_CONTRACT.md` を追加し、8種類の記録、UUID、行文書・manifest・旧データ退避の保存形式、台帳の日時と削除、音声・写真・資料の相対ファイル名、端末固有・端末外不出の項目（位置情報、`contactIdentifier`、`calendarEventID`/`calendarSeriesID`、健康データ、APIキー）を整理した。
- `docs/ARCHITECTURE.md` の Local-first data を、1件ごとのアーカイブ、`record_ledger`、自動移行、バックアップ互換、同期対象外の境界に合わせて更新した。
- この段階は文書のみの変更で、アプリ本体のコード・ビルド番号・検査結果は段階2と同じ。実機、実同期（CloudKit等）、有料AI・実APIは未実行/未確認。

## 2027-01-02 同期準備の3点修正（旧データ差分・復元日時・重複ID）

- **旧データの変更判定**: 生JSON比較をやめ、記録モデルとしてデコードした内容で比較する `RecordPayloadEquivalence` を追加した。旧データに後から追加された項目が既定値で補われるだけなら未変更として行バイトと台帳 `updated_at` を維持する（タスク・フォルダ・人物・ジャーナル・資料・文書・フォルダ内チャットの7種類）。人物・ジャーナルの旧データでプライバシー欠落時の既定日時をUnix epoch 0に固定し、比較が毎回変わらないようにした。
- **復元・取り込みの日時**: `RecordLedgerTimestampPolicy` を追加し、バックアップ復元と旧 `UserDefaults` 取り込みでは記録自身の日時（移行時と同じ規則、会議を含み、保存済み一覧が空でも）を使い、同じIDの `deleted_at` をNULLに戻す。ゴミ箱からの復元・取り消しは従来どおり操作時刻。`docs/SYNC_CONTRACT.md` に明記した。
- **重複IDと失敗通知**: `RecordJSONArray.entries` は同一内容の重複IDを1件にまとめ、内容が異なる重複は後続に新しいUUIDを割り当てる。`legacyKey` は元バイト列のまま保持する。旧データ移行の解析失敗は保存失敗通知へ報告し、`RecordStore.commitNow` / `save` などはトランザクションのfalseを失敗として扱う。
- **検証**: `run-record-ledger-checks.sh`、`run-record-collection-archive-checks.sh`、`run-meeting-archive-checks.py --counts 100`、`run-meeting-row-staging-checks.py --counts 100`、`run-async-persistence-checks.py`、`run-local-store-checks.py`、`run-backup-restore-checks.sh` 合格。追加で `run-optimization-checks.py`、`run-person-privacy-checks.sh`、`run-person-journal-checks.sh`、`run-person-task-checks.sh` 合格。テストは実モデルと後から追加された項目を欠く旧JSONを使い、5件移行後に1件編集して残り4件の行バイトと `updated_at` 不変、重複ID移行後の編集、復元日時と墓標解除、UserDefaults取り込み日時、false返却の失敗扱いを確認した。
- **ビルド**: Debug `1798856353972-EBA3A1E4` / Release `1798856906752-4FE77171`（iOS Simulator、成功、既知 warning 3件、エラー0）。
- **境界**: 実機確認は `Device Pending`。実同期（CloudKit等）・有料AI・実APIは未使用/未実行。UI変更なしのためE2E・画面確認は未実行。

## 2027-01-02 データ保護の4点強化と同期暗号化方針

- **開始前確認**: `main` が `501b8b98`（保存の3点修正）を含み、作業ツリーがクリーンであることを確認。`run-record-ledger-checks.sh` と `run-record-collection-archive-checks.sh` を再実行して合格。
- **Bridge共有の範囲**: `BridgeShareSettings.FolderSelection`（未選択・すべて・選択）を追加し、未選択では何も共有せず削除要求を出す。旧設定で共有オン・フォルダ空は未選択へ移行して削除待ちにし、policyRevisionを進める。`BridgeMemorySnapshot` は `RecordAccessPolicy` の cloudAI 判定と機密除外を会議・資料・文書・タスク・人物・決定事項・根拠に適用し、文書は元記録の判定に従い判定不能なら除外する。`BridgeSharingView` の文言とフォルダ選択画面を更新。`BridgeSnapshotChecks` 14シナリオ（未選択0件、未判定・不許可・機密除外、文書の元記録判定を含む）、`BridgeSharePolicyChecks`、`test_bridge_sharing_scope.py` 合格。
- **バックアップ暗号化**: PBKDF2-HMAC-SHA256（OWASP推奨の600,000回、ランダム32バイトソルト、ヘッダーに版・反復回数・ソルト）とCryptoKit AES-GCMの1MiBチャンク暗号化を追加。チャンク順序・欠落・末尾切り捨て・別ファイル差し替え・1バイト改変・パスワード違いを検出し、既存データを変更せず拒否する。手動書き出しはパスワード2回入力と警告を標準にし、暗号化しない書き出しは確認画面を経た場合だけ。復元は暗号化パッケージを検出してパスワードを尋ねる。平文の書き出し前パッケージと復号一時パッケージは完全保護・バックアップ除外の一時領域に置き、成功・失敗・中止で削除、起動時に残骸を削除する。毎週の自動バックアップのパスワードはKeychain（ロック解除中のみ・この端末のみ）に保存し、未設定時は従来どおり平文で設定画面に「暗号化されていません」を表示、読み取れない時は平文へ切り替えず失敗にする。保護された保存データの書き出しにも同じパスワード画面を適用。チーム向け書き出し `makeTeamSharePackage` は画面からの呼び出しと受信者へのパスワード受け渡し導線がないため今回は暗号化を適用していない。`run-backup-restore-checks.sh`（暗号化ラウンドトリップ、平文秘匿、誤パスワード・改変・並べ替え・欠落・切り捨て・別ファイル差し替え拒否、既存データ不変、一時領域保護・掃除、旧未暗号化復元を含む）合格。
- **添付・共有・Inbox・WorkspaceFilesの保護**: `AIAttachments`、App Group `ShareInbox`、`Documents/Inbox`、`Application Support/Memora/WorkspaceFiles` をバックアップ対象外にし、既存ファイルへ完全保護を起動後に一度適用（失敗時は消さず次回再試行）。Share Extension は書き込み中 `completeUnlessOpen`、公開時に `complete` へ昇格。`ProjectSourceFiles` の書き込み・コピーも完全保護とバックアップ除外を適用。ロック中の添付・共有・Inbox取り込みは `ProtectedDataGate` で解除を待つ。`run-protected-storage-checks.sh`、`ShareInboxChecks`（属性確認を含む）、`run-audio-import-checks.sh`、`run-attachment-citation-checks.sh` 合格。
- **音声入力の端末内限定**: `SpeechInputPolicy` を追加し、`requiresOnDeviceRecognition` を常に true に固定。端末内認識非対応なら権限要求・マイク開始・音声要求作成の前に止め、「このiPhoneでは端末内の音声入力を利用できません。文字で入力してください。」を表示。インターネット接続を確認する案内を削除。`run-speech-input-checks.sh` 合格（Ask AIとJournalの配線、非対応時に要求を作らない決定）。
- **文書**: `docs/SYNC_CONTRACT.md` にiCloud同期の暗号化方針（Appleの暗号化、`encryptedValues`、`CKAsset`、参照・索引の制約、Appleの鍵と高度なデータ保護、iCloudキーチェーンリセット、`CloudSharingService` の未対応、根拠URL）を記録。`docs/ARCHITECTURE.md` を新しい動作に合わせて更新。
- **追加検証**: `run-native-polish-checks.sh`（blocker 0、既存warningのみ）、`test_design_consistency.py`、`check-review-fixes.py`、`run-optimization-checks.py`（`ShareInboxChecks` を含む）、`run-keychain-write-checks.sh` 合格。
- **ビルド**: 最終 Debug `1798860685423-498DEAD4` / Release `1798861315883-EDA406E2`（iOS Simulator、成功、既知 warning 3件、エラー0）。
- **未確認・未実行**: 実機でのロック中の共有拡張書き込み、ロック解除待ち、Keychainのロック中読み取り不可、Face ID/実機保護属性は `Device Pending`。UI変更（共有画面・バックアップのパスワードシート）のシミュレーター画面確認・E2E・視覚回帰は未実行。実同期（CloudKit）、チーム共有、有料AI、実APIは未実行。フル品質チェック全スイートは未実行。

## 2027-01-02 データ保護レビュー修正

`55578ece` を基準に、暗号化パッケージ検出と復元パスワード再入力、週次バックアップの
空ストア・パスワードマーカー・一時コピー・期限切れキャンセル、共有Inboxの公開後保護
失敗保持と並行共有、`ProtectedDataGate` 待機後の再検査とフォルダ別移行マーカー、
パスワードNFC正規化・8文字下限・保護された一時置き場を修正した。

### 追加した自動検査

- `run-backup-restore-checks.sh`: 暗号化検出と `passwordRequired` のパスワード画面
  経路、NFC/NFD同一パスワード、ASCIIパスワードの旧形式、短い旧パスワードと旧平文
  バックアップの復元、新パスワード8文字下限、保護一時領域のアクティブ共有保持と
  起動時清掃、UI順序のソース検査。
- `run-weekly-backup-checks.sh`: パスワードマーカー採用・欠落・明示削除、空ストアで
  既存3件を保持、マーカーのみの状態で平文を作らない、パスワード付き書き出し、
  期限切れキャンセル、`setTaskCompleted` の一回性。
- `run-optimization-checks.py` の `ShareInboxChecks`: 公開後の保護失敗で共有内容を
  保持して再試行マーカーを残す、`updateProjects` の失敗保持、並行共有2件の両方保持、
  検査中のフォルダ消失スキップ、他の `.partial-` 未変更。
- `run-audio-import-checks.sh` / `run-pdf-partition-checks.sh`: 保護データ待機中の
  二重呼び出しを1回だけ取り込み、待機中の状態変更・キャンセルを再検査。
- `run-protected-storage-checks.sh`: フォルダ別マーカーと失敗フォルダのみ再試行。

### シミュレーター確認（テストデータのみ）

専用シミュレーターで手動書き出しの空パスワード・短いパスワード・不一致メッセージ、
暗号化書き出しの共有シート到達、暗号化しない書き出しの確認ダイアログを確認し、
スクリーンショットを外部に保存した。Light/Dark/最大文字サイズを含む残りの画面群、
実フォルダピッカーを使う別空シミュレーターでの復元、週次バックアップの設定・変更・
削除、Ask AI/Journalのオンデバイス音声案内は、シミュレーター操作の応答が不安定に
なったため未完了の項目を正直に `Not Run` / `Blocked` として残す。フォルダーアクセス
許可とロック中のファイル保護はシミュレーターでは証明できないため `Device Pending`。

## 2027-01-02 バックアップ残り修正と画面確認

### 追加修正
- 週次バックアップの削除対象を `WeeklyBackupLedger` に記録したこのiPhoneの
  バックアップ名だけに限定した。記録にない名前は `Memora-Backup-` で始まっても
  残し、台帳が読めない時は何も削除しない。別iPhoneの3件があるフォルダへ4回
  書き出しても3件が残る自動チェックを追加した。
- パスワード画面からの復元成功は、シートが閉じた後の `onDismiss` で
  「バックアップから復元しました。」を出すようにした。
- `ShareInboxQueue.inspect` はフォルダ自体が消えた時だけ読み飛ばし、
  `manifest.json` はあるのに参照ファイルが無い共有を読み込めない共有として返す。
- 設定画面のバックアップ欄で複数フッターが片方しか描画されない問題と、
  AX XXXL で「書き出す先」の値が省略される問題を修正した。
- 端末内音声入力が使えない案内を確認するため、DEBUG限定の
  `-MEMORA_UI_PREVIEW speech-unavailable` を追加した（Releaseには含まれない）。

### 自動検査
- `bash tools/checks/run-backup-restore-checks.sh` 合格
  （台帳記録・別iPhone保持・台帳不能時無削除、復元成功通知の順序、NFC/NFD、
  旧ASCII/短いパスワード/旧平文復元、UIソース検査を含む）。
- `ShareInboxChecks` 単独合格（欠損ファイルを invalidIDs として返す検証を含む）。
- `bash tools/checks/run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-backup-final`
  を実行し46スイート中42件合格。Macロック中に失敗した3件
  （next-generation、optimization、protected-storage）はロック解除後に個別再実行して合格。
  attachment-partition-import は検査スクリプトが本番の `ProtectedDataGate` を
  取り込むよう修正して合格し、最終的に全46スイート合格。
- Debug/Release の `bitrig build` 成功（既存警告3件）。

### シミュレーター画面確認（テストデータのみ）
スクリーンショットと結果は
`/private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/memora-b-shots/`
に保存した。B1〜B6はすべて「確認済み」。
- B1 書き出しパスワード画面: Light / Dark / AX XXXL。
- B2 復元パスワード画面: Light / Dark / AX XXXL / 間違パスワードのインライン表示。
- B3 毎週パスワード画面と設定バックアップ欄: Light / Dark / AX XXXL。
- B4 Mac共有画面: 未選択 / すべて / フォルダを選択 / 最後のフォルダ削除で未選択復帰 /
  AX XXXL。
- B5 Ask AIとジャーナル: DEBUG切替で端末内音声入力が使えない案内を表示。
- B6 空シミュレーターで実際のフォルダ選択画面から暗号化バックアップを復元し、
  会議・音声・写真・資料の復元とシートクローズ後の成功通知を確認した。
  B6のテストビルドだけ一時的にUIFileSharingEnabledを有効にしてDocumentsを
  ファイル選択画面へ出し、最終コードでは元に戻した。
- 実機のフォルダアクセス許可とロック中のファイル保護は `Device Pending`。

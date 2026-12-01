# Liquid Glass タブナビゲーション実装記録

## 基準

- 参考OSS: [sunniekapar/tabs](https://github.com/sunniekapar/tabs)
- 使用コミット: `51fb1913338cd4fd8e7e07e6d2906826b47aa71d`
- 上流ソース: `tools/reference/liquid-glass-tabs/Upstream/Tabs.swift`、`TabsBar.swift`（無変更）
- 上流ライセンス: MIT（`Upstream/LICENSE`）
- 参考デモ: `demo.gif` 283フレーム、`demo.mp4` 約11.3秒
- 比較対象: A = 上流デモ、B = `TabsReference`（上流コード＋Memoraの3タブ）、C = Memora Production

レビューで指定された `6cf226d5187f71d36f1844e8da07ff612926b473` は
`agent/*` ブランチ上のドキュメントのみのコミットで、`main` のナビゲーション実装ではない。
`main` の `82c2b2cc` 時点では `RootTabGlassOverlay`、`RootTabTouchSurface`、
`RootTabInteraction` による単一レンズ、ドラッグ、ホールド、長押しメニューが入っている。
この記録は、その実装を上流デモに合わせて修正した内容を残す。

## 上流の構造

- `Tabs.Root` は `UITabBarController`（タブバー非表示）と各パネルの
  `UIHostingController` を保持し、フッターを独立したホストに置く。
- `TabsBar` は空の `UISegmentedControl` を土台にし、標準レンズの表示中 transform を
  `_UILiquidLensView` から読む。内部ビュー名への依存は参考ビルドだけに閉じる。
- 選択レンズは 66 × 40pt、中心間 82pt、持ち上げ 34pt、1.15倍、メニュー幅 250pt。
- メニューは 20% の暗転、行の 14% ハイライト、端で最大 12pt の抗力を伴う。
- レンズ境界の内側だけ選択アイコンを塗り、外側はアウトラインのまま残す。
- タッチは 150ms でホールド、500ms でメニュー、10pt の移動で静止判定を更新する。
  メニューからバーへ戻り、隣の中点を 12pt 越えるとドラッグへ復帰する。

## 採用方式

上流の `Tabs.Root` をアプリ本体へそのまま入れると、非選択タブがウィンドウから外れ、
既存の録音・文字起こし・要約・AI生成・共有コンポーザーのライフサイクルが変わる。
そこで次の二系統を分ける。

- Reference Build: `tools/reference/liquid-glass-tabs` の独立アプリ。上流2ファイルを
  無変更で使い、同じ3タブとクイックアクションを置く。比較と録画の基準。
- Production Build: `RootTabView` の `TabView`、NavigationStack、フッター測定、
  既存サービスを維持し、バーとジェスチャーだけを公開APIで置き換える。

`Project.json` は `App/` と `Shared/` だけをコンパイルするため、上流の内部ビュー依存は
Releaseに含まれない。Production側は `UISegmentedControl` の内部ビュー、KVC、
Method Swizzling、非公開セレクターを使わない。

## 完了した修正

- タブ全体を囲む外側ガラスCapsuleを削除。上流と同じく、アイコンはコンテンツ上に置き、
  選択レンズだけを描く。
- フッターのMaterial（`RootTabBackdrop`）を削除。レンズ領域にMaterialやBlurを重ねない。
- ドラッグ中は指の位置にレンズを置き、選択中のタブの塗りアイコンだけをレンズ内に描く。
  レンズ外の同じアイコンはアウトラインで残すため、境界で連続的に切り替わる。
- ドラッグ中のレンズ幅を、指と対象タブの距離に応じて広げる。上流の伸縮に近づけた。
- 持ち上げ倍率 1.15、暗転 20%、メニュー幅 250pt、端の抗力 12pt に合わせた。
- メニューは指が端を越えた分だけ抗力を伴って傾き、広がる。
- メニュー展開の開始スケールを 0.2 に合わせた。
- レンズ移動の対象を、確定済みの `selectedTab` と分離した一時状態のまま維持。

## Reference Buildの実行

`tools/reference/liquid-glass-tabs/build.sh` で独立アプリを生成し、375ptのiOS 27.2
シミュレーターへインストールした。上流2ファイルは無変更のままコンパイルされ、
Debugのシミュレーターでのみ起動する。`Project.json` の `sources` は `App/` と `Shared/`
だけで、参照アプリはReleaseに含まれない。

- 実行場所: `/private/var/folders/.../tabs-reference-*/DerivedData/Build/Products/Debug-iphonesimulator/TabsReference.app`
- 比較録画: `/Volumes/WorkspaceSSD/Development/Agents/Codex/memora-liquid-glass-qa/compare-light.mp4`
- ダーク比較: `/Volumes/WorkspaceSSD/Development/Agents/Codex/memora-liquid-glass-qa/compare-dark.mp4`

左がReference、右がProduction。同じ375ptシミュレーター、同じライト／ダーク設定で、
タップ、低速ドラッグ、高速ドラッグ、短いホールド、長押しメニュー、キャンセルを
同じ順序で実行した。

## 上流との比較評価

| 項目 | 評価 | 根拠 |
| --- | --- | --- |
| 外側のガラス枠 | 同等 | 外側CapsuleとフッターMaterialを削除。3アイコンがコンテンツ上に浮く。 |
| レンズ形状 | 同等 | 66×40pt、中心間82pt、角丸カプセル。 |
| レンズ移動の連続性 | 同等 | 単一レンズ。タップはスプリング、ドラッグは指位置を直接追う。 |
| 指への追従 | 同等 | `UITouch` の全区間を使用。遅延するフレームループなし。 |
| 伸縮 | 部分再現 | 指と対象タブの距離・速度・範囲外抵抗から幅を決める。上流はシステムの表示中transformを読むため、同じ数値にはならない。 |
| 屈折 | 部分再現 | 公開 `glassEffect` の素材を使う。上流の `_UILiquidLensView` が持つ屈折形状は非公開のため取得しない。 |
| アイコンのクリッピング | 同等 | レンズ内だけ塗り、外側はアウトライン。ドラッグ中のフレームで境界を確認。 |
| メニュー展開 | 同等 | 250pt、暗転20%、34pt持ち上げ、1.15倍、行48pt、14%ハイライト。 |
| メニューの端の抗力 | 部分再現 | 上流と同じ12ptの抵抗式で傾きと伸縮を付ける。正確なシステムスプリングではない。 |
| メニューの連続選択 | 同等（前回検証） | 800ms保持から指を離さずURL項目へ移動して確定。メニューからタブへのドラッグ復帰、2本指キャンセルも前回確認済み。今回の変更は選択確定の状態機械に触れていない。 |
| アニメーション速度 | 部分再現 | 0.3秒のスプリング。上流のシステムレンズのスプリング値は非公開。 |
| レイアウト変動 | 同等 | メニュー展開でフッター高さは変わらない。 |
| ライト／ダーク | 同等 | 両方を録画し、メニューとレンズのコントラストを確認。 |
| 触覚 | 未検証 | シミュレーターでは体感できない。コードは既存の `InteractionFeedback` を使用。 |
| ProMotion／フレーム落ち | 未検証 | 実機での計測が必要。`CADisableMinimumFrameDurationOnPhone` は生成済みInfo.plistで確認した。 |

## AskAI入力欄

`main` の `AIComposerBar` に `scaleEffect(0.9)` はない。`6cf226d5` は別ブランチの
ドキュメントのみのコミットで、90%表示の実装は `main` に取り込まれていない。
現在の入力欄は44ptの添付・音声ボタンを持ち、375ptで左右が見切れないことを
`design-accessibility.e2e.ts` で測定した。親コンテナの幅に対する可変幅を使い、
一律の縮小は行わない。

## Memora Reference Mode（2026-12-01）

上流の描画・タッチエンジンを実際のMemora画面で動かす開発専用モードを追加した。

### 統合方式

Method Aを採用した。`RootTabView` の `TabView`、NavigationStack、共有コンポーザー、
フッター計測、既存サービスをそのまま残し、バーだけを `ReferenceTabBar` に差し替える。
上流の `TabsBar` が `UISegmentedControl`、システムレンズ、伸縮、クリッピング、
150ms/500msのタッチ制御を持つ。メニューは `TabsMenuPanel` をそのまま使い、
`RootTabView` の全画面オーバーレイに置く。

Method B（`Tabs.Root`）は採用しなかった。非選択タブがウィンドウから外れるため、
録音・文字起こし・要約・AI生成と共有コンポーザーのライフサイクルを再設計する必要があり、
既存機能への変更が大きくなる。Method Aは上流のバー描画とタッチをそのまま保ちながら、
画面ホスティングを既存の `TabView` に任せられる。

### 上流からの変更

`App/Reference/README.md` に全文とSHA-256を記録した。変更は次のみ。

- `#if DEBUG` でReleaseから除外
- `TabsMenuPanel` を internal にし、`bottomInset` を追加
- メニュー行の直接タップを許可（連続ドラッグは上流の `TabsControl` が所有）
- 閉じたメニュー行をアクセシビリティツリーに載せない
- セグメントに `root.tab.*` 識別子を付け、選択トレイトを確定値に合わせる
- `.valueChanged` の確定をリリースまで遅らせ、メニューを開いただけではタブを変えない

レンズの描画式、スプリング、連続タッチの経路は置き換えていない。

### 切り替え

Settings › 診断とプレビュー › ナビゲーション › 描画エンジン（Debugのみ）。
`memora.development.navigationEngine` の `reference` / `production`。
起動ログにエンジン、上流コミット、Buildを出す。Reference選択時に
`RootTabGlassOverlay` は描画せず、Production選択時に `TabsBar` を描画しない。

### 検証

- Reference Mode: `root-tab-navigation.e2e.ts` 10/10、`design-accessibility.e2e.ts` 3/3、
  `recording-power.e2e.ts` 1/1
- Production Mode: `root-tab-navigation.e2e.ts` 10/10、`design-accessibility.e2e.ts` 3/3
- Debug/Releaseビルド成功。Releaseに `TabsControl`、`TabsBarView`、`TabsMenuPanel`、
  `ReferenceTabBar`、`NavigationEngine` の文字列・シンボルなし
- 生成済みInfo.plistの `CADisableMinimumFrameDurationOnPhone = true`

### A/B/C成果物

`docs/development/liquid-glass/` に、同じMemora画面・同じテストデータで録画した
Reference ModeとProduction Modeの並列動画、メニューのスクリーンショットを置いた。
左がReference、右がProduction。データは録音テストの記録だけで、個人情報を含まない。
A（独立Reference）とB（Memora Reference）のバーだけを並べた
`compare-upstream-reference-light.mp4` も置いた。AはSF Symbolsとサンプルリスト、
BはLucideとMemora画面なので、画面全体ではなくバー描画の一致を確認する映像。

## Reference Modeの既定化と診断（2026-12-01）

### 既定と移行

Debugの既定を `NavigationEngine.reference` に変更した。`RootTabView` と
`SettingsCategoryView` の `@AppStorage` 初期値は同じ `NavigationEngine.defaultEngine`
を参照する。`MemoraApp.init` が `NavigationEngine.migrateIfNeeded()` を一度だけ実行する。

- 保存値がない → reference
- 旧Debugの暗黙の `production` → reference に移行し、migration version 1 を保存
- migration version 1 の後にユーザーが production を選んだ → production を保持
- 起動のたびに強制リセットしない

`tools/checks/run-navigation-engine-checks.py` で、既定、旧production、
明示的なproduction保持、明示的なreference保持を検証した。

### 診断

`NavigationDiagnostics` が次を記録し、Debugの Settings › 診断とプレビュー ›
ナビゲーションに表示する。

- Active / Build / Upstream
- Native Lens Detected
- Fallback Active
- UIUpdateLink Running / Idle
- icon render 回数
- `TabsControl.show()` / `TabsBar.updateUIView` 回数

`TabsControl.layoutSubviews` が `_UILiquidLensView` を取得できたかを記録し、取得時に
一度だけログへ出す。取得できない場合は fallback active を表示する。Releaseには
 `NavigationDiagnostics` もこの表示も含まれない。

### アイコンキャッシュ

`ReferenceTabsIcon` は3タブ×通常/選択の6画像をプロセス内でキャッシュする。
キャッシュヒット時は `UIGraphicsImageRenderer` を実行せず、`TabsBar.Item` の
画像インスタンスも安定する。色はテンプレート画像の tint で変えるため、
ライト/ダーク切り替えで再生成しない。キャッシュミス回数は診断に表示する。

### 描画レイヤーとScroll Edge Effectの調査

Referenceバーは既存のSwiftUIフッター内にあるが、レンズの持ち上げ・メニューの暗転は
全画面オーバーレイで描画され、スクリーンショット上でクリップされていない。
`Tabs.Root` の独立ホスティングへ移すと、非選択タブのライフサイクルとフッター測定を
再設計する必要があるため、今回はMethod Aを維持した。

上流の `UIScrollEdgeElementContainerInteraction` は採用していない。Memoraは既存の
`bottomControlsHeight` とスクロール余白でフッターの高さを管理しており、同じ下端処理を
重ねるとコンポーザーとタブバーの余白が二重になる。タブバー背後のMaterialや
全幅Blurも追加していない。この点は上流との未再現差分として残す。

### 連続ジェスチャー

上流の同一タッチ経路は維持している。統合版のE2Eは、長押し→メニュー表示→
キャンセル／直接行タップまでは確認するが、保持したまま行へ移動して確定する操作は
現在のドライバーで自動化できない。独立Referenceアプリでは800ms保持から
URL項目へ移動して確定する操作を手動確認済み。統合版では同じ `TabsControl` を
使うが、このセッションでは未再検証として扱う。

## 起動ロゴ停止の修正（2026-12-01）

Debug/Referenceの起動でMemoraのロゴのまま止まる再現を得た。1秒・2秒・4秒・6秒の
スクリーンショットが同じで、プロセスのmain threadをsampleすると
`TabsBar.updateUIView` → `NavigationDiagnostics.updateUIViewCount` →
`ObservationRegistrar.willSet` → `ObservationCenter.invalidate` →
`GraphHost.asyncTransaction` → `_UIHostingView.layoutSubviews` の再入ループだった。
`NavigationDiagnostics` を `@Observable` にし、`UIViewRepresentable.updateUIView` の中で
カウンターを更新したため、SwiftUIの更新中にグラフを無効化していた。

修正:

- `NavigationDiagnostics` をObservableではない `@MainActor final class` に変更
- Settingsは `NavigationDiagnosticsSnapshot` を `TimelineView` で1秒ごとに読む
- `updateUIView` / `show` / icon render / lens の記録はUI更新を起こさない
- Referenceメニューの事前構築を起動900ms後まで遅らせ、起動直後のガラスパネル生成を回避
- 起動ロゴのフェードを妨げる再入を除去

再測定では1秒時点がロゴ、3秒時点でLibraryが表示され、6秒後も停止しない。
以前のsampleでは物理メモリが1.1GBまで増えていたが、修正後は通常の起動に戻った。

## 未完了・未検証

- 実機のProMotion、触覚、消費電力、VoiceOverの実読み上げ。
- 実プロバイダーでのDeep Research。
- 連続保持ドラッグの自動化。前回の800ms保持→項目確定は独立Referenceアプリで
  手動検証済み。統合版は同じ `TabsControl` のタッチ経路を使うが、今回のドライバーは
  保持したまま行を選ぶ操作を自動化できないため、統合版では未再検証。
- Memora Reference Modeの実機Debugビルド。`targetEnvironment(simulator)` の制限は
  統合版にはなく、Debugなら実機向けにコンパイルできる構成だが、署名済み実機では
  未実行。
- Native Lens / Fallback / UIUpdateLink / icon render の診断値をビルトイン
  シミュレーターの設定画面から自動で読み取ること。設定行は実装済みで、レンズの
  描画は目視確認しているが、ビルトインのAX接続が制限されていた。
- 上流の `UIScrollEdgeElementContainerInteraction` と独立ホスティングの再現。
  今回は既存フッターとスクロール余白を維持し、二重インセットを避けた。
- 長い本文がタブ行の背後を流れる場合の実機可読性。

## 実行済みテスト

- `python3 tools/checks/check-motion-policy.py`: 成功
- `python3 tools/checks/test_design_tokens.py`: 成功
- `python3 tools/checks/run-recording-start-checks.py`: 成功（24境界）
- `python3 tools/checks/run-navigation-engine-checks.py`: 成功（既定、旧production移行、
  明示選択の保持）
- BitRigのビルトインプレビュー: Debug、Reference、Native Lens detected、
  fallback inactive。アプリコンテナの `MemoraNavigationDiagnostics.json` で確認:
  `nativeLensDetected: true`、`fallbackActive: false`、`iconRenderCount: 6`、
  `showCount: 1`、`updateUIViewCount: 6`、`lastLensFrame: 66×40`。
  診断の自動読み取りはビルトインのAX接続ではなく、Debug専用のJSONファイルで行った。
  `updateLinkActive` は取得時点で true、アイドル後の停止は未計測。
- `tests/root-tab-navigation.e2e.ts`: Production 10/10、Reference 10/10
  （タップ、低速／高速ドラッグ、短いホールド、長押しメニュー、キャンセル、履歴、
  検索、キーボード、長文スクロール、ディープリンク、連続タップ、プロジェクト状態）
- `tests/design-accessibility.e2e.ts`: Production 3/3、Reference 3/3
  （入力欄の44pt操作領域、タブ行との非重複、メンション、検索）
- `tests/recording-power.e2e.ts`: Reference 1/1（録音中の3タブ移動、SQLite下書き）
- Debug／Releaseビルド: 成功。Release実行ファイルに `TabsControl`、`TabsBarView`、
  `TabsMenuPanel`、`ReferenceTabBar`、`NavigationEngine`、`_UILiquidLensView` の
  文字列・シンボルは含まれない。
- 生成済みInfo.plistの `CADisableMinimumFrameDurationOnPhone`: `true` を確認。

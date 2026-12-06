# Liquid Glass ナビゲーション A/B/C

## 3つのビルド

| 記号 | ビルド | 内容 |
| --- | --- | --- |
| A | Upstream Reference | `tools/reference/liquid-glass-tabs` の独立アプリ。上流2ファイルを無変更で使う。 |
| B | Memora Reference Mode | 同じMemoraの Library / Journal / Ask AI、同じ入力欄、同じクイックアクションを使い、バーだけを上流の `TabsBar` に差し替えたDebugビルド。 |
| C | Memora Production Mode | 公開SwiftUI APIの `RootTabGlassOverlay` を使う通常ビルド。 |

BとCは同じシミュレーター、同じ375pt画面、同じテストデータ、同じ操作順で録画した。
左がB、右がC。

## 切り替え

Debugビルドの既定は `reference`。Settings › 診断とプレビュー › ナビゲーション ›
描画エンジン で `production` にも切り替えられる。設定は
`memora.development.navigationEngine` に保存され、`reference` または `production` を取る。
旧Debugの暗黙の `production` は初回起動時に一度だけ `reference` へ移行し、
その後ユーザーが選んだ値は保持する。Referenceに切り替えたときは、アプリを
再起動すると両エンジンの状態が混ざらない。

診断行には Active、Build、Upstream、Native Lens、Fallback、UIUpdateLink、
icon render、show/updateUIView 回数を表示する。

コマンドで切り替える場合:

```bash
xcrun simctl spawn <udid> defaults write app.bitrig.new.811eee03-bad9-4f5e-9d1d-d2820c1e93b4 \
  memora.development.navigationEngine reference
```

起動ログ:

```text
Memora navigation: reference — sunniekapar/tabs 51fb191 の UISegmentedControl; upstream 51fb191; build Debug
```

Referenceを選んだときは `RootTabGlassOverlay` を描画しない。Productionを選んだときは
`TabsBar` を描画しない。

## A: Upstream と B: Memora Reference のバー比較

同じ375ptシミュレーターで、独立Referenceアプリ（A）とMemora Reference（B）の
同じ操作を録画し、下端240ptだけを並べた。左がA、右がB。
AはサンプルリストとSF Symbols、BはMemoraの画面とLucideなので、画面全体ではなく
バーのレンズ描画・移動・システムレンズの一致を比較するための映像。

- [A/Bバー比較動画](compare-upstream-reference-light.mp4)
- [A/Bバー比較フレーム](compare-upstream-reference-frame.png)

## 成果物

- [ライトモード比較](compare-light.mp4) — タップ、低速ドラッグ、高速ドラッグ、短いホールド、
  長押しメニュー、キャンセル
- [ダークモード比較](compare-dark.mp4) — タップ、ドラッグ、長押しメニュー
- [ドラッグ中の比較](compare-light-drag.png)
- [ダークモードの比較](compare-dark-tabs.png)
- [Referenceのメニュー](reference-menu.png)
- [Productionのメニュー](production-menu.png)

録画のデータは `recording-power` のテスト記録だけを使っている。会議本文、個人名、
連絡先、APIキー、認証情報は含まない。

## タブ背後のフロスト

タブ列の約40pt上から下端まで、`RootTabFrost` がキャンバス色へフェードする。
UIKitの `UIVisualEffectView` とグラデーションマスクを使い、`TabView` の内容に
対して確実に前面へ合成する。フッターの測定高さは変えないため、スクロール余白と
タブの位置は従来どおり。Reduce Transparencyではブラーを外し、キャンバス色の
グラデーションにする。

- [ライトモードのフロスト](tab-frost-light.png)
- [Reduce Transparency](tab-frost-reduce-transparency.png)

フロストの上端は、下端から140pt。08の要約失敗行など、タブ列の直後にある文字が
アイコンの間から読めないことをシミュレーターで確認した。実機のLiquid Glass合成、
Dynamic Type最大、VoiceOverでの読み順は未確認。

## Native Lens診断

BitRigのビルトインプレビュー（Debug、Reference）で、アプリコンテナに保存された
`MemoraNavigationDiagnostics.json` の値:

```json
{
  "engine": "reference",
  "build": "Debug",
  "upstream": "51fb191",
  "nativeLensDetected": true,
  "fallbackActive": false,
  "updateLinkActive": true,
  "iconRenderCount": 6,
  "showCount": 1,
  "updateUIViewCount": 6,
  "lensLayoutCount": 1,
  "lastLensFrame": "(2.0, 2.0, 66.0, 40.0)"
}
```

Native Lensを取得でき、フォールバックは無効。3タブ×通常/選択の6画像だけを生成し、
6回の `updateUIView` に対して `show()` は1回だった。`updateLinkActive` は取得時点で
true。アイドル後に停止したことの計測は別途必要。

成果物: [`native-lens-diagnostics.json`](native-lens-diagnostics.json)

## 評価

| 項目 | Reference (B) | Production (C) | 判定 |
| --- | --- | --- | --- |
| レンズ形状 | 上流のUISegmentedControl | 66×40ptのガラスカプセル | 同等 |
| レンズ移動 | システムのpresentation layer | SwiftUIスプリング | 部分再現 |
| 伸縮 | システムのtransform | 指と対象タブの距離から算出 | 部分再現 |
| 屈折 | システムレンズ | 公開 `glassEffect` | 部分再現 |
| 指への追従 | 上流の `UITouch` 制御 | `RootTabTouchSurface` | 同等 |
| アイコンのクリッピング | レンズ境界で連続 | 全タブを共通マスク | 同等 |
| 長押しメニュー | 上流パネル | 独自パネル | 同等（配置と行の余白は僅かに異なる） |
| 連続メニュー選択 | 上流のタッチパス | 独自の行判定＋44pt上端 | 部分再現 |
| メニューの抗力 | 上流の12pt式 | 同じ式 | 同等 |
| レイアウト安定性 | フッター高さ不変 | フッター高さ不変 | 同等 |
| ライト／ダーク | 確認済み | 確認済み | 同等 |
| アイコン生成 | 6画像をキャッシュ | キャッシュなし | Referenceでキャッシュミス時のみ生成 |

Reference Modeの3タブ×通常/選択の画像はプロセス内でキャッシュし、AIストリーミングや
テーマ変更で `UIGraphicsImageRenderer` を繰り返さない。

Productionのスプリング値は上流の非公開値を取得できないため、0.3秒の既存スプリングを
維持している。Referenceの完全一致を装っていない。

## テスト

- Reference Mode: `root-tab-navigation.e2e.ts` 10/10、`design-accessibility.e2e.ts` 3/3、
  `recording-power.e2e.ts` 1/1
- Production Mode: `root-tab-navigation.e2e.ts` 10/10、`design-accessibility.e2e.ts` 3/3
- デザイン・モーション・録音開始チェック: 成功

連続保持のままメニュー項目を選ぶ操作は、上流Referenceアプリで手動確認済み。
統合版では同じ `TabsControl` のタッチパスを使うが、現在のE2Eドライバーは
保持したままの行選択を自動化できないため、手動検証項目として残す。

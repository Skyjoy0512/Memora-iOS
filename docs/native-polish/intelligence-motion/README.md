# Intelligence Motion / B — Flow 証跡 — 2026-12-29

対象実装の詳細・参考比較・ロールバックは
[`docs/INTELLIGENCE_MOTION_REPORT.md`](../../INTELLIGENCE_MOTION_REPORT.md) を参照。
このディレクトリの画像・録画は、Mac上のiOS Simulator（375 pt = iPhone SE 3rd
generation、393 pt = iPhone 15 Pro、440 pt = iPhone 18 Pro Max）で取得した。
Ask AI本番画面の背景フックは承認後に有効化済み
（`FeatureFlags.isIntelligenceMotionEnabled = true`）。

2026-12-29 に朝やけパレットの本番Ask AI画面を7状態・Light/Dark・3幅で取り直し、
旧ブルー期の画像・コンタクトシート・録画は削除して置き換えた。このディレクトリに
青系オーロラの画像は残っていない。

## 設定

- `recommended-configuration.json`: 推奨初期値（`IntelligenceMotionConfiguration()` の出力）。
- Light: colors `#F8B488/#F0A3AE/#FCD8A0/#CDB9E8`, intensity 0.86,
  saturation 1.0, brightness 1.0, contrast 1.0, verticalExtent 0.55,
  horizontalDistribution 0.5, fieldPosition 0.42, diffusion 0.45。
- Dark: colors `#874736/#733853/#966A33/#443F73`, intensity 0.90,
  saturation 1.02, brightness 1.10, contrast 1.03, verticalExtent 0.57,
  horizontalDistribution 0.52, fieldPosition 0.40, diffusion 0.48。
- 2026-12-28: 朝やけのパレットへ更新。光の場は画面の下から立ち上がり、
  上へ向かって消える（高さ・速さ・動きは従来どおり）。端末に保存された
  旧ブルーのパレットは、ほかの値を手で調整していないものだけ新色へ移行する。
  オーロラ表示中は質問欄・下のメニュー・答えの補足の薄い灰色を `textPrimary`
  に切り替え、ぼかしは Ask AI でオーロラが出ている間だけ地の色を弱める。

## ファイル

### 本番Ask AI画面（42枚）

`aurora-{state}-{appearance}-{width}.png`:

- `state`: `thinking` / `keyboard` / `work` / `answering` / `finishing` /
  `idle` / `collapsed`
- `appearance`: `light` / `dark`
- `width`: `375` / `393` / `440`

| 状態 | 内容 |
| --- | --- |
| `thinking` | 質問送信後、`考えています` と停止ボタンが出ている Thinking。下部の色面が質問欄とメニューのうしろから上がり、上端は背景へ溶ける |
| `keyboard` | Thinking のまま質問欄にフォーカスし、ソフトウェアキーボードを表示した状態。キーボードとオーロラ・下のメニューの重なりを確認 |
| `work` | Thinking のまま先頭の切替を `ワーク` にした状態。セグメントの文字・背景・タブバーの可読性を確認 |
| `answering` | 回答本文が届き始めた Streaming。本文表示中は色の強度を抑制する |
| `finishing` | 回答が終わり `isAIChatResponding` が false になった直後、退出アニメーションの途中で停止した状態 |
| `idle` | 何も処理していない Ask AI。色面なしの完全モノトーン |
| `collapsed` | 長い回答を下までスクロールし、本文が上部ヘッダーの下を通った状態。ヘッダーはページと同じ色で本文を隠し、下の端だけ短くぼかす |

### 一覧シート・録画・設定

| ファイル | 内容 |
| --- | --- |
| `states-contact-light.png` / `states-contact-dark.png` | 上記42枚から作った一覧（行 = 375/393/440 pt、列 = 7状態） |
| `lifecycle-light.mp4` / `lifecycle-dark.mp4` | DEBUG専用 Motion Lab の lifecycle シナリオ（Idle → 入場 → Thinking → Streaming → 終了・退出）を2026-12-29の朝やけパレットで再録画したもの |
| `recommended-configuration.json` | 推奨設定のJSON（Labの出力形式） |

## 取得方法

- 本番Ask AIの `aurora-*.png` は、通常のルート画面で
  `-MEMORA_UI_PREVIEW askai-motion-{idle,thinking-frozen,answering-frozen,finishing-frozen,long-frozen}`
  を指定して取得した。確認用の会話は `ContentView` のDEBUGフィクスチャが
  メモリ上だけに置き、`conversationPersistenceReady` を一時停止してSQLite等へ
  保存しない。実SearchViewの背景・ヘッダー・既存の停止ボタン・RootTabBar・
  コンポーザーが表示されている。
- 写真の再現性のため、DEBUGフックは `RootTabView` で状態開始から2秒後に
  `intelligenceMotion.pause()` を呼び、`thinking` / `answering` / `long` は
  そのフレームで止める。`finishing` は `isAIChatResponding = false` にして
  360ms 後に停止し、退出途中のフレームを残す。`idle` は色面を出さない。
- `keyboard` は Simulator のソフトウェアキーボードを有効
  （`HardwareKeyboardLastSeen = false`）にし、Thinking 中に質問欄をタップして
  キーボードを出した状態で取得した。
- `work` は Thinking 中に `ワーク` セグメントをタップした状態。
- `collapsed` は長文の `askai-motion-long-frozen` を上へスワイプして最後まで
  スクロールし、本文がヘッダーの下を通過した状態で取得した。
- 撮影は 2026-12-29 の Debug ビルドで行った。Release の動作は同一ソースの
  Release ビルドで別途確認し、DEBUG専用のプレビューフックや Lab は含まれない。
- `lifecycle-*.mp4` は DEBUG専用 Motion Lab の
  `MEMORA_UI_PREVIEW=intelligence-motion-lab`, `MEMORA_MOTION_LAB_CLEAN=1`,
  `MEMORA_MOTION_LAB_SCENARIO=lifecycle` で、初期状態をモノトーンの終了画面に
  したうえで Thinking → Streaming → 終了・退出を進めた録画を
  `xcrun simctl io recordVideo` で保存した。実機のGPU計測・音声・触覚を
  証明するものではない。
- 実機GPU/フレーム時間・バッテリー・熱は未測定。Time ProfilerのSimulator
  プロセスCPUとMetal System Traceの記録結果はレポート§8に境界付きで記載。

## 確認

- 375/393/440 pt × Light/Dark の42枚で、色面が画面下部から上がり上端が背景へ
  溶けること、ヘッダー・本文・質問欄・タブバー・キーボード上の可読性が保たれること、
  `work` 切替と `collapsed` スクロール後も同じ規則が守られることを目視確認した。
- 2026-12-29 昼、Ask AI ほか手作りヘッダーに `MemoraHeaderCover` を入れた最終版で
  42枚と一覧2枚を撮り直した。`keyboard` と `collapsed` で本文が「Ask AI」の題名・
  日付・時計の後ろに重ならないこと、色面がヘッダー下で四角く切れないこと、
  何も動かしていない状態で見出しの下に線や色の段が出ないことを確認した。
- `thinking` / `answering` / `finishing` / `idle` は視覚回帰の固定基準
  `qa-ask-thinking-*` / `qa-ask-answering-*` としても393ptで比較する。
- `idle` は完全モノトーン、`answering` は Thinking より色が弱まり、`finishing` は
  赤いエラー発光ではなく既存の退出フェードだけになる。
- 旧ブルー期の Lab 調整シート・キャンセル後・Reduce Motion 静止画・継続
  Thinking 抜粋は、朝やけ再取得セットに置き換えたため削除した。Reduce Motion の
  色面なし挙動は既存の実装・ホスト検査・シミュレーター設定で継続確認している。

## Anti-slop / 品質ゲートの判断

- `IntelligenceMotionBackdrop.swift` の `.ignoresSafeArea()`（detector warning
  `safe-area-off`）は、ページ背景をステータスバーまで連続させるための意図的な
  フルブリードであり、`MemoraPalette.background` は全画面、朝やけの色面は
  画面下部から上へ非対称フェードして、上端に矩形境界を作らない。
- 2026-12-29 の `run-native-polish-checks.sh` は blocker 0（検出器全体: 105 findings /
  0 blockers / 36 warnings / 69 accepted exceptions、UI警告は既存の記録済み例外）。
- 新しいユーザー向けコピーは追加していない（DEBUG Labの操作名のみ）。
  日本語UIコピー監査は blocker 0 / warning 0（deslop-ja advisory 16件）。
- Light/Dark、375/393/440の通常Dynamic Type画面を確認。AX XXXLの専用検証・
  レイアウト調整は未実施（Labは既存Ask AIコンポーネントとnative Formを使用する）。
- これらは Mac 上の iOS Simulator の証跡であり、実機の色・輝度・GPU温度・
  視覚効果を保証しない。実機検証は `Device Pending`。

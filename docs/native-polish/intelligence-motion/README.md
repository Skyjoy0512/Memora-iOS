# Intelligence Motion / B — Flow 証跡 — 2026-12-15

対象実装の詳細・参考比較・ロールバックは
[`docs/INTELLIGENCE_MOTION_REPORT.md`](../../INTELLIGENCE_MOTION_REPORT.md) を参照。
このディレクトリの画像・録画はすべて **DEBUG専用 Motion Lab** を
Mac上のiOS Simulator（iPhone 13 mini class 375 pt、Figma 393 pt、
iPhone 18 Pro Max 440 pt）で起動して取得した。Productionフラグはfalseのまま。

## 設定

- `recommended-configuration.json`: 推奨初期値（`IntelligenceMotionConfiguration()` の出力）。
  録画・スクリーンショットはこの設定、Light/Dark各Scheme、60fpsで取得した。
- Light: colors `#699CF5/#AB91E6/#82CAE3/#EDB8C2`, intensity 0.86,
  saturation 1.0, brightness 1.0, contrast 1.0, verticalExtent 0.55,
  horizontalDistribution 0.5, fieldPosition 0.42, diffusion 0.45。
- Dark: colors `#214299/#57338C/#1F667D/#75384F`, intensity 0.90,
  saturation 1.02, brightness 1.10, contrast 1.03, verticalExtent 0.57,
  horizontalDistribution 0.52, fieldPosition 0.40, diffusion 0.48。

## ファイル

| ファイル | 内容 |
| --- | --- |
| `light-thinking-375.png` / `dark-thinking-375.png` | 375 pt、Thinking（問い合わせ中・停止ボタン表示） |
| `light-streaming-375.png` / `dark-streaming-375.png` | 375 pt、Streaming（本文到着・色の強度を低下） |
| `light-thinking-393.png` / `dark-thinking-393.png` | 393 pt、Thinking |
| `light-thinking-440.png` / `dark-thinking-440.png` | 440 pt、Thinking |
| `light-lab-inspector-375.png` / `dark-lab-inspector-375.png` | DEBUG Labの調整シート（Light/Dark） |
| `light-cancelled-375.png` | キャンセル後。色・赤いエラー発光なし、既存の停止メッセージのみ |
| `reduce-motion-light.png` | SimulatorのOS Reduce Motion設定を有効にしたThinking画面。色面なし |
| `lifecycle-light.mp4` / `lifecycle-dark.mp4` | 各12秒、Idle→Entering→Thinking→Streaming→Exiting→Idle |
| `lifecycle-contact-light.png` / `lifecycle-contact-dark.png` | 上記録画の1秒ごとの上部抜粋（0〜11秒） |
| `thinking-contact-light.png` | 15秒連続Thinking録画の0/3/6/9/12/14秒の上部抜粋 |
| `thinking-contact-dark.png` | 12秒連続Thinking録画の0/2.5/5/7.5/10/11.5秒の上部抜粋 |
| `recommended-configuration.json` | 推奨設定のJSON（Labの出力形式） |

## 録画のタイミングと評価

- `lifecycle-*.mp4` はLabのDEBUG環境フック
  （`MEMORA_UI_PREVIEW=intelligence-motion-lab`, `MEMORA_MOTION_LAB_CLEAN=1`,
  `MEMORA_MOTION_LAB_SCENARIO=lifecycle`）で、初期状態をモノトーンの終了画面にした
  うえで 0.6s entry → 2.4s Thinking → Streaming → exit 0.9s を順に進めた。
  録画はアプリ起動後に開始しているため、動画内の時刻は画面表示からの相対値。
  実際の指タップではなく、DEBUGフックによる状態遷移である。
- 15秒/12秒のThinking録画は `MEMORA_MOTION_LAB_SCENARIO=thinking`。
  抜粋フレームで色の重心・広がりがゆっくり変化し、短周期の往復・点滅・
  独立した円・ネオン・境界の帯が見えないことを確認した。
- `reduce-motion-light.png` はSimulatorの
  `com.apple.Accessibility ReduceMotionEnabled` を1にして撮影後に0へ戻した。
  色面・Shader更新は表示されず、モノトーンと既存の状態行だけになる。
- 実機GPU/フレーム時間・バッテリー・熱は未測定。Time ProfilerのSimulator
  プロセスCPUとMetal System Traceの記録結果はレポート§8に境界付きで記載。

## Anti-slop / 品質ゲートの判断

- `IntelligenceMotionBackdrop.swift` の `.ignoresSafeArea()`（detector warning
  `safe-area-off`）は、ページ背景をステータスバー・上部ヘッダーまで連続させる
  ための意図的なフルブリードであり、`MemoraPalette.background` と上部の
  非対称フェードが画面端に矩形境界を作らないことをスクリーンショットで確認した。
- それ以外の新規warning/blockerはなし（検出器全体: 101 findings / 0 blockers /
  26 warnings / 75 accepted exceptions。既存warningに上記1件のみ追加）。
- 新しいユーザー向けコピーは追加していない（DEBUG Labの操作名のみ）。
  日本語UIコピー監査は2,659 strings / 0 blockers / 0 warnings / 10 advisory。
- Light/Dark、375/393/440の通常Dynamic Type画面を確認。AX XXXLの専用検証・
  レイアウト調整は未実施（Labは既存Ask AIコンポーネントとnative Formを使用する）。

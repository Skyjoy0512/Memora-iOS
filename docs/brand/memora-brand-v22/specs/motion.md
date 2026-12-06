# Memora Motion Atlas v1.5 — design review only

基準: v0.7〜v1.4、Playful Assembly の geometry.json（v0.9 ZIPからそのまま抽出）。既存ワードマークには触れない。現行コード調査の基準は f8362113（2026-12-02 JST、前回レビュー）。今回リポジトリは再取得・変更していない。移行指示ではない。録音UIは保留。

## Motion candidates

| ID | Meaning | Atlas duration | In-app candidate / boundary |
|---|---|---:|---|
| assemble | 新規断片が増える | 780ms | 保存成功後の行追加に限り 180–280ms の簡潔な変化。本文を自動で開かない。3つの原本は静止。大きな演出はギャラリーでのみ。 |
| retrieve | 取得済みの情報を取り出す | 940ms | 参照確定後、実際のソース行や引用へ 180–350ms の強調。原本を移動・消去しない。未取得の出典を描かない。 |
| synthesize | 情報片を知性の造形に変える | 1680ms | LP・ブランドギャラリー・初回の任意演出専用。AI進捗のメタファーに転用しない。 |
| reframe | 同じ素材を新しい構図に再構成 | 1880ms | LP・ポスター・カバーのアート専用。正式ロゴの代替にはしない。 |

Synthesis の4キーフレーム: 0% 縦に4本の帯 / 28% 左右に分離 / 70% 輪郭変形 / 100% 正式シンボルに収束。画面上で形が衝突する当初案を修正した。全フレームの完全な美的評価を保証するものではない。

## Geometry
- 基準SVGは v0.9 の4色4パス。変形中は各輪郭96点の弧長サンプルを用い、中心化・RMS正規化の後、巡回位相と向きを比較して整列。Catmull–Rom による閉じた3次ベジェ近似で描画。
- 変形の開始・終了は元のSVGパスを使用。正式シンボルでは形状・色・原点を変更しない。
- 補間係数: minimum jerk `10t^3 − 15t^4 + 6t^5`。オーバーシュートなし。各区間の端で速度・加速度が0になる。連続輪郭の近似誤差や位相・曲率を実機で再評価する。
- motion-reference.json はローカルブラウザで生成された座標、テンプレート、トラック、キーフレーム。変形中の座標はアンカー基準。`motion-engine.js` は参照コードでありSwiftUI用コードではない。
- 400×230 はスタディの座標空間。ブランド表示の寸法であり、インラインUIの固定寸法ではない。

## Semantic boundary (candidate, no migration request)

| 現行コード上の参照先 | 視覚設計 |
|---|---|
| MemoraSymbol / MemoraBrandTokens | 正式シンボルを安定した原本として維持。幅・高さは用途別に比較。 |
| MemoraThinkingIndicator / ThinkingTraceView | 待機は静止候補。実際に検索状態があれば状態文を更新。承認待ちでは無限演出を停止。 |
| AIResponseText / ProjectChatWaitingStatus | 本文到着を遅延させない。受信済み回答を再演出しない。 |
| AgentActivityView / AgentApprovalCard | 実行と承認、成功と失敗を区別。 |
| ProjectSourceRow / CaptureOutcome | imported/duplicate/refused を区別。保存確定前に追加完了演出を出さない。 |

上記の名前は前回コードレビューの参照先。イベント名は設計上の意味であり、新規APIの定義ではない。実行・認可・保存・RAG・録音のロジックをモーションから変更しない。

## Runtime constraints for review
- 一回の確定イベントにつき一回の演出。繰り返しはデモの明示操作のみ。Reduce Motion時は終了フレーム。手動スクラブは比較用途として許可。
- 選択切替・中断・非表示・バックグラウンドで再生を停止する。HTMLではvisibilitychange/IntersectionObserverの停止処理を実装。ネイティブでの検証は別途。
- インライン20–28ptでは微細な輪郭変形より可読性優先。大きいブランド演出を入力欄や回答行に持ち込まない。
- 状態の更新をアニメーション終了に依存させない。ソース権限、エラー、中断、保存などの状態を偽装しない。
- ネイティブでの描画性能、バッテリー、VoiceOver、SwiftUI実機の検証は未実施。正式採用には審査が必要。

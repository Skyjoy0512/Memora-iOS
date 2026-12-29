# Memora — Intelligence Motion / B — Flow 実装レポート

2026-12-15（2026-12-16 本番反映） / branch `main`（実装開始時点 `30f951151934933f527cf85dd649bb7c3976aafb`）

通常のMemoraはモノトーンのまま保ち、Ask AIが実際に処理している間だけ画面の下部（質問欄とメニューのうしろ）に朝やけの色が立ち上がる。処理が終われば背景色へ戻る。色と出る場所は2026-12-28に更新した（旧: 上部に青系）。
色彩が現れる **B — Flow** を、SwiftUI + Metal Shaderでネイティブ実装した。
ユーザー承認を受け、Ask AI本番画面へ反映済み
（`FeatureFlags.isIntelligenceMotionEnabled = true`）。確認用の
**Intelligence Motion Lab** は `#if DEBUG` のみに含まれる。フラグをfalseへ
戻せば、本番画面は即座に従来のモノトーン背景へ戻る。

## 1. 既存コードの調査結果

- Ask AI画面は `App/SearchView.swift`。会話は `ScrollView` + `LazyVStack`、
  上部ヘッダーは `AskAIHeader` を `safeAreaInset(edge: .top)` に置き、
  背景は `MemoraPalette.background`。発言・回答は `AIMessageView` が
  `AIUserMessageView` / `AIResponseText` / `ThinkingTraceView` を組み合わせる。
- Ask AIの入力は `QuickAIComposer` → `AIComposerBar`。回答中は停止ボタンと
  既存の `ThinkingTraceView` / `ConversationStatusLine` が処理状態を伝える。
- 処理状態は `MemoraModel.isAIChatResponding` と最後のassistantメッセージの
  `isThinking` / `text` / `agentSteps`、`pendingAgentApproval`・
  `pendingAgentQuestions`、`webResearchBusyIDs`（`WebResearchReport.Status`）に現れる。
  `CloudAgentSession` は `CloudTurnStreaming` から `onText` で本文を流し、
  `AgentConversationLoop` はツール実行を `agentSteps` で記録する。
- 既存の待機表示はモノトーンの `MemoraThinkingIndicator` と
  `ConversationStatusLine`。新しい動きでこれらを置き換えず、意味は既存UIが担う。
- デザインモーションは `MemoraMotion` に集約され、Reduce Motionを各モディファイアで
  参照する。Ask AIは `#if DEBUG` の確認画面を
  Settings › 診断とプレビュー › 状態と復旧UIを確認（`StateGalleryView`）に持つ。
- 既存の Metal Shader / `.metal` ファイルはなかった。Xcode 27.3では
  `MetalToolchain` が未導入だったため、検証時に `xcodebuild -downloadComponent
  MetalToolchain` で27C47を導入した。ランタイム依存やパッケージ追加はない。
- 保護対象（モノトーン通常画面、Liquid Glass、RootTabBar、composer、既存の
  ローディング表示、Figmaで承認済みの画面、Privacy/BYOK/Bridge境界）は変更していない。

## 2. 参考Shaderの比較結果

参照した資料と確認範囲:

| 資料 | 確認した内容 | 結果 |
| --- | --- | --- |
| [Illustrating the Gemini App](https://design.google/library/gemini-ai-visual-design) | グラデーションを「objectnessではなくenergy」として扱い、方向性・柔らかさ・思考中の流動を意図する設計思想 | 内容を確認 |
| [The Next Interface](https://design.google/library/the-next-interface-gemini) | 有機的な動き、一定の型に押し込まない表現、抑制の重要性 | 内容を確認 |
| [Meet Neural Expressive](https://www.youtube.com/watch?v=fQqDN-3dfB4) | oEmbedでタイトル「Meet Neural Expressive, the new visual language for the Gemini app.」を確認。動画本体の視聴・文字起こし取得はしていない | 動画は未視聴と明記 |
| [60fps.designの記事](https://60fps.design/shots/google-gemini-response-gradient-animation) | AI活動中に背景が藍→緑→琥珀へ滑らかに遷移する雰囲気、ヘッダーの輝度が馴染む点の記述 | 内容を確認 |
| [Android Authorityの記事](https://www.androidauthority.com/google-gemini-new-voices-3668567/) | 思考中にGeminiアプリ内でグラデーションカラーが現れる新UIの報道 | 内容を確認 |
| [Foil Shaders](https://github.com/reidbarber/foil-shaders) `8d567db89d7b991d6ee55b675d4830ed4297191f` | `MeshGradient.metal` / `GrainGradient.metal` / `Common.h` | Apache-2.0 |
| [Paper Shaders](https://github.com/paper-design/shaders) `0b37965274993bdc37217cdb70bbbed6360a3b40` | `mesh-gradient.ts` / `grain-gradient.ts` / `shader-color-spaces.ts` / `shader-utils.ts` | Apache-2.0 |
| [paper-shaders-swift](https://github.com/AndreFrelicot/paper-shaders-swift) `5908eea66236137645cd3f86c80200f43e1f7a19` | Swift/Metal移植 `MeshGradient.swift` のuniform構成 | Apache-2.0 |
| [BottomGradientShader](https://github.com/radiofun/BottomGradientShader) `ab2f9da657d14e9d631ddccd02ac07326aa65a05` | `BottomAmbientShader.metal` のlayer合成・下側の光源表現 | MIT |
| [Aurora](https://github.com/tornikegomareli/Aurora) `a3f9296a1e7744529b69d8a9f9e360bf3c8c81bf` | `AuroraGlow.metal` のApple Intelligence風グロー | ライセンス記載を確認できず不採用 |

**確認できたアルゴリズム:**

- **Mesh Gradient（Paper / Foil）**: 最大10色の色点を `getPosition(i,t)` で
  サイン・コサインの軌道に動かし、歪みとスワールを掛けたUVとの距離の
  `pow(dist, 3.5)` の逆数で重み付けする。色はRGBAのまま加算平均し、
  grain mixer/overlayを任意で加える。少ない計算で有機的な色面を作れるが、
  色点ごとの強い凝集とswirl/distortionは独立した光の塊に見えやすく、
  既存プリセットの色・形もMemoraの静かな画面には合わないと判断した。
- **Grain Gradient（Paper / Foil）**: wave / dots / truchet / corners / ripple /
  blob / sphere の図形形状を選び、simplexノイズ・fBm・ノイズテクスチャで
  粒状に崩す。色は線形前のRGBAをそのまま順にmixし、背景とpremultiplied
  alphaで合成する。表現力は高いが、今回の仕様ではフィルムグレインや
  目立つ粒状動画は対象外であり、形状プリセットも不要。**流用していない。**
- **Paperの色空間ユーティリティ**: `shader-color-spaces.ts` に
  sRGB→linear、linear→OKLab、OKLCHのhue混合が定義されている。
  グラデーションShader本体は生のRGBAを混ぜているため、Memoraでは
  色混合をOKLabに置き換える方針の参考にした。
- **BottomGradientShader**: `SwiftUI::Layer` をサンプルする下側の発光。
  画面下部専用で、フルスクリーンのオフスクリーンlayerを使うため、
  B — Flowの上部限定・`colorEffect`方式には採用していない。
- **Aurora**: Apple Intelligence風の外周グロー。ライセンスを確認できなかったこと、
  方向性が今回の禁止事項（Apple Intelligence風ボーダー）と逆であるため不採用。

**自前実装の比較と選定:**

| 候補 | 検討結果 |
| --- | --- |
| Continuous Color Field + Anisotropic Gaussian Field（採用） | 4つの広い異方性ガウス場を正規化して連続場にする。独立した円や光源ではなく「空間全体の色の連続変化」として読める。境界が出ない。Shaderは `colorEffect` のみでオフスクリーン不要 |
| Mesh Gradient（プリセット流用） | 色点の局在・swirlで塊が見えやすく、プリセット依存になるため不採用（考え方のみ参考） |
| Temporal Noise / Grain Gradient | 目立つ粒子・フィルムグレインは仕様外。時間変化するnoiseを色面に使わず、後段の静的なDitheringだけに限定 |
| AngularGradient回転 / RadialGradient移動 | 明示的な禁止事項。採用しない |
| Linear RGB補間 | 実装は単純だが、知覚的な明度が揃わず濁り・白飛び側へ寄りやすい。例: Blue `#699CF5` と Rose `#EDB8C2` の中間は linear `#BBABDD` / OKLab `#AEACDE`、Deep Blue `#214299` と Muted Rose `#75384F` は linear `#583D7B` / OKLab `#524275` で、OKLabの方が明度・彩度のバランスが安定する |
| OKLab混合（採用） | Light/Darkの4色をCPUでOKLabへ事前変換し、Shaderでは重み付き平均→彩度/明度/コントラスト調整→1回だけlinear sRGBへ変換。色の濁りや白飛びを抑えつつ、GPU負荷はOKLab変換1回/画素に抑える |
| Domain Warping | 低周波のvalue noiseとゆっくりしたドリフトを最大 `0.065 * domainWarp` のUV変位に留める。渦・波線・輪郭の揺れは見せない |
| Premultiplied Alpha合成 | 背景色を `MemoraPalette.background` から実行時に解決し、linear lightで `field * coverage + base * (1 - coverage)` として合成。最終alpha=1でページ背景と完全一致 |
| Dithering | 三角分布の静的ノイズ（時間依存なし）。coverageに連動させ、背景へ溶け切る下端では振幅0にして境界を作らない。既定は `0.25 * 0.85/255` の微弱値 |

外部OSSのコード・プリセット・アセットは同梱していないため、追加のランタイム依存や
ライセンスファイルは不要。参照記録は `docs/THIRD_PARTY.md` に残した。

## 3. 採用アルゴリズムと選定理由

- 4つの場（Blue / Lavender / Cyan / Rose）を、左右非対称の基準位置
  `(0.53,0.28) / (0.23,0.27) / (0.77,0.46) / (0.91,0.15)` に置く。
- 各場は独立した異なる周波数の2成分ドリフト（x/y）、異なる周期の角度回転、
  異方性sigmaの呼吸を持つ。単一周期の左右往復や全体点滅はない。
- 各画素で低周波domain warpを掛けた正規化座標 `p` から、4場の
  異方性ガウス重み `exp(-0.5 * q) * paletteWeight` を計算し、重み和で正規化する。
  常に重みの凸結合なので、色の境界や独立した円が生じない。
- Lightは `#F8B488 / #F0A3AE / #FCD8A0 / #CDB9E8`、Darkは
  `#874736 / #733853 / #966A33 / #443F73`（朝やけの色。2026-12-28更新）を初期値とし、別々の
  Scheme設定（色強度・彩度・明度・コントラスト・縦の広がり・左右分布・中心位置・拡散）を持つ。
- OKLabで混合後、彩度 → コントラスト（0.62基準）→ 明度の順に調整し、
  linear sRGBへ変換してclampする。
- マスクは `verticalScale = mix(0.36, 1.0, spreadEase) * (0.94 + 0.06 sin(...))`
  を使い、`yEff = uv.y / verticalScale` の `1 - smoothstep(0,1,yEff)` で
  下から上へ非対称に減衰させる。光源は画面のいちばん下で最も濃く、
  質問欄とメニューのうしろから上がり、上端は必ず0になって背景色と一致する。
- roseの重みは `0.58` と低く抑えている。
- GPU処理は画面下部 `verticalExtent`（Light 0.55 / Dark 0.57）の矩形だけ。
  SwiftUIの `TimelineView` は小さな背景リーフだけを毎フレーム更新し、
  チャット本文・スクロール・入力欄は再描画しない。`SwiftUI::Layer` を
  使う `layerEffect` やオフスクリーン合成は使わない。

## 4. B — Flowのネイティブ実装

主要な新規ファイル:

- `App/IntelligenceMotionConfiguration.swift`: JSON互換の設定、Light/Dark別Scheme、
  値域検証・clamp、entry 0.6s / exit 0.9s / streaming 0.38 / 60fps初期値。
- `App/IntelligenceMotionActivity.swift`: `idle / thinking / streaming`。
- `App/IntelligenceMotionColorMath.swift`: sRGB↔linear↔OKLab変換、hex解析。
- `App/IntelligenceMotionShaderPalette.swift`: OKLab+重みの4色uniform生成。
- `App/IntelligenceMotionTimeline.swift`: 純粋な決定論的エンベロープ
  （Phase / Ramp / Snapshot、enter/exit/streaming/再入・pause shift）。
- `App/IntelligenceMotionController.swift`: `@Observable @MainActor` の状態管理。
  1つのcleanup Taskだけをexit末尾に予約し、Idleでは描画を残さない。
  速度変更時はシェーダークロック位相を保ち、streaming強度のライブ変更は
  0.25sで追従する。
- `App/IntelligenceMotionShader.metal`: `[[stitchable]] half4 intelligenceFlow(...)`。
  上記の連続色場・OKLab・premultiplied合成・静的ditherを実装。
- `App/IntelligenceMotionView.swift`: 背景リーフ。Idle / 非表示 / バックグラウンド /
  Reduce Motionでは `TimelineView` もShaderも生成せず背景色のみ。
  低電力モードでは30fpsへ自動cap。`shader.dithersColor = false` で自前制御。
- `App/IntelligenceMotionBackdrop.swift`: 画面背景と下部リーフの配置。
  `allowsHitTesting(false)` / `accessibilityHidden(true)`。Reduce Motionでは
  `.idle` を適用。
- `App/AskAIProcessingState.swift`, `App/MemoraModel+IntelligenceMotion.swift`:
  実際のAsk AI状態を解決。reasoningとrunning中の `agentSteps` は
  `.thinking`（toolExecution）、承認・質問待ちと本文の純粋なstreamingは
  `.streaming`（強度低下）、idleは `.idle`。既存UIの状態は削除・置換していない。
- `App/RootTabView.swift`: 共有 `IntelligenceMotionController` を保持し、
  Ask AIタブへ渡す。（2026-12-16追記: 当初の `protectsStatusBar` 条件は
  後に廃止し、ルートの不透明ステータスバー用ストリップ自体を全画面から
  削除した。Ask AIの色面と通常画面のナビゲーションバー材質は、どちらも
  ステータスバーまで途切れずに連続する。）
- `App/SidebarContainer.swift`: 当初 `protectsStatusBar`（既定true）を追加
  していたが、現在は不透明ストリップを持たない。スクロール本文は
  NavigationStackのセーフエリア内に留まり、ステータスバーには各画面の
  システムマテリアルが連続する。
- `App/SearchView.swift`: `FeatureFlags.isIntelligenceMotionEnabled` がtrueのとき
  `IntelligenceMotionBackdrop` を既存背景へ差し込む。タブ・モーダル・検索・
  履歴などで隠れている間は `isIntelligenceMotionVisible` がfalseになり描画停止。
- `App/FeatureFlags.swift`: `isIntelligenceMotionEnabled = true`（承認後反映）。
- `App/ContentView.swift`: 本番背景フックの確認用にDEBUG限定の
  `askai-motion-idle` / `askai-motion-thinking` / `askai-motion-streaming`
  フィクスチャを追加。会話は永続化を一時停止してメモリ上だけに置き、
  SQLite・バックアップ・実会話へ書き込まない。

## 5. DEBUG専用Motion Lab

遷移: Settings › 診断とプレビュー › 状態と復旧UIを確認 ›
「Intelligence Motion Lab（B Flow）」。`fullScreenCover` で既存Ask AIと同じ
`AskAIHeader` / `AIMessageView`（`AIUserMessageView`・`AIResponseText`・
`ThinkingTraceView` を含む）/ `AIComposerBar` / `MemoraPalette` /
`IntelligenceMotionBackdrop` / typography / readingWidth / spacingを使い、
架空の会話だけを差し替える。実際の会話モデル・SQLite・外部送信は使わない。

- 操作: Play / Pause / Restart / Thinking開始 / Streaming開始 / Thinking終了 /
  キャンセル / 初期値に戻す / JSONの出力と復元。
- Light / Dark、30fps / 60fps、Motion Speed、Color Intensity、Saturation、
  Brightness、Contrast、Vertical Extent、Horizontal Distribution、
  Color Field Position、Diffusion、Domain Warp、Dithering、Entry Duration、
  Exit Duration、Streaming Intensityをリアルタイム変更可能。
- Pauseはエンベロープとシェーダークロックを凍結し、静的1フレームだけ描画。
- JSONは `schemaVersion: 1`、両Scheme・全パラメーターを含み、値域外・不正hex・
  未対応versionを拒否する。コピー・共有・貼り付け復元に対応。
- Labファイル（`IntelligenceMotionLab*.swift`, `IntelligenceMotionJSONView.swift`,
  `IntelligenceMotionLabSliderRow.swift`, `IntelligenceMotionLabStage.swift`）は
  すべてファイル全体を `#if DEBUG` で囲む。ProductionのReleaseビルドでは
  `strings` でLab固有文字列が含まれないことを確認した。

## 6. プレビュー

全証跡は `docs/native-polish/intelligence-motion/` に保存している。
2026-12-29 に朝やけパレットの本番Ask AI画面を7状態・Light/Dark・375/393/440 ptで
取り直し、旧ブルー期の画像・コンタクトシート・録画は削除して置き換えた。
同日昼、手作りヘッダーがスクロール本文に重なる問題を `MemoraHeaderCover` で直した
最終Debugビルドで42枚と一覧2枚を撮り直した。`keyboard` と `collapsed` でも本文は
「Ask AI」の題名・日付・時計の後ろに重ならず、オーロラの色面はヘッダー下で
四角く切れず、静止時の見出し下に線や色の段は出ない。

- **本番Ask AI画面（実SearchView + RootTabBar + composer）**:
  `aurora-{state}-{appearance}-{width}.png` の42枚。
  `state` = `thinking`（Thinking・停止ボタン）、`keyboard`（質問欄フォーカス＋
  ソフトウェアキーボード）、`work`（チャット/ワーク切替をワークに）、
  `answering`（Streaming・本文到着中で色を抑制）、`finishing`（応答終了直後の
  退出途中）、`idle`（完全モノトーン）、`collapsed`（長文を下までスクロールし、
  本文が上部ヘッダーの下を通過した状態）。`appearance` = `light` / `dark`、
  `width` = `375` / `393` / `440`。
  `-MEMORA_UI_PREVIEW askai-motion-*` のDEBUGフィクスチャで取得し、確認用の
  会話はメモリ上だけに置いてSQLiteへ保存しない。決定論のため Thinking /
  Answering / Long は開始2秒後に `intelligenceMotion.pause()`、Finishing は
  `isAIChatResponding = false` の360ms後に停止する。ヘッダー、本文、Liquid Glass、
  タブバー、停止ボタン、既存の待機表示を維持したまま確認した。
- **一覧シート**: `states-contact-light.png` / `states-contact-dark.png`
  （行 = 375/393/440 pt、列 = 上記7状態を42枚から縮小して並べたレビュー用）。
- **ライフサイクル録画**: `lifecycle-light.mp4` / `lifecycle-dark.mp4`
  （DEBUG専用 Motion Lab の
  `MEMORA_UI_PREVIEW=intelligence-motion-lab`, `MEMORA_MOTION_LAB_CLEAN=1`,
  `MEMORA_MOTION_LAB_SCENARIO=lifecycle` を `xcrun simctl io recordVideo` で録画。
  モノトーンの終了画面から入場 → Thinking → Streaming → 終了・退出）。
  録画は状態をDEBUGフックで進めており、実際の指タップの代わりではない。
- **推奨設定のJSON**: `recommended-configuration.json`。

**目視品質レビュー（シミュレータ、375/393/440、Light/Dark、7状態42枚）:**

- 独立した円・ぼかし玉・過剰な発光・ネオン・虹色の外周・波線は見えない。
- 左右非対称で画面の下に色彩が集まり、上へ向かって既存背景色へ滑らかに消える。
  ヘッダーやユーザーバブルとの間に矩形境界や不自然な帯は見えない。
- Lightは朝やけの淡いPeach/Rose/Rose-Gold/Lavender、Darkは深い
  朝やけのTerracotta/Plum/Ochre/Indigoが沈み込む低輝度の雰囲気で、単純な色反転ではない。
- Thinking の質問欄・下のメニュー・答えの補足は `textPrimary` に切り替わり、
  キーボード表示中の `keyboard`、`ワーク` 切替の `work`、長文をスクロールした
  `collapsed` でも文字・セグメント・タブの可読性が維持される。
- Answering は Thinking の強度から滑らかに低下し、Finishing は赤いエラー発光を
  使わず背景へ溶ける。Idle は色面を出さず完全モノトーンになる。
- 実機GPU/フレーム時間・発熱・電池・実機の色は未測定（`Device Pending`）。
  Android Gemini実機との並べ替え比較動画は用意できていない。

## 7. ライフサイクル動作確認

- **Idle**: 連続描画なし。背景のみ、モノトーン、既存の待機・結果表示はそのまま。
- **Entering (0.6s)**: 送信開始で強度0→1、spread 0.18→1。下部中央寄りから
  下・左右へ色面が広がる。`lifecycle-light.mp4` の連続フレームと
  `aurora-finishing-light-393.png` 付近の退出フレームで確認。
- **Thinking**: 4場の重心・sigma・角度・domain warpが独立速度で連続変化。
  ツール実行中も `.thinking` を維持し、再入場やリセットをしない。
- **Tool Execution**: runningの `agentSteps` は `.thinking` を維持。
  Web検索中も維持し、writing中のみ `.streaming` へ低下。
- **Streaming**: 本文到着と推論が並行する間はrunning stepを優先して
  `.thinking` を維持。純粋なstreaming・承認待ちでは約0.6秒で
  `streamingIntensity` 0.38へ低下し、作業が再開すれば現在値から戻る。
- **Exiting (0.9s)**: 終了・キャンセル・失敗は同じビジュアルエンベロープで
  背景へ溶け、赤色発光は使わない。完了後はcleanup Taskが1回だけIdleに戻し、
  `TimelineView` を破棄する。
- **State Transition Safety**: 短い応答は到達値から退出し、瞬間的な点灯をしない。
  退出中の再Thinkingは現在の強度・spreadから連続復帰。連続送信で
  `motionAnchor` をリセットしない。画面非表示・バックグラウンドは
  `scenePhase`/`isVisible` で描画停止。Reduce Motionは色面を出さない。
  旧ブルー期のReduce Motion静止画・Lab調整シート・キャンセル静止画・継続
  Thinking抜粋は朝やけ再取得セットに含めず削除した（実装は変更していない）。
- 数値検証: `tools/checks/IntelligenceMotionChecks.swift` が
  JSONラウンドトリップ、OKLab往復、enter 0.6s / exit 0.9s、streaming減衰、
  tool継続、短時間完了の連続性、キャンセル=終了の同一性、再入場、
  pause/resume、速度変更、controller cleanupを検証して通過。
  構造ガード `tools/checks/test_intelligence_motion_presentation.py` は9テスト通過。

## 8. パフォーマンス検証結果

- 設計: 下部 `verticalExtent` の背景リーフだけを描画。GPUはMetal Shaderの
  `colorEffect` のみで、layerEffect/オフスクリーン/フルスクリーンBlurなし。
  チャット本文・スクロール・入力欄は同じ更新サイクルで再描画しない。
  Idle・非表示・バックグラウンド・Reduce Motionで描画停止。
  低電力モードでは30fpsへ自動cap。60fps/30fps切替をLabに用意。
- **実機GPU/フレーム時間は未測定**（この環境には実機接続・device provisioningがない）。
  以下はMac上のiOS Simulatorプロセスに対する実測であり、実機GPU値ではない:
  - `xcrun xctrace record --template 'Metal System Trace' --device <Simulator UDID>
    --time-limit 8s --attach <Memora PID>` を実行し、8.696sのtraceを取得。
    SwiftUIの描画がSimMetalHost側で行われるため、Memoraプロセスの
    `metal-shader-profiler-interval` は空で、per-frame GPU時間・device FPSは
    取得できなかった。数値の推測は行わない。
  - Time Profiler（Mac上のSimulatorプロセスのCPU使用率、10msサンプル、
    5〜6秒）: Thinking 60fps平均10.58%（中央値10%、p95 30%、最大60%）、
    Idle平均0.24%（中央値0%、p95 0%、最大40%）。30fps設定時は平均7.30%
    （中央値0%、p95 30%、最大70%）。これはホストSimulatorのCPU値であり、
    端末のGPU電力・体感フレームレート・熱特性の代わりではない。
- コールドビルドではなく、Xcode 27.3 / iPhone 13 mini simulator class /
  iOS 27.2 SDKで検証。実機でのInstruments計測、30fps/60fpsの実機体感比較、
  低電力モード実機切替は未実行（§13）。

## 9. 推奨パラメーター

初期値は `recommended-configuration.json` と一致し、Labからいつでも
初期値へ戻せる。画面録画と対応付けるためLabの「JSONの出力と共有」で
同じ形式を保存できる。

| 項目 | Light | Dark |
| --- | ---: | ---: |
| colors | `#F8B488`, `#F0A3AE`, `#FCD8A0`, `#CDB9E8` | `#874736`, `#733853`, `#966A33`, `#443F73` |
| colorIntensity | 0.86 | 0.90 |
| saturation | 1.00 | 1.02 |
| brightness | 1.00 | 1.10 |
| contrast | 1.00 | 1.03 |
| verticalExtent | 0.55 | 0.57 |
| horizontalDistribution | 0.50 | 0.52 |
| fieldPosition | 0.42 | 0.40 |
| diffusion | 0.45 | 0.48 |

共通: `motionSpeed=1.0`, `domainWarp=0.34`, `dithering=0.25`,
`entryDuration=0.6`, `exitDuration=0.9`, `streamingIntensity=0.38`,
`frameRate=60`。Light/Darkは別々に調整・保存され、単純な反転ではない。

## 10. 変更ファイル一覧

既存ファイル変更:

- `App/FeatureFlags.swift`: `isIntelligenceMotionEnabled = true`（承認後反映）
- `App/RootTabView.swift`: 共有controller保持、SearchViewへの受け渡し
  （2026-12-16追記: 旧ステータスバー保護切替は廃止）
- `App/SidebarContainer.swift`: 不透明ステータスバーストリップは削除し、
  各画面のシステムマテリアルをそのまま連続させている
- `App/SearchView.swift`: フラグ付き背景フック、可視状態判定
- `App/StateGalleryView.swift`: DEBUG Labへの導線（fullScreenCover）
- `App/ContentView.swift`: DEBUG preview起動フック
  （`intelligence-motion-lab` / `askai-motion-idle` / `askai-motion-thinking` /
  `askai-motion-streaming`）
- `tools/checks/run-design-refresh-checks.sh`: 新テストを追加
- `docs/THIRD_PARTY.md`: 参考資料・ライセンス記録
- 追加: `tools/checks/IntelligenceMotionChecks.swift`,
  `tools/checks/test_intelligence_motion_presentation.py`
- 追加ドキュメント: `docs/INTELLIGENCE_MOTION_REPORT.md`, `docs/native-polish/intelligence-motion/*`

新規実装ファイル（Ask AI本番画面で使用。フラグfalseで背景のみ即時無効化）:

- `App/AskAIProcessingState.swift`
- `App/MemoraModel+IntelligenceMotion.swift`
- `App/IntelligenceMotionActivity.swift`
- `App/IntelligenceMotionConfiguration.swift`
- `App/IntelligenceMotionColorMath.swift`
- `App/IntelligenceMotionShaderPalette.swift`
- `App/IntelligenceMotionTimeline.swift`
- `App/IntelligenceMotionController.swift`
- `App/IntelligenceMotionShader.metal`
- `App/IntelligenceMotionView.swift`
- `App/IntelligenceMotionBackdrop.swift`

新規DEBUG専用ファイル（ファイル全体 `#if DEBUG`）:

- `App/IntelligenceMotionLabStage.swift`
- `App/IntelligenceMotionLab.swift`
- `App/IntelligenceMotionLabConversation.swift`
- `App/IntelligenceMotionLabInspector.swift`
- `App/IntelligenceMotionLabSliderRow.swift`
- `App/IntelligenceMotionJSONView.swift`

## 11. ビルド・テスト結果

- **Debug build**: `bitrig build -configuration Debug -destination
  'generic/platform=iOS Simulator'` 成功（既存のAppIntents metadata警告1件のみ）。
- **Release build**: `bitrig build -configuration Release -destination
  'generic/platform=iOS Simulator'` 成功（同じ既存警告1件のみ）。
  Releaseの `Memora` バイナリを `strings` で検査し、`Thinking開始` /
  `Streaming開始` / `Motion Lab` / `IntelligenceMotionLab` は0件。
  Debug専用LabがReleaseへ露出しないことを確認。
- **Design refresh / host checks**: `bash tools/checks/run-design-refresh-checks.sh`
  exit 0。`IntelligenceMotionChecks` 通過、`test_intelligence_motion_presentation.py`
  9テスト通過、モーションポリシー通過、既存デザイン・UIホストテスト通過。
- **Audits**: `run-native-polish-checks.sh` exit 0（101 findings / 0 blockers /
  26 warnings / 75 accepted exceptions。新規warningはBackdropの
  フルブリード `.ignoresSafeArea()` 1件のみで、証跡READMEに意図を記録）。
  `run-anti-slop-checks.sh` exit 0（同じ件数）。`run-ui-copy-checks.sh` exit 0
  （2,659 strings / 0 blockers / 0 warnings / 10 advisory）。
  `run-responsive-layout-checks.sh` exit 0（0 blockers / 9 existing warnings、
  新規のレイアウト警告なし）。
- **Simulator evidence**: 375/393/440 pt、Light/Dark Thinking、Streaming、
  Cancelled、Lab inspector、OS Reduce Motion、30fps起動を確認。
  本番Ask AI画面（実RootTabView + SearchView + composer）でもIdle/Thinking/
  Streaming/Dark Thinkingを確認。初回本番検証でステータスバー直下の境界を
  発見し、`SidebarContainer` の保護ストリップをモーション実行中だけ外す修正後に
  再撮影。ステータスバーからヘッダー・本文まで色面が連続し、Idleでは
  完全モノトーン（#F8F8F8 / #212121）へ戻ることを確認。
  12秒ライフサイクル録画（Light/Dark）と15秒/12秒の継続Thinking抜粋で
  状態遷移・非反復・境界なし・可読性を確認。指タップ自動化ではなく
  DEBUGフック駆動。
- **Full quality regression**: `bash tools/checks/run-quality-checks.sh
  --output-dir /tmp/memora-intelligence-motion-enabled-quality` exit 0、
  **12/12スイート成功**（`live-feature`, `summary-planning`, `summary-evaluation`,
  `next-generation`, `design-refresh`, `background-summary`,
  `summary-reliability`, `adaptive-summary`, `adaptive-summary-quality`,
  `composer-layout`, `optimization`, `performance-contracts`）。
  ソーススナップショットSHA-256は
  `e5c53097319b8af6c65e877e92c9aff0e783cfb165205ea9e81fd38cdd5f2e24`（4,732 files）。
  Debug/Releaseビルドは各1 warning（既存のAppIntentsメタデータ警告）のみ。
  Releaseビルドの `Memora` バイナリにLab固有文字列は含まれない。

## 12. ロールバック方法

1. **即時無効化**: `FeatureFlags.isIntelligenceMotionEnabled` を `false` に戻す。
   `SearchView` は従来の `MemoraPalette.background` に戻る。2026-12-16以降は
   ルートの不透明ステータスバー用ストリップ自体を削除済みのため、旧保護条件の
   復元は不要。公開済みの記録や会話は変更されない。保存済みの調整値のうち、
  旧ブルーの初期パレットのまま他の値を変えていないものだけは、読み込み時に
  朝やけの初期パレットへ移行する（手で調整した値は残す）。
2. **Labだけを隠す**: `App/StateGalleryView.swift` の導線と
   `App/ContentView.swift` のDEBUGフックを戻す（Labファイルは `#if DEBUG` のまま）。
3. **実装を完全に取り除く**: 実装コミット
   `e3b42b117cd5acfe1674667d0afbc5cb13b7c952` と本反映コミット
   `3a280c32a805b60510c387a5793737c8c182ef8f` を通常の `git revert` で
   戻し、上記の新規ファイルを削除する。UserDefaults/SQLite/バックアップへの
   設定保存やデータ移行はないため、既存データへの復旧作業は不要。
4. **再調整する場合**: DEBUGビルドの Intelligence Motion Lab で状態とJSONを
   比較しながら調整し、`IntelligenceMotionConfiguration` の初期値へ反映する。
   承認済みの本番画面を即座にモノトーンへ戻したい場合は§12.1のフラグfalseを使う。

## 13. 未検証事項と残課題

- **実機GPU/フレームレート**: 実機でのMetal System Trace、Time Profiler、
  frame pacing、GPUメモリ、熱、バッテリー、低電力モードの実機検証は未実行。
  今回のCPU数値はMac上のSimulatorプロセスの実測であり端末性能ではない。
- **30fps/60fpsの実機品質比較**: Labに切替と自動低電力capはあるが、
  実機での体感・ドロップ率比較は未実施。Simulatorでは30fps設定で起動し
  スクリーンショットを確認した。
- **本番Ask AIの実モデルE2E**: 本番フックは有効化済みで、実SearchView +
  RootTabView + composerのThinking/Streaming/Idle背景をDEBUGのメモリ内
  フィクスチャで確認した。実モデルの応答時間・ストリーミング・連続送信・
  途中キャンセルを実際の指操作で通すE2Eは、このローカル環境では未実施。
  本番確認用フィクスチャは永続化を停止しており、SQLiteやバックアップへ
  書き込まない。
- **タップ操作E2E**: 当時はローカル環境のXcode 27.3 / CoreSimulatorフレームワーク
  不整合で自動タッチランナーが使えなかったため、生命サイクル録画とスクリーン
  ショットはDEBUG環境フックで駆動していた。指操作そのものの検証ではない。
  （2026-12-19追記: CoreSimulator `1215.3` で不整合は解消し、Bitrig Simulator Use
  と既存 `tests/` E2E ランナーによる実タップ検証を再開した。当該録画は引き続き
  DEBUGフック由来の履歴証拠である。）
- **Reduce Transparency / Increase Contrast / VoiceOver実機**: Reduce Motionは
  SimulatorのOS設定で色面が消えることを確認し、設定を元に戻した。
  Reduce Transparency、Increase Contrast、実機VoiceOverの読み上げは未検証。
- **Gemini実機比較**: 参考記事・60fps.designの記述・OSSソースは確認したが、
  YouTube動画本体は視聴しておらず、Gemini実機録画との並べ替え比較も未実施。
- **外部OSSのライセンス**: 参照のみでコード非同梱。Foil/Paper/paper-shaders-swiftは
  Apache-2.0、BottomGradientShaderはMIT、Auroraはライセンス記載を確認できず不採用。
  追加の依存パッケージはない。

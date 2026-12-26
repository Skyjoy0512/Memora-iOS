# 2C 議事録（16画面）

受け持ち名: `minutes`。画像は `docs/renewal/screens/<名前>.png` と `<名前>-dark.png`。画像が見られない時は、下の書き出しだけで作れます。

## 守ること
- **画面はこのとおりで決まりです。** 並び、文、大きさを変えたり、足したりしない。迷ったら見本に合わせる。
- **今ある機能は1つも消さない。** 見本に描いていない項目（エラー、最大の文字の並び、メニューの中身など）は今のまま残す。見本の名前・日付・件数は例なので、画面に固定しない。
- 直してよいのは、`docs/renewal/owners.json` の自分の行のファイルと、自分で新しく作るファイルだけ。`shared` とほかの受け持ちは直さない。足りない物は `docs/renewal/requests/minutes.md` に「何を・どこに・なぜ」を1行ずつ書き、まとめに任せる。
- 位置の数字（y、x）は幅390の見本の目安。固定の座標にせず、部品と余白（`MemoraSpacing`）で組む。色は `MemoraPalette`、文字は `MemoraTypography` の役割だけ。
- Liquid Glass はそのまま。白い丸や枠線で代用しない。
- 1つの型に1つのファイル。`#Preview` は書かない。保存の形、ID、読み上げの名前、識別子（`accessibilityIdentifier`）は変えない。
- 動きは「視差効果を減らす」で止める。録音・保存・画面の切り替えを、動きのために待たせない。

## 確かめ方（ここでは短く）
1. 3〜4画面ごとに `bitrig build`（Debug）を1回。
2. `python3 -B docs/renewal/check_owner.py --lane minutes`、`python3 -B tools/checks/test_design_consistency.py`、`test_words.py`、`test_liquid_glass.py`、`check-motion-policy.py`。
3. 自分の画面だけを、シミュレーターで開いて見本の画像と見比べる（ライトとダーク、文字を最大で1回）。
4. **全部の検査、E2E、見た目の見本の更新はしない。** まとめで1回だけする。文や操作を変えたせいで直しが要るテストは、名前を requests に書く。
5. 同じ理由で2回失敗したら止めて、requests に書いて次へ進む。

## 画面

書き方: 「文」 大きさ/行の高さ 太さ `役割` 色。｜は同じ行に並ぶもの。

### `PTrans` 文字起こし中 済
- ファイル: `MeetingDetailView` `RecordProcessingStateView`
- 気をつけること: 絵は `MemoraFramePlayer(drawing: .transcribing, …)`（今あるもの。見本の画像では空いている所）
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y109 x20: 「製品定例 12月第4週」 28/40 太 `screenTitle` 文字
  - y147 x20: 「今日 19:00 · 48分」 15/23 `secondary` 薄い文字
  - y278 x35: 動く絵 MemoraFramePlayer / MemoraPlaneProgress 320×240
  - y551 x95: 「文字に起こしています」 20/30 太 `sectionHeading` 文字 中央
  - y579 x113: 「画面を閉じても続きます」 15/23 `secondary` 薄い文字 中央
  - y760 ボタン（350×48、x20、角24、白）: 「ホームに戻る」 17 太 `rowTitle` 文字 中央

### `PSummary` 要約中 済
- ファイル: `MeetingDetailView` `SummaryStreamingView`
- 気をつけること: 絵は `MemoraFramePlayer(drawing: .summarizing, …)`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y109 x20: 「製品定例 12月第4週」 28/40 太 `screenTitle` 文字
  - y147 x20: 「今日 19:00 · 48分」 15/23 `secondary` 薄い文字
  - y278 x35: 動く絵 MemoraFramePlayer / MemoraPlaneProgress 320×240
  - y551 x95: 「一冊にまとめています」 20/30 太 `sectionHeading` 文字 中央
  - y579 x113: 「画面を閉じても続きます」 15/23 `secondary` 薄い文字 中央
  - y760 ボタン（350×48、x20、角24、白）: 「ホームに戻る」 17 太 `rowTitle` 文字 中央

### `EError` うまくいかない時 済
- ファイル: `FailureOverview` `MeetingDetailView`
- 気をつけること: 言葉の決まり（何が起きたか→残っているもの→次にすること）
- 見本:
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ アイコン `.ellipsis`（その他）
  - y282 x79: 絵 `error` 232×174
  - y476 x64: 「うまくいきませんでした」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y515 x113: 「録音は残っています。 もう一度お試しください」 15/23 `secondary` 薄い文字 中央
  - y578 ボタン（154×48、x118、角24、文字）: 「もう一度試す」 17 太 `rowTitle` 白 中央

### `QSum` 議事録 要約 済
- ファイル: `MeetingDetailView` `Meeting+SummaryContent` `MeetingInsightSection` `MeetingTasksSection` `MeetingQuestionSuggestionsView`
- 気をつけること: 順番は 決まったこと・次にすること・まだ決まっていないこと。ほかの節（引用、図解など）は消さず、この下に今のまま
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y109 x20: 「製品定例 12月第3週」 28/40 太 `screenTitle` 文字
  - y146 x20: 「12/18(金) 19:00 · 48分」 13/20 `metadata` 薄い文字
  - y174 x20: 「製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 16×16 ｜ 「佐藤さん、田中さん ほか1人」 13/20 `metadata` 薄い文字 ｜ アイコン `.person2` 16×16
  - y212 ボタン（64×40、x20、角20、selection）: 「要約」 15 太 `secondary 太め` 文字
  - y222 x107: 「文字起こし」 15 `secondary` 薄い文字 ｜ 「ノート」 15 `secondary` 薄い文字
  - y273 x20: 「決まったこと」 20/30 太 `sectionHeading` 文字
  - y310 x23: 「1」 17/28 `body` 薄い文字 ｜ 「公開日は1月20日にする」 17/28 `body` 文字
  - y344 x23: 「2」 17/28 `body` 薄い文字 ｜ 「最初の案内は3枚に減らす」 17/28 `body` 文字
  - y378 x23: 「3」 17/28 `body` 薄い文字 ｜ 「問い合わせ窓口を1つにまとめる」 17/28 `body` 文字
  - y429 x20: 「次にすること」 20/30 太 `sectionHeading` 文字
  - y467 x20: アイコン `.circle` 22×22 ｜ 「見積もりを送る」 17/26 `body` 文字
  - y493 x54: 「佐藤さん · 12/28(月)」 13/20 `metadata` 薄い文字
  - y523 x20: アイコン `.circle` 22×22 ｜ 「案内の下書きを作る」 17/26 `body` 文字
  - y549 x54: 「田中さん · 1/6(水)」 13/20 `metadata` 薄い文字
  - y595 x20: 「まだ決まっていないこと」 20/30 太 `sectionHeading` 文字
  - y632 x29: 「·」 17/28 `body` 薄い文字 ｜ 「料金ページの見出し」 17/28 `body` 文字
  - 下（ガラス）: 「この記録に質問」 ／ アイコン `.paperclip`（この記録に質問）

### `KTalk` 議事録 文字起こし 済
- ファイル: `MeetingTranscriptContent` `TranscriptSegmentText` `MeetingPlaybackBar`
- 気をつけること: 上の帯は `MemoraTalkMap`。顔は `MemoraFaceView`（34）。再生中の1人だけ口が動く
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y109 x20: 「製品定例 12月第3週」 28/40 太 `screenTitle` 文字
  - y146 x20: 「12/18(金) 19:00 · 48分」 13/20 `metadata` 薄い文字
  - y174 x20: 「製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 16×16 ｜ 「佐藤さん、田中さん ほか1人」 13/20 `metadata` 薄い文字 ｜ アイコン `.person2` 16×16
  - y212 ボタン（109×40、x90、角20、selection）: 「文字起こし」 15 太 `secondary 太め` 文字
  - y222 x37: 「要約」 15 `secondary` 薄い文字 ｜ 「ノート」 15 `secondary` 薄い文字
  - y274 x20: 顔 28×28 ｜ だれがいつ話したかの帯 MemoraTalkMap 306×16
  - y306 x20: 顔 28×28 ｜ だれがいつ話したかの帯 MemoraTalkMap 306×16
  - y338 x20: 顔 28×28 ｜ だれがいつ話したかの帯 MemoraTalkMap 306×16
  - y370 x60: 「0:00」 13/20 `metadata` 薄い文字 ｜ 「48:12」 13/20 `metadata` 薄い文字
  - y418 x20: 顔 34×34 ｜ 「佐藤さん」 15/23 太 `secondary 太め` 文字 ｜ 「16:04」 13 `metadata` 薄い文字
  - y447 x64: 「では、公開日から決めましょう。」 17/28 `body` 文字
  - y488 面（374×100、x8、角14、selection）
    - y496 x20: 顔 34×34 ｜ 「田中さん」 15/23 太 `secondary 太め` 文字 ｜ 「16:20」 13 `metadata` 薄い文字
    - y525 x64: 「準備が間に合うなら、1月20日で進めたいです。」 17/28 `body` 文字
  - y602 x20: 顔 34×34 ｜ 「佐藤さん」 15/23 太 `secondary 太め` 文字 ｜ 「16:41」 13 `metadata` 薄い文字
  - y631 x64: 「案内は3枚に減らして、先に見せませんか。」 17/28 `body` 文字
  - y710 カード（358×42、x16、角18、白）: アイコン `.play` 20×20 ｜ 「16:20 / 48:12」 13 `metadata` 薄い文字
  - 下（ガラス）: 「この記録に質問」 ／ アイコン `.paperclip`（この記録に質問）

### `LNote` 議事録 ノート 済
- ファイル: `MeetingNotesContent`
- 気をつけること: 写真は150・角18。「写真を追加」も同じ大きさ
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y109 x20: 「製品定例 12月第3週」 28/40 太 `screenTitle` 文字
  - y146 x20: 「12/18(金) 19:00 · 48分」 13/20 `metadata` 薄い文字
  - y174 x20: 「製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 16×16 ｜ 「佐藤さん、田中さん ほか1人」 13/20 `metadata` 薄い文字 ｜ アイコン `.person2` 16×16
  - y212 ボタン（79×40、x205、角20、selection）: 「ノート」 15 太 `secondary 太め` 文字
  - y222 x37: 「要約」 15 `secondary` 薄い文字 ｜ 「文字起こし」 15 `secondary` 薄い文字
  - y273 x20: 「確認すること」 20/30 太 `sectionHeading` 文字
  - y308 x35: 「印刷会社に、入稿日を聞く」 17/26 `body` 文字
  - y338 x35: 「窓口の番号は、鈴木さんに確かめる」 17/26 `body` 文字
  - y381 x20: 「案内は3枚。1枚目だけ先に見せる。」 17/28 `body` 文字
  - y426 面（150×150、x20、角18、selection）: 紙の絵 MemoraDrawnTemplateThumb 77×100
  - y426 ボタン（150×150、x182、角18、selection）
    - y473 x244: アイコン `.photoBadgePlus` 26×26
    - y473 x219: 「写真を追加」 15/23 太 `secondary 太め` 文字
  - 下（ガラス）: 「この記録に質問」 ／ アイコン `.paperclip`（この記録に質問）

### `LSum` 要約する 済
- ファイル: `SummaryGenerationSheet`
- 気をつけること: まとめ方は `MemoraTemplatePicker(selection:)`。送信先の文・送れない理由・「送信の許可を確認」は今の場所に残す
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「要約する」
  - y140 x20: 「まとめ方」 15/23 太 `secondary 太め` 文字
  - y169 面（92×104、x114、角18、selection）: 紙の絵 MemoraDrawnTemplateThumb 60×80
  - y181 x32: 紙の絵 MemoraDrawnTemplateThumb 60×80 ｜ 紙の絵 MemoraDrawnTemplateThumb 60×80 ｜ 紙の絵 MemoraDrawnTemplateThumb 60×80
  - y281 x36: 「おまかせ」 13/20 `metadata` 文字 ｜ 「詳細な概要」 13/20 太 `metadata 太め` 文字 ｜ 「議事録」 13/20 `metadata` 文字 ｜ 「時系列」 13/20 `metadata` 文字
  - y311 x20: 「話題ごとに、要点・決定・アクションを整理」 13/20 `metadata` 薄い文字
  - y353 カード（358×52、x16、角24、白）: 「ほかのテンプレート」 17/26 `body` 文字 ｜ 「12件」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y429 x20: 「詳しさ」 15/23 太 `secondary 太め` 文字
  - y458 面（358×44、x16、角22、selection）: 「簡潔」 15/23 `secondary` 文字 ｜ 「標準」 15/23 太 `secondary 太め` 文字 中央 ｜ 「詳細」 15/23 `secondary` 文字
  - y524 カード（358×104、x16、角24、白）
    - y537 x32: 「AI」 17/26 `body` 文字 ｜ 「端末内AI」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y589 x32: 「詳細設定」 17/26 `body` 文字 ｜ アイコン `.chevronDown` 16×16
  - y758 ボタン（350×52、x20、角26、文字）: 「要約する」 17 太 `rowTitle` 白 中央

### `LMove` フォルダへ移動 済
- ファイル: `MoveFolderSheet` `FolderPickerSheet`
- 気をつけること: この2つは議事録担当が直す（持ち主の表で決めてある）。1階層ごとに28下げる
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「フォルダへ移動」
  - y138 面（358×44、x16、角22、selection）: 「フォルダに追加」 15/23 `secondary` 文字 ｜ 「フォルダへ移動」 15/23 太 `secondary 太め` 文字
  - y194 x20: 「このファイルの保存先を、選んだフォルダに変えます」 13/20 `metadata` 薄い文字
  - y236 カード（358×432、x16、角24、白）
    - y259 x40: アイコン `.tray` 24×24 ｜ 「未分類」 17/26 `body` 文字
    - y319 x40: アイコン `.paintpalette` 24×24 ｜ 「製品」 17/26 `body` 文字 ｜ 「今の保存先」 13/20 `metadata` 薄い文字 ｜ アイコン `.checkmark` 20×20
    - y379 x68: フォルダの図柄 `folder.rocket` 24×24 ｜ 「新機能の準備」 17/26 `body` 文字
    - y439 x40: フォルダの図柄 `folder.megaphone` 24×24 ｜ 「調査」 17/26 `body` 文字
    - y499 x40: アイコン `.briefcase` 24×24 ｜ 「会社」 17/26 `body` 文字
    - y559 x40: フォルダの図柄 `folder.handshake` 24×24 ｜ 「商談」 17/26 `body` 文字
    - y619 x40: アイコン `.graduationcap` 24×24 ｜ 「勉強会」 17/26 `body` 文字

### `SSpk` 話者の編集 済
- ファイル: `SpeakerEditSheet`
- 気をつけること: 「この人の発言をすべて変える」を押すと、件数を下の文に出す
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「話者を直す」
  - y90 x342: アイコン `.checkmark` 21×21
  - y138 面（358×71、x16、角20、selection）
    - y154 x32: 「16:20」 13/20 `metadata` 薄い文字
    - y154 x32: 「準備が間に合うなら、1月20日で進めたいです。」 15/23 `secondary` 文字
  - y233 x20: 「この発言をした人」 15/23 太 `secondary 太め` 文字
  - y262 カード（358×263、x16、角24、白）
    - y273 x32: 顔 30×30 ｜ 「佐藤さん」 17/26 `body` 文字
    - y326 x32: 顔 30×30 ｜ 「田中さん」 17/26 `body` 文字 ｜ アイコン `.checkmark` 20×20
    - y379 x32: 顔 30×30 ｜ 「鈴木さん」 17/26 `body` 文字
    - y435 x32: アイコン `.person` 24×24 ｜ 「自分」 17/26 `body` 文字
    - y487 x32: アイコン `.personBadgePlus` 24×24 ｜ 「新しい人の名前を入れる」 17/26 `body` 文字
  - y547 カード（358×53、x16、角24、白）: 「この人の発言をすべて変える」 17/26 `body` 文字
  - y624 x20: 「同じ声の12か所が「田中さん」に変わります。」 13/20 `metadata` 薄い文字

### `SPhoto` 写真の編集 済
- ファイル: `PhotoEditorView` `PhotoAspect`
- 気をつけること: トリミング・明るさ・くっきりの今の動きは変えない
- 見本:
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「写真を直す」
  - y64 x342: アイコン `.checkmark` 21×21
  - y124 面（300×372、x45、角0、selection）: 紙の絵 MemoraDrawnTemplateThumb 224×291
  - y538 x35: 「自由」 15/23 太 `secondary 太め` 文字 ｜ 「正方形」 15/23 `secondary` 薄い文字 ｜ 「4:3」 15/23 `secondary` 薄い文字 ｜ 「16:9」 15/23 `secondary` 薄い文字 ｜ アイコン `.arrowClockwise` 21×21
  - y596 x20: アイコン `.sunMax` 20×20 ｜ 「明るさ」 15/23 `secondary` 文字
  - y636 x20: アイコン `.circleLefthalfFilled` 20×20 ｜ 「くっきり」 15/23 `secondary` 文字
  - y785 x165: 「元に戻す」 15/23 `secondary` 薄い文字 中央

### `STaskE` タスクの編集 済
- ファイル: `TaskEditView`
- 気をつけること: 見本の項目のほかに今ある項目は、最後のまとまりに残す
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「タスクを直す」
  - y90 x342: アイコン `.checkmark` 21×21
  - y138 カード（358×104、x16、角24、白）
    - y154 x32: 「見積もりを送る」 17/26 太 `rowTitle` 文字
    - y206 x32: 「メモ・完了条件」 17/26 `body` 薄い文字
  - y258 カード（358×104、x16、角24、白）
    - y274 x32: 「状態」 17/26 `body` 文字 ｜ 「これから」 17/26 `body` 薄い文字 ｜ アイコン `.chevronUpChevronDown` 16×16
    - y322 x32: 「担当」 17/26 `body` 文字 ｜ 顔 28×28 ｜ 「佐藤さん」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y378 カード（358×161、x16、角24、白）
    - y395 x32: 「期限」 17/26 `body` 文字 ｜ 「12月28日(月)」 17/26 `body` 薄い文字
    - y449 x32: 「期限に通知」 17/26 `body` 文字 ｜ 「9:00」 17/26 `body` 薄い文字
    - y503 x32: 「取り組む日」 17/26 `body` 文字
  - y555 カード（358×208、x16、角24、白）
    - y570 x32: アイコン `.waveform` 22×22 ｜ 「元の会議」 17/26 `body` 文字 ｜ 「製品定例 12月第3週」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y622 x32: アイコン `.paperclip` 22×22 ｜ 「資料をつける」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
    - y674 x32: アイコン `.arrowTurnDownRight` 22×22 ｜ 「子のタスクを追加」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
    - y726 x32: アイコン `.lockShield` 22×22 ｜ 「AIに送ってよいか」 17/26 `body` 文字 ｜ 「まだ」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y779 カード（358×52、x16、角24、白）: 「タスクを削除」 17/26 `body` 赤(danger)

### `SExt` 要約のもと 済
- ファイル: `SummaryExtractionView`
- 気をつけること: 根拠の時刻を押すと、その発言へ
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「要約のもと」
  - y64 x342: アイコン `.checkmark` 21×21
  - y110 x20: 「まちがいがあれば、ここで直せます。」 15/23 `secondary` 薄い文字
  - y155 x20: 「決まったこと」 20/30 太 `sectionHeading` 文字 ｜ 「3件」 13/20 `metadata` 薄い文字
  - y194 x20: 「公開日は1月20日にする」 17/26 `body` 文字 ｜ アイコン `.pencil` 18×18
  - y222 x20: 「16:20 田中さん」 13/20 `metadata` 薄い文字 ｜ アイコン `.waveform` 13×13
  - y263 x20: 「最初の案内は3枚に減らす」 17/26 `body` 文字 ｜ アイコン `.pencil` 18×18
  - y291 x20: 「16:41 佐藤さん · 自分で直した」 13/20 `metadata` 薄い文字 ｜ アイコン `.waveform` 13×13
  - y332 x20: 「問い合わせ窓口を1つにまとめる」 17/26 `body` 文字 ｜ アイコン `.pencil` 18×18
  - y360 x20: 「31:05 鈴木さん」 13/20 `metadata` 薄い文字 ｜ アイコン `.waveform` 13×13
  - y414 x20: 「タスク」 20/30 太 `sectionHeading` 文字 ｜ 「2件」 13/20 `metadata` 薄い文字
  - y453 x20: 「見積もりを送る」 17/26 `body` 文字 ｜ アイコン `.pencil` 18×18
  - y481 x20: 「22:10 佐藤さん · 12/28(月)」 13/20 `metadata` 薄い文字 ｜ アイコン `.waveform` 13×13
  - y522 x20: 「案内の下書きを作る」 17/26 `body` 文字 ｜ アイコン `.pencil` 18×18
  - y550 x20: 「24:48 田中さん · 1/6(水)」 13/20 `metadata` 薄い文字 ｜ アイコン `.waveform` 13×13
  - y604 x20: 「まだ決まっていないこと」 20/30 太 `sectionHeading` 文字 ｜ 「1件」 13/20 `metadata` 薄い文字
  - y643 x20: 「料金ページの見出し」 17/26 `body` 文字 ｜ アイコン `.pencil` 18×18
  - y671 x20: 「40:12」 13/20 `metadata` 薄い文字 ｜ アイコン `.waveform` 13×13

### `SPart` 参加者 済
- ファイル: `AddPeopleSheet` `PeopleManagerSheet`
- 気をつけること: 選んだ人は上に顔で並ぶ。写真のある人は写真
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「参加者」
  - y90 x342: アイコン `.checkmark` 21×21
  - y138 カード（358×44、x16、角22、白）: 「名前で検索、または入れる」 17/26 `body` 薄い文字 ｜ アイコン `.magnifyingglass` 19×19
  - y206 x20: 顔 56×56 ｜ 顔 56×56 ｜ 顔 56×56
  - y207 x67: アイコン `.xmark` 12×12 ｜ アイコン `.xmark` 12×12 ｜ アイコン `.xmark` 12×12
  - y268 x24: 「佐藤さん」 13/20 `metadata` 文字 ｜ 「田中さん」 13/20 `metadata` 文字 ｜ 「鈴木さん」 13/20 `metadata` 文字
  - y310 x20: 「登録した人」 15/23 太 `secondary 太め` 文字
  - y339 カード（358×264、x16、角24、白）
    - y350 x32: 顔 30×30 ｜ 「佐藤さん」 17/26 `body` 文字 ｜ アイコン `.checkmark` 15×15
    - y403 x32: 顔 30×30 ｜ 「田中さん」 17/26 `body` 文字 ｜ アイコン `.checkmark` 15×15
    - y456 x32: 顔 30×30 ｜ 「鈴木さん」 17/26 `body` 文字 ｜ アイコン `.checkmark` 15×15
    - y509 x32: 顔 30×30 ｜ 「高橋さん」 17/26 `body` 文字
    - y562 x32: 顔 30×30 ｜ 「伊藤さん」 17/26 `body` 文字
  - y625 カード（358×52、x16、角24、白）: アイコン `.personWave2` 22×22 ｜ 「連絡先から選ぶ」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16

### `SHis` 要約の履歴 済
- ファイル: `SummaryHistoryView` `SummaryHistoryDetailView`
- 気をつけること: 半分の高さのシート
- 見本:
  - 前の画面の上に出る面: y300から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる）
  - y332 x153: 「要約の履歴」 17/26 太 `rowTitle` 文字 中央
  - y396 x20: 「詳細な概要」 17/26 太 `rowTitle` 文字
  - y406 x286: 「今の要約」 13/20 `metadata` 薄い文字 ｜ アイコン `.checkmark` 20×20
  - y421 x20: 「12/18(金) 20:02 · 端末内AI」 13/20 `metadata` 薄い文字
  - y469 x20: 「議事録」 17/26 太 `rowTitle` 文字
  - y481 x354: アイコン `.chevronRight` 16×16
  - y494 x20: 「12/18(金) 19:55 · 端末内AI」 13/20 `metadata` 薄い文字
  - y542 x20: 「時系列」 17/26 太 `rowTitle` 文字
  - y554 x354: アイコン `.chevronRight` 16×16
  - y567 x20: 「12/18(金) 19:51 · 自分で直した」 13/20 `metadata` 薄い文字
  - y615 x20: 「おまかせ」 17/26 太 `rowTitle` 文字
  - y627 x354: アイコン `.chevronRight` 16×16
  - y640 x20: 「12/18(金) 19:49 · 端末内AI」 13/20 `metadata` 薄い文字
  - y687 x20: 「前の要約に戻しても、録音と文字起こし、タスクは変わりません。今の要約も残ります。」 13/20 `metadata` 薄い文字

### `SPriv` 外部送信の許可 済
- ファイル: `RecordPrivacySettingsView`
- 気をつけること: 送信の許可の意味は変えない。初めは「まだ」
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「AIに送ってよいか」
  - y90 x342: アイコン `.checkmark` 21×21
  - y141 x80: 「製品定例 12月第3週」 17/26 太 `rowTitle` 文字
  - y149 x31: アイコン `.lockShield` 24×24
  - y166 x80: 「この記録だけの設定です」 13/20 `metadata` 薄い文字
  - y208 x20: 「内容の区分」 15/23 太 `secondary 太め` 文字
  - y237 面（358×44、x16、角22、selection）: 「まだ」 15/23 `secondary` 文字 ｜ 「社内」 15/23 太 `secondary 太め` 文字 ｜ 「お客さま」 15/23 `secondary` 文字 ｜ 「秘密」 15/23 `secondary` 文字
  - y291 x20: 「「まだ」の間は、自動では送りません。」 13/20 `metadata` 薄い文字
  - y331 カード（358×206、x16、角24、白）
    - y345 x32: 「クラウドAIで使う」 17/26 `body` 文字
    - y370 x32: 「要約や質問の時に、文字だけ送る」 13/20 `metadata` 薄い文字
    - y414 x32: 「決まった依頼で使う」 17/26 `body` 文字
    - y439 x32: 「決めた時間に動くAIが読む」 13/20 `metadata` 薄い文字
    - y483 x32: 「ほかのサービスへ自動で送る」 17/26 `body` 文字
    - y508 x32: 「終わった時に、つないだ先へ」 13/20 `metadata` 薄い文字
  - y561 x20: 「お客さま、医療、介護、未成年の人の話が入っている時は、送る前にもう一度見てください。声の特徴と場所の情報は、どの設定でも送りません。」 13/20 `metadata` 薄い文字

### `SPdf` PDFで書き出す 済
- ファイル: `DocumentPDFExportProgressView`
- 気をつけること: 絵は `MemoraPageStack(completed:total:)`（見本の封筒の場所）。「やめる」は今の取り消し
- 見本:
  - 前の画面の上に出る面: y262から下（幅310、上の角30）。後ろの画面は変えない
  - y288 x120: 絵 `MemoraPageStack` 150×113
  - y416 x116: 「PDFにしています」 20/30 太 `sectionHeading` 文字 中央
  - y447 x160: 「ページ」 13/20 `metadata` 薄い文字 中央 ｜ 「2 / 3」 13/20 `metadata` 薄い文字
  - y515 x170: 「やめる」 17 `body` 薄い文字 中央

## さわった時の反応

| 済 | 名前 | 場所 | いつ | 動き | 震え |
|---|---|---|---|---|---|
| 済 | 再生・一時停止 | `MeetingPlaybackBar`・`MeetingDetailToolbarActions` | 押した時 | `MemoraPlayPauseIcon(isPlaying:)` | .tap |
| 済 | 聞く所を動かす | `MeetingPlaybackBar`・`MemoraTalkMap` | 指で動かしている間 | 話し始めの位置の8pt以内に来たら、そこへ0.18秒のばねで吸いつく。指の上に黒い札（56×26、角13、時刻15太め） | .selection（吸いついた時だけ） |
| | 発言を押して聞く | `TranscriptSegmentText` | 押して再生が始まった時 | 本文の後ろの `selection` の面が、再生の進みに合わせて行ごとに左から右へ伸びる。時間で進めず、再生の位置で出す | .tap |
| 済 | 聞く速さを変える | `MeetingPlaybackBar` | 押すたび | 数字が下14ptから0.2秒で入れ替わる（`.contentTransition(.numericText())`） | .selection |
| 済 | 話者を分ける | `MeetingTranscriptContent` | `speakerAnalysisIDs` に入っている間 | `MemoraVoicesApart()`。今の文は残す | なし |
| 済 | 話者の名前を直す | `MeetingTranscriptContent` | 「保存」のあと | 同じ人の名前が上から0.12秒ずつおくれて、縦にくるっと回って入れ替わる（0.12秒で90°、0.3秒のばねで戻る）。画面に見えている行だけ | .tap（1回） |
| 済 | 引用から開く | `TranscriptSegmentText` | `focusedSegmentID` と同じ行になった時 | 本文に `.memoraMarked(true)` | .tap |
| 済 | ノートに写真を貼る | `MeetingNotesContent` | 写真が入った時 | 右上（70, −90）・16°・1.35倍から0.35秒で落ち、−5°→0°に0.3秒のばね。上にテープ（48×18）が0.2秒で伸びて残る | .tap |
| 済 | フォルダに入れる | `MoveFolderSheet` | 移せた時 | シートの中央に96ptのフォルダ。紙が左上から0.72秒で飛び込み、前の面が開いて（傾き−11°）ばねで閉まる。「「製品」に入れました」。出し切る前に閉じてもよい | .tap（閉まる時） |
| 済 | 保存した直後の題名 | `MeetingDetailView` | 録音の保存から開いた時に1回 | 題名に `.memoraSavedLine(…)`。一時的なIDは `MeetingDetailView` の中で持つ | なし |
| 済 | 処理が終わった | `MeetingDetailView` | 見ている間に文字起こし・要約が終わった時 | `MemoraFinishingSpinner` のあと、中身を `.memoraEnter()` | .success |
| 済 | PDF書き出し | `DocumentPDFExportProgressView` | `.writing` の間 | `MemoraPageStack(completed:total:)` | できた時に .success |
| 済 | 参加者を選ぶ | `AddPeopleSheet` | 選んだ時 | 上の列に顔が0.3秒のばねで増える | .selection |

どの画面でも同じもの:

| 名前 | 使うもの | いつ | 動き | 震え |
|---|---|---|---|---|
| ボタンを押す | `MemoraButtonStyle`（土台で済） | 押している間 | 0.955まで沈み、ばねで戻る | .tap |
| 行を押す | カードと `ScrollView` の中の行 | 押している間 | `.buttonStyle(MemoraRowButtonStyle())`。`List` の `NavigationLink` は標準のまま | なし |
| 上のボタン | `ToolbarIconButton`（土台で済） | 押した時 | アイコンが1回だけ動く | .tap |
| 下のメニュー | `RootTabGlassOverlay`（土台で済） | 切り替えた時 | アイコンが1回だけ動く。ガラスはそのまま | .selection |
| スイッチ | 標準の `Toggle` | 切り替えた時 | 標準のまま | 標準 |
| お気に入り | `MemoraFavoriteMoment(isFavorite:)` | 押した時 | 部品に入っている | .tap |
| 開く・閉じる | `MemoraOpenArrow(isOpen:)` | 開閉した時 | 部品に入っている | なし |
| コピー・保存 | `MemoraDoneIcon` | できた時 | 部品に入っている | .success |
| 入力がたりない | 欄に `.memoraShake(on: 押した回数)` | 押した時 | 部品に入っている。下にわけの文 | .error |
| 画面を開いた時 | `.memoraScreenEntrance()` と `.memoraEnter()` | 初めて出た時 | 部品に入っている。1画面に1回 | なし |
| 長押し | 標準の `contextMenu` | 長押し | 標準のまま | 標準 |

## 部品をつなぐ所（前に用意したもの）

まだアプリのどこからも使っていない部品です。1行ずつ直して済みを付けます。上の画面・反応と重なる行は、上を優先します。

- [x] `TranscriptSegmentText` の話者 — 変えたあと: 名前の左に顔（34pt）。`among:` にその記録の話者全員を渡し、同じ記録で顔が重ならないようにする。写真のある人物と結び付いている話者は、その写真
- [x] 文字起こしタブの一番上（`MeetingTranscriptContent`） — 変えたあと: `MemoraTalkMap`。だれが、いつ話したかの帯。話者の名前が2人以上あり、時刻がある記録だけ。下の「帯の決まり」のとおり
- [x] 引用から開いた発言（`TranscriptSegmentText`） — いつ: `focusedSegmentID` と同じ行になった時に1回 — 使う部品: 灰色の四角の代わりに、本文に `.memoraMarked(true)`。`TranscriptSegmentText` に `isQuoted` を足して渡す。四角（`isActive`）は再生中の行だけにし、引用の行では出さない。再生中の「口が動く」はそのまま
- [x] `DocumentPDFExportProgressView` — いつ: `.writing` の間 — 使う部品: 線の上に `MemoraPageStack(completed:total:)`。`MemoraProgressLine` は消し、「3 / 5ページを作成」の文と「やめる」は残す
- [x] `SummaryGenerationSheet` — 変えること: 順番を「まとめ方 → 詳しさ → AI → 詳細設定」にする。まとめ方は `MemoraTemplatePicker(selection: $template)`、下に選んだ形の説明を1行。今の選択一覧は「ほかのテンプレート」の行から開く（右に件数）。詳しさは `MemoraSectionPicker`。送信先の文・送れない理由・「送信の許可を確認」は今の場所に残す
- [ ] `AddTaskView`・`TaskEditView` — 変えること: 3つのまとまりにする：題名とメモ／担当／期限と通知。題名は太め。担当の行は右に顔と名前
- [x] `FolderPickerSheet`・`MoveFolderSheet` — 変えること: 図柄を40の面に乗せる。行は60、1階層ごとに28下げる。「保存先」は右に「今の保存先」とチェック
- [x] `MeetingNotesContent` — 変えること: 写真は150・角丸18。「写真を追加」は同じ大きさで `selection` の面。文字とまとまりの間は18
- [x] `MeetingDetailView`（要約） — 題名（1文字ずつ）: 記録の題名 — `.memoraEnter()` を付けるもの: 日時、フォルダと参加者、切り替え、見出し、1項目ずつ
- [x] `MeetingTranscriptContent` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: だれがいつ話したかの帯、最初に見える発言
- [x] `MeetingNotesContent` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 文、写真
- [ ] `AddTaskView`・`TaskEditView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: まとまり3つ
- [x] `SummaryGenerationSheet` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: まとまり。まとめ方の紙は下の2
- [x] `FolderPickerSheet`・`MoveFolderSheet` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 切り替え、説明、行
- [ ] `PeopleManagerSheet`・`PeopleView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 行
- [ ] 開く・閉じる — 使うもの: `MemoraOpenArrow(isOpen:)` — 場所: `CollapsibleInsightSection`、`AIReplyActionsRow`、人物の開閉の行。標準の `DisclosureGroup` はそのまま
- [ ] 再生・一時停止 — 使うもの: `MemoraPlayPauseIcon(isPlaying:)`。読み上げの名前と識別子は今のまま — 場所: `MeetingDetailToolbarActions`、再生の棒、声のサンプル

### 帯の決まり
- `MemoraTalkLane.lanes(for:duration:)` は、文字起こしが変わった時だけ計算して `@State` に持つ。
- `duration` は記録の長さ。`player` と `onSeek` は、今の行の再生と同じもの（音声がない記録は両方 `nil`）。
- `face:` は文字起こしの行と同じ顔（写真のある人は写真）。28pt。
- 話者不明と発話の重なりは出さない。多い順に4人まで。文字を最大にした時は出さない。

## 終わりの印
- 上の全画面が見本どおりで、`check_owner.py` が合格。
- 自分の作業場所に記録（commit）が1つ以上ある。push はしない。
- `docs/renewal/requests/minutes.md` に、共通への要望、直しが要るテスト、できなかった所、実機で見る所を書いた（なければ「なし」）。

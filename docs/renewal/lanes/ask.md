# 2A Ask AI（15画面）

受け持ち名: `ask`。画像は `docs/renewal/screens/<名前>.png` と `<名前>-dark.png`。画像が見られない時は、下の書き出しだけで作れます。

## 守ること
- **画面はこのとおりで決まりです。** 並び、文、大きさを変えたり、足したりしない。迷ったら見本に合わせる。
- **今ある機能は1つも消さない。** 見本に描いていない項目（エラー、最大の文字の並び、メニューの中身など）は今のまま残す。見本の名前・日付・件数は例なので、画面に固定しない。
- 直してよいのは、`docs/renewal/owners.json` の自分の行のファイルと、自分で新しく作るファイルだけ。`shared` とほかの受け持ちは直さない。足りない物は `docs/renewal/requests/ask.md` に「何を・どこに・なぜ」を1行ずつ書き、まとめに任せる。
- 位置の数字（y、x）は幅390の見本の目安。固定の座標にせず、部品と余白（`MemoraSpacing`）で組む。色は `MemoraPalette`、文字は `MemoraTypography` の役割だけ。
- Liquid Glass はそのまま。白い丸や枠線で代用しない。
- 1つの型に1つのファイル。`#Preview` は書かない。保存の形、ID、読み上げの名前、識別子（`accessibilityIdentifier`）は変えない。
- 動きは「視差効果を減らす」で止める。録音・保存・画面の切り替えを、動きのために待たせない。

## 確かめ方（ここでは短く）
1. 3〜4画面ごとに `bitrig build`（Debug）を1回。
2. `python3 -B docs/renewal/check_owner.py --lane ask`、`python3 -B tools/checks/test_design_consistency.py`、`test_words.py`、`test_liquid_glass.py`、`check-motion-policy.py`。
3. 自分の画面だけを、シミュレーターで開いて見本の画像と見比べる（ライトとダーク、文字を最大で1回）。
4. **全部の検査、E2E、見た目の見本の更新はしない。** まとめで1回だけする。文や操作を変えたせいで直しが要るテストは、名前を requests に書く。
5. 同じ理由で2回失敗したら止めて、requests に書いて次へ進む。

## 新しく作るファイル
`App/AgentApprovalSheet.swift` `App/AskAIHandoffCard.swift` `App/AskAIWorkRow.swift` `App/AskAIWorkView.swift` `App/ResearchLimitSheet.swift` `App/ResearchPlanSheet.swift` `App/ResearchProgressView.swift`

## 画面

書き方: 「文」 大きさ/行の高さ 太さ `役割` 色。｜は同じ行に並ぶもの。

### `VAsk` Ask AI はじめ 済
- ファイル: `SearchView` `AskAIHeader` `AgentPromptSuggestionsView`
- 気をつけること: 上の切り替えは `MemoraSectionPicker(showsTrack: true)`。ロゴは `MemoraLoopingDrawing(name: "mark")`（幅176）
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「Ask AI」 ／ アイコン `.clockArrowCirclepath`（チャット履歴） ／ アイコン `.squareAndPencil`（新しいチャット）
  - y106 面（350×44、x20、角22、selection）: 「チャット」 15/23 太 `secondary 太め` 文字 ｜ 「ワーク」 15/23 `secondary` 文字
  - y285 x107: ロゴ MemoraSymbol(.full) 176×85
  - y390 x86: 「なんでも聞いてください」 20/30 太 `sectionHeading` 文字 中央
  - y552 カード（358×44、x16、角22、白）: 「先週の会議を3行でまとめて」 15 `secondary` 文字
  - y605 カード（358×44、x16、角22、白）: 「まだ決まっていないことは？」 15 `secondary` 文字
  - y658 カード（358×44、x16、角22、白）: 「田中さんのタスクを教えて」 15 `secondary` 文字
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `PThink` Ask AI 考え中 済
- ファイル: `SearchView` `AIMessageView` `AgentActivityView`
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「Ask AI」 ／ アイコン `.clockArrowCirclepath`（履歴） ／ アイコン `.squareAndPencil`（新しいチャット）
  - y106 面（350×44、x20、角22、selection）: 「チャット」 15/23 太 `secondary 太め` 文字 ｜ 「ワーク」 15/23 `secondary` 文字
  - y170 面（202×50、x168、角20、selection）: 「先週の決定をまとめて」 17/26 `body` 文字
  - y252 x20: 書いている印 MemoraWritingMark 52×23 ｜ 「議事録を4件読んでいます」 15/23 `secondary` 薄い文字
  - y307 x20: 読み込みの線 MemoraSkeleton 350×96
  - 下（ガラス）: 「続けて質問」 ／ アイコン `.paperclip`（続けて質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `QAns` Ask AI 回答 済
- ファイル: `AIMessageView` `AIResponseText` `AIResponseActionBar` `AIAnswerSourceViews`
- 気をつけること: 回答は吹き出しにしない
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「Ask AI」 ／ アイコン `.clockArrowCirclepath`（履歴） ／ アイコン `.squareAndPencil`（新しいチャット）
  - y106 面（350×44、x20、角22、selection）: 「チャット」 15/23 太 `secondary 太め` 文字 ｜ 「ワーク」 15/23 `secondary` 文字
  - y166 面（255×48、x115、角22、selection）: 「公開日、いつになったっけ？」 17/26 `body` 文字
  - y233 x20: 「1月20日です。印刷を1月10日までに決めることが条件です。」 17/28 `body` 文字
  - y309 x20: 「決まるまでの流れ」 20/30 太 `sectionHeading` 文字
  - y344 x23: 「1」 17/28 `body` 薄い文字 ｜ 「12月11日は、来週決めると保留」 17/28 `body` 文字
  - y378 x23: 「2」 17/28 `body` 薄い文字 ｜ 「12月18日に、1月20日で合意」 17/28 `body` 文字
  - y426 カード（350×129、x20、角24、白）
    - y438 x67: 「製品定例 12月第3週」 15/23 太 `secondary 太め` 文字
    - y449 x35: アイコン `.docRichtext` 20×20 ｜ アイコン `.chevronRight` 15×15
    - y460 x67: 「12/18(金) 16:20 の発言」 13/20 `metadata` 薄い文字
    - y502 x67: 「製品定例 12月第2週」 15/23 太 `secondary 太め` 文字
    - y513 x35: アイコン `.docRichtext` 20×20 ｜ アイコン `.chevronRight` 15×15
    - y524 x67: 「12/11(金) 8:12 の発言」 13/20 `metadata` 薄い文字
  - y573 x20: ロゴ MemoraSymbol(.compact) 34×15 ｜ アイコン `.docOnDoc` 20×20 ｜ アイコン `.squareAndArrowUp` 20×20 ｜ アイコン `.arrowClockwise` 20×20
  - 下（ガラス）: 「続けて質問」 ／ アイコン `.paperclip`（続けて質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `WbAns` Web検索つきの回答 済
- ファイル: `AIMessageView` `AIAnswerSourceViews` `AIComposerBar` `WebResearchContext`
- 気をつけること: 「Webで見つけたもの」と「自分の記録」を分ける。質問欄の「Web」は入れている間だけ黒
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「Ask AI」 ／ アイコン `.clockArrowCirclepath`（チャット履歴） ／ アイコン `.squareAndPencil`（新しいチャット）
  - y106 面（350×44、x20、角22、selection）: 「チャット」 15/23 太 `secondary 太め` 文字 ｜ 「ワーク」 15/23 `secondary` 文字
  - y164 面（272×46、x98、角22、selection）: 「展示会の申し込み、間に合う？」 17/26 `body` 文字
  - y227 x20: 「間に合います。申し込みは1月16日(金)の正午までです 。小さい区画は、残りが少なくなっています 。」 17/28 `body` 文字 ｜ 「1」 11/18 文字
  - y286 x112: 「2」 11/18 文字
  - y324 x20: 「12月22日の打ち合わせでは、小さい区画で出す話になっていました 。早めの申し込みがよさそうです。」 17/28 `body` 文字 ｜ 「3」 11/18 文字
  - y419 x24: 「Webで見つけたもの」 15/23 太 `secondary 太め` 文字
  - y448 カード（350×137、x20、角24、白）
    - y462 x100: 「出展のご案内」 17/26 太 `rowTitle` 文字
    - y472 x42: 「1」 13 `metadata` 薄い文字 ｜ アイコン `.gCircle` 20×20 ｜ アイコン `.chevronRight` 16×16
    - y487 x100: 「展示会の公式ページ · 今日見ました」 13/20 `metadata` 薄い文字
    - y531 x100: 「区画の空き状況」 17/26 太 `rowTitle` 文字
    - y541 x42: 「2」 13 `metadata` 薄い文字 ｜ アイコン `.gCircle` 20×20 ｜ アイコン `.chevronRight` 16×16
    - y556 x100: 「展示会の公式ページ · 今日見ました」 13/20 `metadata` 薄い文字
  - y600 x24: 「自分の記録」 15/23 太 `secondary 太め` 文字
  - y629 カード（350×68、x20、角24、白）
    - y643 x100: 「展示会の打ち合わせ」 17/26 太 `rowTitle` 文字
    - y653 x42: 「3」 13 `metadata` 薄い文字 ｜ アイコン `.waveform` 20×20 ｜ アイコン `.chevronRight` 16×16
    - y668 x100: 「12/22(火) 18:05 の発言」 13/20 `metadata` 薄い文字
  - 下（ガラス）: アイコン `.paperclip` ／ 「続けて質問」 ／ 「Web」 ／ アイコン `.gCircle` ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `LHist` チャット履歴 済
- ファイル: `AIHistoryView` `AIHistoryDetailView`
- 気をつけること: 日付ごとに分ける
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: 「チャット履歴」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.checkmark`（完了）
  - y150 x20: 「今日」 13/20 `metadata` 薄い文字
  - y186 x20: 「公開日、いつになったっけ？」 17/26 太 `rowTitle` 文字
  - y209 x20: 「製品定例 12月第3週 · 16:20」 13/20 `metadata` 薄い文字
  - y259 x20: 「料金プランの論点をまとめて」 17/26 太 `rowTitle` 文字
  - y282 x20: 「すべての記録 · 11:02」 13/20 `metadata` 薄い文字
  - y327 x20: 「昨日」 13/20 `metadata` 薄い文字
  - y363 x20: 「採用で決まった条件は？」 17/26 太 `rowTitle` 文字
  - y386 x20: 「会社 · 18:40」 13/20 `metadata` 薄い文字
  - y436 x20: 「佐藤さんに頼んだことを出して」 17/26 太 `rowTitle` 文字
  - y459 x20: 「佐藤さん · 10:15」 13/20 `metadata` 薄い文字
  - y504 x20: 「12月21日(月)」 13/20 `metadata` 薄い文字
  - y540 x20: 「前の定例から変わったことは？」 17/26 太 `rowTitle` 文字
  - y563 x20: 「製品 · 15:30」 13/20 `metadata` 薄い文字
  - y613 x20: 「インタビューの共通点を3つ」 17/26 太 `rowTitle` 文字
  - y636 x20: 「調査 · 9:48」 13/20 `metadata` 薄い文字

### `SPast` 前のチャット 済
- ファイル: `AIHistoryDetailView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「公開日のこと」 ／ アイコン `.squareAndPencil`（新しいチャット） ／ アイコン `.ellipsis`（その他）
  - y110 x164: 「昨日 16:20」 13/20 `metadata` 薄い文字 中央
  - y144 面（255×46、x115、角22、selection）: 「公開日、いつになったっけ？」 17/26 `body` 文字
  - y210 x20: 「1月20日です。印刷を1月10日までに決めることが条件です。」 17/28 `body` 文字
  - y278 カード（350×68、x20、角24、白）
    - y292 x68: 「製品定例 12月第3週」 17/26 太 `rowTitle` 文字
    - y302 x36: アイコン `.docRichtext` 20×20 ｜ アイコン `.chevronRight` 16×16
    - y317 x68: 「12/18(金) 16:20 の発言」 13/20 `metadata` 薄い文字
  - y362 面（238×46、x132、角22、selection）: 「印刷が遅れたらどうなる？」 17/26 `body` 文字
  - y428 x20: 「案内の配布が後ろにずれます。鈴木さんは、窓口の開始日も合わせて動かすと話していました。」 17/28 `body` 文字
  - y524 カード（350×68、x20、角24、白）
    - y538 x68: 「製品定例 12月第3週」 17/26 太 `rowTitle` 文字
    - y548 x36: アイコン `.docRichtext` 20×20 ｜ アイコン `.chevronRight` 16×16
    - y563 x68: 「12/18(金) 31:05 の発言」 13/20 `metadata` 薄い文字
  - y610 x20: 「ここから続きを聞けます」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「続けて質問」 ／ アイコン `.paperclip`（続けて質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `SAtt` 添付と連携を選ぶ 済
- ファイル: `AIChatAttachmentSheet` `AIPluginMenu` `AIComposerAttachmentAction`
- 気をつけること: つないでいない連携は「つなぐ」。項目は今あるものだけ
- 見本:
  - 前の画面の上に出る面: y140から下（幅390、上の角38）。後ろの画面は変えない
  - y174 カード（82×88、x16、角22、白）
    - y192 x45: アイコン `.camera` 24×24
    - y192 x37: 「カメラ」 13/20 `metadata` 文字
  - y174 カード（82×88、x108、角22、白）
    - y192 x137: アイコン `.photo` 24×24
    - y192 x136: 「写真」 13/20 `metadata` 文字
  - y174 カード（82×88、x200、角22、白）
    - y192 x229: アイコン `.doc` 24×24
    - y192 x215: 「ファイル」 13/20 `metadata` 文字
  - y174 カード（82×88、x292、角22、白）
    - y192 x321: アイコン `.mic` 24×24
    - y192 x320: 「音声」 13/20 `metadata` 文字
  - y278 カード（358×106、x16、角24、白）
    - y294 x32: アイコン `.gCircle` 22×22 ｜ 「Web検索」 17/26 `body` 文字
    - y347 x32: アイコン `.docOnDoc` 22×22 ｜ 「コピーした文を入れる」 17/26 `body` 文字
  - y402 x20: 「ライブラリから」 15/23 太 `secondary 太め` 文字
  - y431 カード（358×52、x16、角24、白）: アイコン `.folderBadgeQuestionmark` 22×22 ｜ 「議事録と資料を選ぶ」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
  - y501 x20: 「スキル」 15/23 太 `secondary 太め` 文字 ｜ 「すべて」 13/20 `metadata` 薄い文字
  - y530 カード（358×137、x16、角24、白）
    - y544 x66: 「会議の準備」 17/26 `body` 文字
    - y553 x32: アイコン `.wandAndStars` 22×22
    - y569 x66: 「前回の内容から、話すことを並べる」 13/20 `metadata` 薄い文字
    - y613 x66: 「お礼のメール」 17/26 `body` 文字
    - y622 x32: アイコン `.envelope` 22×22
    - y638 x66: 「決まったことを入れて下書きする」 13/20 `metadata` 薄い文字
  - y685 x20: 「連携」 15/23 太 `secondary 太め` 文字
  - y714 カード（358×106、x16、角24、白）
    - y730 x32: アイコン `.calendar` 22×22 ｜ 「カレンダー」 17/26 `body` 文字
    - y783 x32: アイコン `.envelope` 22×22 ｜ 「Gmail」 17/26 `body` 文字 ｜ 「つなぐ」 15/23 太 `secondary 太め` 文字

### `SDraft` タスクの下書き 済
- ファイル: `AgentTaskDraftEditor`
- 気をつけること: 同じタスクが登録済みの時は、初めからチェックを外す
- 見本:
  - 前の画面の上に出る面: y250から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる）
  - y282 x144: 「タスクにする」 17/26 太 `rowTitle` 文字 中央
  - y332 x20: 「回答から4件見つかりました。追加するものを選んでください。」 15/23 `secondary` 薄い文字
  - y400 x56: 「見積もりを送る」 17/26 太 `rowTitle` 文字
  - y411 x25: アイコン `.checkmark` 15×15 ｜ アイコン `.pencil` 18×18
  - y423 x56: 「佐藤さん · 12/28(月)」 13/20 `metadata` 薄い文字 ｜ 顔 20×20
  - y473 x56: 「案内の下書きを作る」 17/26 太 `rowTitle` 文字
  - y484 x25: アイコン `.checkmark` 15×15 ｜ アイコン `.pencil` 18×18
  - y496 x56: 「田中さん · 1/6(水)」 13/20 `metadata` 薄い文字 ｜ 顔 20×20
  - y546 x56: 「印刷会社に入稿日を聞く」 17/26 太 `rowTitle` 文字
  - y557 x25: アイコン `.checkmark` 15×15 ｜ アイコン `.pencil` 18×18
  - y571 x56: 「担当と期限はまだ」 13/20 `metadata` 薄い文字
  - y619 x56: 「会議室を予約する」 17/26 太 `rowTitle` 文字
  - y630 x352: アイコン `.pencil` 18×18
  - y642 x56: 「もう登録されています」 13/20 `metadata` 薄い文字 ｜ 顔 20×20
  - y758 ボタン（350×52、x20、角26、文字）: 「3件を追加」 17 太 `rowTitle` 白 中央

### `AkMove` チャットからワークへ 済
- ファイル: `AIMessageView` `AskAIHandoffCard`（新しい）
- 気をつけること: くわしく調べる方がよい質問の時だけ出す。「ここで短く答える」を押したら、いつもの回答
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「Ask AI」 ／ アイコン `.clockArrowCirclepath`（チャット履歴） ／ アイコン `.squareAndPencil`（新しいチャット）
  - y106 面（350×44、x20、角22、selection）: 「チャット」 15/23 太 `secondary 太め` 文字 ｜ 「ワーク」 15/23 `secondary` 文字
  - y168 面（334×72、x36、角24、selection）: 「展示会の出し方と費用を、うちに合わせて調べて」 17/26 `body` 文字 中央
  - y262 x20: 「調べる所が多いので、ワークで進めるのがよさそうです。終わったら、ここにもお知らせします。」 17/28 `body` 文字
  - y360 カード（350×194、x20、角24、白）
    - y379 x72: 「くわしく調べる」 17/26 太 `rowTitle` 文字
    - y388 x38: アイコン `.gCircle` 22×22
    - y404 x72: 「4つの順で · 5〜10分くらい」 13/20 `metadata` 薄い文字
    - y434 x38: 「費用の内訳、小さい区画での見せ方、準備の日程、自分たちの記録との合わせ方」 15/23 `secondary` 薄い文字
    - y507 x46: 「ここで短く答える」 17 太 `rowTitle` 文字 ｜ 「ワークで進める」 17 太 `rowTitle` 白
  - 下（ガラス）: 「続けて質問」 ／ アイコン `.paperclip`（続けて質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `AkTask` ワーク 済
- ファイル: `AskAIWorkView`（新しい） `AskAIWorkRow`（新しい） `ResidentAgentsView` `JobsStatusView`
- 気をつけること: 今ある「決まった時間の依頼」「確認待ち」「進行中の処理」をここに集める。元の入口も残す
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「Ask AI」 ／ アイコン `.clockArrowCirclepath`（終わったワーク） ／ アイコン `.ellipsis`（その他）
  - y106 面（350×44、x20、角22、selection）: 「チャット」 15/23 `secondary` 文字 ｜ 「ワーク」 15/23 太 `secondary 太め` 文字
  - y164 カード（350×120、x20、角24、白）
    - y183 x38: 「展示会の出し方と費用」 17/26 太 `rowTitle` 文字
    - y208 x38: 「14件を読みました · あと4分くらい」 13/20 `metadata` 薄い文字
    - y236 x38: 1日の線 MemoraDayLine 110×32 ｜ 「3 / 4」 13/20 `metadata` 薄い文字
  - y302 x24: 「確認してほしいこと」 15/23 太 `secondary 太め` 文字 ｜ 「2件」 13/20 `metadata` 薄い文字
  - y331 カード（350×137、x20、角24、白）
    - y345 x70: 「印刷会社へのメール」 17/26 太 `rowTitle` 文字
    - y354 x36: アイコン `.envelope` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y370 x70: 「下書きができました。送ってよいですか」 13/20 `metadata` 薄い文字
    - y414 x70: 「カレンダーに3件入れる」 17/26 太 `rowTitle` 文字
    - y423 x36: アイコン `.calendarBadgePlus` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y439 x70: 「入稿日、確認日、公開日」 13/20 `metadata` 薄い文字
  - y486 x24: 「決まった時間に動くもの」 15/23 太 `secondary 太め` 文字
  - y515 カード（350×68、x20、角24、白）
    - y529 x70: 「朝の予定まとめ」 17/26 `body` 文字
    - y538 x36: アイコン `.clock` 22×22
    - y554 x70: 「平日 8:00 · 次は12/28(月)」 13/20 `metadata` 薄い文字
  - y664 カード（161×42、x16、角21、白）: アイコン `.gCircle` 18×18 ｜ 「くわしく調べる」 15 `secondary` 文字
  - y664 カード（131×42、x185、角21、白）: アイコン `.docRichtext` 18×18 ｜ 「文書を作る」 15 `secondary` 文字
  - y664 カード（161×42、x324、角21、白）: アイコン `.play` 18×18 ｜ 「スライドを作る」 15 `secondary` 文字
  - 下（ガラス）: 「任せたいことを書く」 ／ アイコン `.paperclip`（任せたいことを書く） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `WbPlan` くわしく調べる 始める前 済
- ファイル: `ResearchPlanSheet`（新しい） `ResearchPlan` `ResearchLoop`
- 気をつけること: 「今月の無料分」の行は `FeatureFlags` で隠す（下の「無料分」を読む）
- 見本:
  - 前の画面の上に出る面: y90から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「くわしく調べる」
  - y173 x20: 「小さな会社の、展示会の出し方と費用」 20/30 太 `sectionHeading` 文字
  - y220 x20: 「この順で調べます」 15/23 太 `secondary 太め` 文字
  - y249 カード（358×275、x16、角24、白）
    - y263 x60: 「かかる費用の内訳」 17/26 太 `rowTitle` 文字
    - y273 x32: 「1」 17 `body` 薄い文字
    - y288 x60: 「区画、装飾、印刷、人」 13/20 `metadata` 薄い文字
    - y332 x60: 「小さい区画での見せ方」 17/26 太 `rowTitle` 文字
    - y342 x32: 「2」 17 `body` 薄い文字
    - y357 x60: 「うまくいった例」 13/20 `metadata` 薄い文字
    - y401 x60: 「準備の日程」 17/26 太 `rowTitle` 文字
    - y411 x32: 「3」 17 `body` 薄い文字
    - y426 x60: 「いつまでに何をするか」 13/20 `metadata` 薄い文字
    - y470 x60: 「自分たちの記録と合わせる」 17/26 太 `rowTitle` 文字
    - y480 x32: 「4」 17 `body` 薄い文字
    - y495 x60: 「予算と、決まっていること」 13/20 `metadata` 薄い文字
  - y536 x20: 「順番と内容を直す」 15/23 太 `secondary 太め` 文字
  - y575 カード（358×158、x16、角24、白）
    - y591 x32: アイコン `.waveform` 22×22 ｜ 「自分の記録も使う」 17/26 `body` 文字
    - y644 x32: アイコン `.clock` 22×22 ｜ 「目安の時間」 17/26 `body` 文字 ｜ 「5〜10分」 17/26 `body` 薄い文字
    - y696 x32: アイコン `.rectangleOnRectangleAngled` 22×22 ｜ 「今月の無料分」 17/26 `body` 文字 ｜ 「あと2回」 17/26 `body` 薄い文字
  - y758 ボタン（350×52、x20、角26、文字）: 「調べ始める」 17 太 `rowTitle` 白 中央

### `WbRun` くわしく調べる 途中 済
- ファイル: `ResearchProgressView`（新しい） `ResearchLoop`
- 気をつけること: 今の調査は2分まで・画面を開いている間だけ。「ほかの画面を見ていても続きます」は、続けられる間だけ出す
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「展示会の出し方と費用」 ／ アイコン `.xmark`（やめる）
  - y146 x80: 1日の線 MemoraDayLine 230×62
  - y263 x105: 「日程を調べています」 20/30 太 `sectionHeading` 文字 中央
  - y292 x94: 「14件を読みました · あと4分くらい」 13/20 `metadata` 薄い文字 中央
  - y348 x54: 「かかる費用の内訳」 17/26 `body` 文字
  - y357 x20: アイコン `.checkmarkCircle` 22×22
  - y373 x54: 「5件から」 13/20 `metadata` 薄い文字
  - y421 x54: 「小さい区画での見せ方」 17/26 `body` 文字
  - y430 x20: アイコン `.checkmarkCircle` 22×22
  - y446 x54: 「6件から」 13/20 `metadata` 薄い文字
  - y494 x54: 「準備の日程」 17/26 太 `rowTitle` 文字
  - y519 x54: 「主催者の案内を読んでいます」 13/20 `metadata` 薄い文字
  - y567 x54: 「自分たちの記録と合わせる」 17/26 `body` 薄い文字
  - y576 x20: アイコン `.circleDotted` 22×22
  - y592 x54: 「このあと」 13/20 `metadata` 薄い文字
  - y730 x21: 「ほかの画面を見ていても続きます。できたらお知らせします」 13/20 `metadata` 薄い文字
  - y758 ボタン（350×52、x20、角26、白）: 「ホームに戻る」 17 太 `rowTitle` 文字 中央

### `WbDone` くわしく調べる できあがり 済
- ファイル: `WebResearchDetailView` `WebResearchReport`
- 気をつけること: 表は本文の中の数字だけで作る
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「調べたこと」 ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y108 x20: 「小さな会社の、展示会の出し方と費用」 24/34 太 `memoraDrawingTitle` 文字
  - y176 x20: 「12/25(金) 17:20 · Web 18件 · 記録 2件」 13/20 `metadata` 薄い文字
  - y216 x20: 「小さい区画なら、全部で45万円前後が目安です 。いちばん効くのは、見せるものを1つにしぼることでした 。」 17/28 `body` 文字 ｜ 「4」 11/18 文字
  - y275 x180: 「7」 11/18 文字
  - y318 x20: 「費用の内訳」 20/30 太 `sectionHeading` 文字
  - y350 カード（350×151、x20、角24、白）
    - y368 x36: 「区画」 15/23 `secondary` 文字 ｜ 「22万円」 15/23 `secondary` 文字
    - y400 x36: 「装飾」 15/23 `secondary` 文字 ｜ 「11万円」 15/23 `secondary` 文字
    - y432 x36: 「印刷」 15/23 `secondary` 文字 ｜ 「7万円」 15/23 `secondary` 文字
    - y464 x36: 「人」 15/23 `secondary` 文字 ｜ 「5万円」 15/23 `secondary` 文字
  - y523 x20: 「自分たちに合わせると」 20/30 太 `sectionHeading` 文字
  - y557 x35: 「印刷は1月10日の入稿に間に合わせる」 17/26 `body` 文字
  - y582 x35: 「製品定例の決定と同じ日です」 13/20 `metadata` 薄い文字
  - y609 x35: 「案内の3枚を、そのまま使える」 17/26 `body` 文字
  - y657 x20: 「たしかめた方がよいこと」 20/30 太 `sectionHeading` 文字 ｜ 「2件」 13/20 `metadata` 薄い文字
  - y691 x35: 「費用は、去年の記事がもとです」 17/26 `body` 文字
  - y716 x35: 「今年の料金はまだ出ていません」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「この内容に質問」 ／ アイコン `.paperclip`

### `AkOk` 確認してから動かす 済
- ファイル: `AgentApprovalCard` `AgentApprovalSheet`（新しい）
- 気をつけること: 押すまで外は何も変わらない。今の確認の仕組み（期限、取り消し）を変えない
- 見本:
  - 前の画面の上に出る面: y236から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる）
  - y268 x105: 「カレンダーに3件入れる」 17/26 太 `rowTitle` 文字 中央
  - y318 x20: 「「製品定例 12月第3週」で決まった日です。外すものがあれば、チェックを取ってください。」 15/23 `secondary` 薄い文字
  - y378 カード（358×206、x16、角24、白）
    - y392 x44: 「JAN」 10/12 赤(danger) ｜ 「案内の確認」 17/26 太 `rowTitle` 文字
    - y405 x339: アイコン `.checkmark` 15×15
    - y406 x48: 「8」 20/24 文字
    - y417 x88: 「14:00 · 佐藤さん、鈴木さん」 13/20 `metadata` 薄い文字
    - y461 x44: 「JAN」 10/12 赤(danger) ｜ 「印刷の入稿」 17/26 太 `rowTitle` 文字
    - y474 x339: アイコン `.checkmark` 15×15
    - y475 x41: 「10」 20/24 文字
    - y486 x88: 「12:00 まで」 13/20 `metadata` 薄い文字
    - y530 x44: 「JAN」 10/12 赤(danger) ｜ 「公開日」 17/26 太 `rowTitle` 文字
    - y543 x339: アイコン `.checkmark` 15×15
    - y544 x41: 「20」 20/24 文字
    - y555 x88: 「1日」 13/20 `metadata` 薄い文字
  - y600 カード（358×52、x16、角24、白）: アイコン `.calendar` 22×22 ｜ 「入れるカレンダー」 17/26 `body` 文字 ｜ 「仕事」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y670 x20: 「押すまで、カレンダーは変わりません。」 13/20 `metadata` 薄い文字
  - y708 ボタン（350×52、x20、角26、文字）: 「3件を入れる」 17 太 `rowTitle` 白 中央
  - y782 x165: 「入れない」 15 `secondary` 薄い文字 中央

### `WbLimit` 今月の無料分を使った時 済
- ファイル: `ResearchLimitSheet`（新しい）
- 気をつけること: 部品だけ作り、`FeatureFlags` で隠す
- 見本:
  - 前の画面の上に出る面: y196から下（幅390、上の角38）。後ろの画面は変えない
  - y236 x95: 絵 `ink` 200×150
  - y392 x51: 「今月の無料分を使いました」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y431 x90: 「1月1日に、また3回使えます」 17/26 `body` 薄い文字 中央
  - y474 カード（350×206、x20、角24、白）
    - y488 x70: 「チャットで短く聞く」 17/26 `body` 文字
    - y497 x36: アイコン `.chatBubble` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y513 x70: 「Web検索は、あと18回使えます」 13/20 `metadata` 薄い文字
    - y557 x70: 「自分のキーを使う」 17/26 `body` 文字
    - y566 x36: アイコン `.key` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y582 x70: 「料金はキーの持ち主に請求されます」 13/20 `metadata` 薄い文字
    - y626 x70: 「プランに入る」 17/26 `body` 文字
    - y635 x36: アイコン `.creditcard` 22×22 ｜ 「準備中」 13/20 `metadata` 薄い文字
    - y651 x70: 「月の回数が増えます」 13/20 `metadata` 薄い文字
  - y702 x24: 「途中まで調べたものは、ワークに残っています。」 13/20 `metadata` 薄い文字
  - y758 ボタン（350×52、x20、角26、文字）: 「チャットで聞く」 17 太 `rowTitle` 白 中央

## さわった時の反応

| 済 | 名前 | 場所 | いつ | 動き | 震え |
|---|---|---|---|---|---|
| 済 | チャットとワークの切り替え | `SearchView` | 切り替えた時 | 中身が、つまみと同じ向きに動く（出る方40pt・0.2秒、入る方44pt・0.35秒）。つまみは `MemoraSectionPicker` のまま | .selection |
| 済 | 送信 | `AIComposerBar`・`AIMessageView` | 送った時 | `MemoraSendGlyph(icon:)` と `.memoraSentBubble(isNew:)`。履歴を開いた時は動かさない | .tap |
| 済 | 話して聞く | `AIComposerBar` | マイクを押した時 | 黒い面が、マイクの丸から左へ0.40秒で伸びて欄になる。中に声の線（白） | なし（声を録るため） |
| 済 | Web検索を入れる | `AIComposerBar` | 入れた時・切った時 | 地球が横に1回半まわり（0.7秒、easeOut）、黒がアイコンから0.35秒で広がる。切る時は0.25秒で戻る | .selection |
| 済 | AIの調べもの | `AgentActivityView` | 見ている間に1つ終わった時 | `MemoraDoneIcon(icon:isDone:size: 16)` | なし |
| 済 | 回答の書き終わり | `AIResponseActionBar` | 見ている間に終わった時に1回 | `MemoraClosingMark(writes:)` | なし |
| | 答えを止める | `AIComposerBar`・`AIMessageView` | 止めた時 | 四角が0.3倍・丸くなって0.15秒で消え、矢印が下8ptから0.26秒で出る。書きかけの下に「ここで止めました」 | .tap |
| | 出典を見る | `AIAnswerSourceViews` | 本文の番号を押した時 | 番号が1.45倍・白黒が逆になり0.6秒で戻る。元のカードが上へ7pt・2ptの枠で応える（0.25秒、戻りはばね0.35秒） | .tap |
| 済 | 引っぱって新しいチャット | `ConversationPullToNewChat` | 引いている間 | `MemoraPullMark(progress: pull / limit)`。今の触覚は残す | 今のまま |
| | ワークに任せる | `AskAIHandoffCard`・`SearchView` | 「ワークで進める」 | カードが0.96に縮み（0.12秒）、「ワーク」の文字へ0.43秒で飛んで消える。数の丸が0→1のばね、文字が1.12→1 | .tap（届いた時） |
| 済 | 確かめてから入れる | `AgentApprovalSheet` | 許可して1つ入るたび | 日付タイルが0.32秒おきに、カレンダーの絵へ0.30秒で入る。絵は1.1倍・−3°ではねる。全部入ったら「入れました」。**本当に入った分だけ**動かす | .selection（入るたび） |
| 済 | ワークができあがる | `ResearchProgressView` | 見ている間に終わった時 | 最後の棒が伸び切り、`MemoraDoneFlower(width: 124)`。1.25秒後に「調べ終わりました」 | .success |
| 済 | 考え中・短い待ち | `AIMessageView` | 待っている間 | `MemoraWritingMark`。文字は動かさない | なし |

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

- [x] `ConversationPullToNewChat` — いつ: 引いている間 — 使う部品: `MemoraSpinner` を `MemoraPullMark(progress: pull / limit)` に替える。今の透明度・大きさの変化と触覚は残す
- [x] `AIResponseActionBar` の左のロゴ — いつ: 見ている間に回答が終わった時に1回。履歴を開いた時は動かさない — 使う部品: `MemoraClosingMark(writes:)`
- [x] `AgentActivityView` の各行の絵 — いつ: 見ている間にその操作が終わった時 — 使う部品: `status(_:)` の完了を `MemoraDoneIcon(icon: step.icon, isDone: step.state == .done, size: 16)` にする。実行中も同じ部品（`isDone: false`）。失敗と「実行せず」は今のまま
- [x] `AIHistoryView` — 変えること: 日付ごとに分ける（今日・昨日・日付）。2行目は「どこに聞いたか · 時刻」。区切り線はまとまりの中だけ
- [x] `AgentPromptSuggestionsView`・`AIQuestionView`（始まり） — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: ロゴ、文、候補
- [ ] `SearchView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: しぼり込み、「Memoraに聞く」、見出し、結果。文字を打って変わった時は動かさない
- [x] `AIHistoryView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 日付、行
- [x] 送信する — 使うもの: `Image(icon: actionSymbol)` を `MemoraSendGlyph(icon: actionSymbol)`。声の入力の送信も同じ — 場所: `AIComposerBar`
- [ ] しぼり込む — 使うもの: `.memoraChipPop(isOn:)`、件数に `.memoraCount(件数)` — 場所: `SearchView`、`LibraryView`、`TasksView`
- [ ] 開く・閉じる — 使うもの: `MemoraOpenArrow(isOpen:)` — 場所: `CollapsibleInsightSection`、`AIReplyActionsRow`、人物の開閉の行。標準の `DisclosureGroup` はそのまま
- [x] `ConversationAttachmentView`、質問欄の添付 — 変えたあと: ファイルの場所を直接渡す入り口が要るなら、`MemoraFileIconStore` に `URL` を受ける関数を足す

## 無料分について
「無料で少し試せる → 足りない人はプランか自分のキー」は決まっていますが、数えて支払うサーバーがまだありません。`FeatureFlags.isFreeResearchAllowanceEnabled` が `false` の間は、残り回数・使い切った画面・プランの行を出しません。自分のキーでは今も使えます。動いていないのに「あと2回」などと出さないこと。

## 終わりの印
- 上の全画面が見本どおりで、`check_owner.py` が合格。
- 自分の作業場所に記録（commit）が1つ以上ある。push はしない。
- `docs/renewal/requests/ask.md` に、共通への要望、直しが要るテスト、できなかった所、実機で見る所を書いた（なければ「なし」）。

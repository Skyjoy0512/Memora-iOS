# 2E ライブラリ・タスク・人物（21画面）

受け持ち名: `library`。画像は `docs/renewal/screens/<名前>.png` と `<名前>-dark.png`。画像が見られない時は、下の書き出しだけで作れます。

## 守ること
- **画面はこのとおりで決まりです。** 並び、文、大きさを変えたり、足したりしない。迷ったら見本に合わせる。
- **今ある機能は1つも消さない。** 見本に描いていない項目（エラー、最大の文字の並び、メニューの中身など）は今のまま残す。見本の名前・日付・件数は例なので、画面に固定しない。
- 直してよいのは、`docs/renewal/owners.json` の自分の行のファイルと、自分で新しく作るファイルだけ。`shared` とほかの受け持ちは直さない。足りない物は `docs/renewal/requests/library.md` に「何を・どこに・なぜ」を1行ずつ書き、まとめに任せる。
- 位置の数字（y、x）は幅390の見本の目安。固定の座標にせず、部品と余白（`MemoraSpacing`）で組む。色は `MemoraPalette`、文字は `MemoraTypography` の役割だけ。
- Liquid Glass はそのまま。白い丸や枠線で代用しない。
- 1つの型に1つのファイル。`#Preview` は書かない。保存の形、ID、読み上げの名前、識別子（`accessibilityIdentifier`）は変えない。
- 動きは「視差効果を減らす」で止める。録音・保存・画面の切り替えを、動きのために待たせない。

## 確かめ方（ここでは短く）
1. 3〜4画面ごとに `bitrig build`（Debug）を1回。
2. `python3 -B docs/renewal/check_owner.py --lane library`、`python3 -B tools/checks/test_design_consistency.py`、`test_words.py`、`test_liquid_glass.py`、`check-motion-policy.py`。
3. 自分の画面だけを、シミュレーターで開いて見本の画像と見比べる（ライトとダーク、文字を最大で1回）。
4. **全部の検査、E2E、見た目の見本の更新はしない。** まとめで1回だけする。文や操作を変えたせいで直しが要るテストは、名前を requests に書く。
5. 同じ理由で2回失敗したら止めて、requests に書いて次へ進む。

## 新しく作るファイル
`App/FolderSettingsSheet.swift` `App/PersonFacePickerSheet.swift`

## 画面

書き方: 「文」 大きさ/行の高さ 太さ `役割` 色。｜は同じ行に並ぶもの。

### `QLib` ライブラリ 済
- ファイル: `LibraryView` `LibraryFolderRow`
- 気をつけること: 一覧表示の見本。グリッド表示も残し、カードの角24・面は `card`
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ライブラリ」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.ellipsis`（その他）
  - y118 x20: アイコン `.tray` 21×21 ｜ 「未分類」 17 `body` 文字 ｜ 「3」 15 `secondary` 薄い文字
  - y162 x20: アイコン `.docOnDoc` 21×21 ｜ 「すべてのファイル」 17 `body` 文字 ｜ 「48」 15 `secondary` 薄い文字
  - y206 x20: アイコン `.starFill` 21×21 ｜ 「お気に入り」 17 `body` 文字 ｜ 「5」 15 `secondary` 薄い文字
  - y258 x20: 「フォルダ」 20/30 太 `sectionHeading` 文字 ｜ 「新しい順」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronDown` 14×14
  - y300 x78: 「製品」 17/26 太 `rowTitle` 文字
  - y308 x30: アイコン `.paintpalette` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y323 x78: 「記録 18件 · 今日」 13/20 `metadata` 薄い文字
  - y369 x78: 「調査」 17/26 太 `rowTitle` 文字
  - y377 x30: フォルダの図柄 `folder.megaphone` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y392 x78: 「記録 9件 · 今日」 13/20 `metadata` 薄い文字
  - y438 x78: 「会社」 17/26 太 `rowTitle` 文字
  - y446 x30: アイコン `.briefcase` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y461 x78: 「記録 12件 · 昨日」 13/20 `metadata` 薄い文字
  - y507 x78: 「商談」 17/26 太 `rowTitle` 文字
  - y515 x30: フォルダの図柄 `folder.handshake` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y530 x78: 「記録 6件 · 12/21」 13/20 `metadata` 薄い文字
  - y576 x78: 「勉強会」 17/26 太 `rowTitle` 文字
  - y584 x30: アイコン `.graduationcap` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y599 x78: 「記録 3件 · 12/14」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「ライブラリに質問」 ／ アイコン `.paperclip`（ライブラリに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `VFold` フォルダ 済
- ファイル: `SpaceDetailView` `FolderOverviewContent` `FolderWorkspaceHeader`
- 気をつけること: 概要。節の順番と出す条件は `DESIGN.md` のとおり
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「製品」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.ellipsis`（その他）
  - y110 カード（350×76、x20、角24、白）
    - y125 x49: 「DEC」 10/12 赤(danger) ｜ 「次の会議」 13/20 `metadata` 薄い文字
    - y139 x310: 「19:00」 15 `secondary` 薄い文字
    - y142 x46: 「25」 20/24 文字 ｜ 「製品定例」 17/26 太 `rowTitle` 文字
  - y210 x20: 「残っているタスク」 20/30 太 `sectionHeading` 文字 ｜ 「3件」 13/20 `metadata` 薄い文字
  - y244 x20: アイコン `.circle` 22×22 ｜ 「見積もりを送る」 17/26 `body` 文字
  - y282 x20: アイコン `.circle` 22×22 ｜ 「案内の下書きを作る」 17/26 `body` 文字
  - y338 x20: 「最近決まったこと」 20/30 太 `sectionHeading` 文字 ｜ 「5件」 13/20 `metadata` 薄い文字
  - y370 x29: 「·」 17/28 `body` 薄い文字 ｜ 「公開日は1月20日にする」 17/28 `body` 文字
  - y404 x29: 「·」 17/28 `body` 薄い文字 ｜ 「案内は3枚に減らす」 17/28 `body` 文字
  - y458 x20: 「最近のファイル」 20/30 太 `sectionHeading` 文字 ｜ 「すべて」 13/20 `metadata` 薄い文字
  - y502 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字
  - y528 x20: 「今日 16:30 · 32分」 13/20 `metadata` 薄い文字
  - y578 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字
  - y604 x20: 「今日 11:20 · 24分」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「このフォルダに質問」 ／ アイコン `.paperclip`（このフォルダに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `LFold` 新しいフォルダ 済
- ファイル: `FolderCreationSheet` `FolderIconPickerSheet` `FolderIconPicker`
- 気をつけること: 図柄は6列。選んだものは2ptの枠。
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「新しいフォルダ」
  - y90 x342: アイコン `.checkmark` 21×21
  - y148 面（96×96、x147、角27、selection）: フォルダの図柄 `folder.rocket` 56×56
  - y260 カード（358×56、x16、角24、白）: 「新機能の準備」 20/30 太 `sectionHeading` 文字 中央
  - y344 x20: 「図柄」 15/23 太 `secondary 太め` 文字
  - y373 カード（358×194、x16、角24、白）
    - y399 x46: アイコン `.folder` 27×27 ｜ アイコン `.briefcase` 27×27 ｜ フォルダの図柄 `folder.book-open` 27×27 ｜ フォルダの図柄 `folder.chart-column` 27×27 ｜ アイコン `.cupAndSaucer` 27×27 ｜ フォルダの図柄 `folder.flask-conical` 27×27
    - y457 x46: アイコン `.gCircle` 27×27 ｜ アイコン `.graduationcap` 27×27 ｜ フォルダの図柄 `folder.handshake` 27×27 ｜ フォルダの図柄 `folder.heart` 27×27 ｜ アイコン `.lightbulb` 27×27 ｜ アイコン `.mappin` 27×27
    - y515 x46: フォルダの図柄 `folder.megaphone` 27×27 ｜ アイコン `.paintpalette` 27×27 ｜ フォルダの図柄 `folder.rocket` 27×27 ｜ フォルダの図柄 `folder.scale` 27×27 ｜ アイコン `.iphone` 27×27 ｜ アイコン `.wrench` 27×27
  - y575 x20: 「あとから「その他」で変更できます」 13/20 `metadata` 薄い文字
  - y617 x20: 「ライブラリの一番上に作ります（あと2階層）」 13/20 `metadata` 薄い文字

### `QSearch` 検索 済
- ファイル: `RecordSearchSheet`
- 気をつけること: 「〜をMemoraに聞く」はいつも一番上
- 見本:
  - 上（ガラス）: アイコン `.magnifyingglass` ／ 「公開日」 ／ アイコン `.xmarkCircle` ／ アイコン `.checkmark`（完了）
  - y104 ボタン（76×34、x20、角17、文字）: 「今月」 15 `secondary` 白 ｜ アイコン `.chevronDown` 13×13
  - y104 ボタン（61×34、x104、角17、白）: 「人」 15 `secondary` 文字 ｜ アイコン `.chevronDown` 13×13
  - y104 ボタン（106×34、x173、角17、白）: 「フォルダ」 15 `secondary` 文字 ｜ アイコン `.chevronDown` 13×13
  - y156 ボタン（350×54、x20、角18、白）: ロゴ MemoraSymbol(.compact) 34×15 ｜ 「「公開日」をMemoraに聞く」 17/26 `body` 文字 中央 ｜ アイコン `.chevronRight` 16×16
  - y232 x20: 「会話」 20/30 太 `sectionHeading` 文字 ｜ 「3件」 13/20 `metadata` 薄い文字
  - y275 x20: 「製品定例 12月第3週」 17/26 太 `rowTitle` 文字
  - y298 x20: 「準備が間に合うなら、 は1月20日で…」 15/23 `secondary` 文字 ｜ 「公開日」 15/23 `secondary` 文字 中央
  - y321 x20: 「12/18(金) · 田中さん 16:20」 13/20 `metadata` 薄い文字
  - y369 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字
  - y392 x20: 「までに画面を3枚まで減らす」 15/23 `secondary` 文字 ｜ 「公開日」 15/23 `secondary` 文字
  - y415 x20: 「12/25(金) · 要約」 13/20 `metadata` 薄い文字
  - y463 x20: 「製品定例 12月第2週」 17/26 太 `rowTitle` 文字
  - y486 x20: 「は来週あらためて決めましょう。」 15/23 `secondary` 文字 ｜ 「公開日」 15/23 `secondary` 文字
  - y509 x20: 「12/11(金) · 田中さん 8:12」 13/20 `metadata` 薄い文字
  - y563 x20: 「タスク」 20/30 太 `sectionHeading` 文字 ｜ 「1件」 13/20 `metadata` 薄い文字
  - y598 x20: アイコン `.circle` 22×22 ｜ 「を案内に入れる」 17/26 `body` 文字 ｜ 「公開日」 17/26 `body` 文字
  - y625 x54: 「1/8(金)」 13/20 `metadata` 薄い文字

### `SFiles` ファイルの一覧 済
- ファイル: `LibraryCollectionView` `LibraryRecordRow` `LibraryFileRow` `AllMeetingsView`
- 気をつけること: しぼり込みは `MemoraSectionPicker`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「すべてのファイル」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.ellipsis`（その他）
  - y108 面（77×40、x20、角20、selection）: 「すべて」 15/23 太 `secondary 太め` 文字
  - y119 x120: 「議事録」 15/23 `secondary` 薄い文字 ｜ 「資料」 15/23 `secondary` 薄い文字 ｜ 「成果物」 15/23 `secondary` 薄い文字
  - y166 x20: 「48件」 13/20 `metadata` 薄い文字 ｜ 「新しい順」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronDown` 14×14
  - y206 x54: 「料金プランの検討」 17/26 太 `rowTitle` 文字
  - y215 x20: アイコン `.waveform` 22×22 ｜ アイコン `.ellipsis` 20×20
  - y231 x54: 「今日 16:30 · 32分 · 製品」 13/20 `metadata` 薄い文字
  - y279 x54: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字
  - y288 x20: アイコン `.waveform` 22×22 ｜ アイコン `.ellipsis` 20×20
  - y304 x54: 「今日 14:00 · 1時間5分 · 調査」 13/20 `metadata` 薄い文字
  - y352 x54: 「案内の進め方」 17/26 太 `rowTitle` 文字
  - y361 x20: アイコン `.docRichtext` 22×22 ｜ アイコン `.ellipsis` 20×20
  - y377 x54: 「文書 · 今日 16:40 · 製品」 13/20 `metadata` 薄い文字
  - y425 x54: 「印刷の見積もり」 17/26 太 `rowTitle` 文字
  - y434 x20: アイコン `.doc` 22×22 ｜ アイコン `.ellipsis` 20×20
  - y450 x54: 「PDF · 昨日 · 製品」 13/20 `metadata` 薄い文字
  - y498 x54: 「案内のたたき台」 17/26 太 `rowTitle` 文字
  - y507 x20: アイコン `.play` 22×22 ｜ アイコン `.ellipsis` 20×20
  - y523 x54: 「スライド 6枚 · 昨日 · 製品」 13/20 `metadata` 薄い文字
  - y571 x54: 「展示会の申し込みページ」 17/26 太 `rowTitle` 文字
  - y580 x20: アイコン `.link` 22×22 ｜ アイコン `.ellipsis` 20×20
  - y596 x54: 「リンク · 12/22 · 会社」 13/20 `metadata` 薄い文字
  - y644 x54: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字
  - y653 x20: アイコン `.waveform` 22×22 ｜ アイコン `.ellipsis` 20×20
  - y669 x54: 「昨日 10:00 · 45分 · 会社」 13/20 `metadata` 薄い文字
  - y717 x54: 「ホワイトボード」 17/26 太 `rowTitle` 文字
  - y726 x20: アイコン `.photo` 22×22 ｜ アイコン `.ellipsis` 20×20
  - y742 x54: 「写真 3枚 · 12/21 · 調査」 13/20 `metadata` 薄い文字

### `SFChat` フォルダのチャット 済
- ファイル: `ProjectChatsView` `FolderChatSuggestionsView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.ellipsis`（その他）
  - y111 x90: 「製品」 24/34 太 `memoraDrawingTitle` 文字
  - y120 x32: アイコン `.paintpalette` 32×32
  - y145 x90: 「議事録 18 · 資料 6 · 成果物 4」 13/20 `metadata` 薄い文字
  - y184 面（94×40、x190、角20、selection）: 「チャット」 15/23 太 `secondary 太め` 文字
  - y195 x37: 「概要」 15/23 `secondary` 薄い文字 ｜ 「ファイル」 15/23 `secondary` 薄い文字 ｜ 「成果物」 15/23 `secondary` 薄い文字
  - y248 x20: 「聞いてみる」 20/30 太 `sectionHeading` 文字
  - y278 x20: 「このフォルダの中だけを見て答えます」 13/20 `metadata` 薄い文字
  - y312 x20: 「前の会議から変わったことは？」 17/26 `body` 文字 ｜ アイコン `.arrowUpRight` 17×17
  - y365 x20: 「最近決まったことをまとめて」 17/26 `body` 文字 ｜ アイコン `.arrowUpRight` 17×17
  - y418 x20: 「期限を過ぎているタスクは？」 17/26 `body` 文字 ｜ アイコン `.arrowUpRight` 17×17
  - y478 x20: 「前のチャット」 20/30 太 `sectionHeading` 文字 ｜ 「2件」 13/20 `metadata` 薄い文字
  - y522 x20: 「公開日、いつになったっけ？」 17/26 太 `rowTitle` 文字
  - y534 x354: アイコン `.chevronRight` 16×16
  - y547 x20: 「昨日 16:20」 13/20 `metadata` 薄い文字
  - y595 x20: 「案内を3枚にした理由は？」 17/26 太 `rowTitle` 文字
  - y607 x354: アイコン `.chevronRight` 16×16
  - y620 x20: 「12/21(月) 15:30」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「このフォルダに質問」 ／ アイコン `.paperclip`（このフォルダに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `SDeci` 決まったことの一覧 済
- ファイル: `KnowledgeLedgerView` `KnowledgeItemDetailView` `KnowledgeOverviewView`
- 気をつけること: 「前の決定」は取り消し線。根拠の件数は本当の数だけ
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「決まったこと」 ／ アイコン `.ellipsis`（その他）
  - y108 面（350×44、x20、角22、selection）: 「決まったこと」 15/23 太 `secondary 太め` 文字 ｜ 「まだ決まっていない」 15/23 `secondary` 文字
  - y174 x20: 「12月18日(金) 製品定例」 13/20 `metadata` 薄い文字
  - y208 x20: 「公開日は1月20日にする」 17/26 太 `rowTitle` 文字
  - y218 x350: アイコン `.checkmarkCircle` 20×20
  - y233 x20: 「田中さん · 根拠 2件」 13/20 `metadata` 薄い文字
  - y281 x20: 「最初の案内は3枚に減らす」 17/26 太 `rowTitle` 文字
  - y291 x350: アイコン `.checkmarkCircle` 20×20
  - y306 x20: 「佐藤さん · 根拠 1件」 13/20 `metadata` 薄い文字
  - y354 x20: 「問い合わせ窓口を1つにまとめる」 17/26 太 `rowTitle` 文字
  - y366 x308: 「確認待ち」 13/20 `metadata` 文字
  - y379 x20: 「鈴木さん · 根拠 1件」 13/20 `metadata` 薄い文字
  - y432 x20: 「12月11日(金) 製品定例」 13/20 `metadata` 薄い文字
  - y466 x20: 「値段は上げない」 17/26 太 `rowTitle` 文字
  - y476 x350: アイコン `.checkmarkCircle` 20×20
  - y491 x20: 「佐藤さん · 根拠 3件」 13/20 `metadata` 薄い文字
  - y539 x20: 「公開日は1月12日にする」 17/26 太 `rowTitle` 薄い文字
  - y551 x308: 「前の決定」 13/20 `metadata` 文字
  - y564 x20: 「12/18に変わりました」 13/20 `metadata` 薄い文字
  - y617 ボタン（350×52、x20、角26、白）: アイコン `.docRichtext` 20×20 ｜ 「引き継ぎの文書を作る」 17 太 `rowTitle` 文字 中央

### `SFSet` フォルダの設定 済
- ファイル: `FolderRulesView` `AutoFilingSeriesPickerSheet` `FolderIconPickerSheet` `FolderSettingsSheet`（新しい）
- 気をつけること: 今は「その他」のメニューに分かれている操作を、1枚のシートにまとめる。メニューの項目も残す
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「フォルダの設定」
  - y90 x342: アイコン `.checkmark` 21×21
  - y138 面（96×96、x147、角27、selection）
    - y158 x167: アイコン `.paintpalette` 56×56
    - y214 x223: アイコン `.pencil` 19×19
  - y254 カード（358×105、x16、角24、白）
    - y270 x32: 「名前」 17/26 `body` 文字 ｜ 「製品」 17/26 `body` 薄い文字
    - y323 x32: 「ライブラリの上に固定」 17/26 `body` 文字
  - y381 x20: 「自動で入れる会議」 15/23 太 `secondary 太め` 文字
  - y410 カード（358×190、x16、角24、白）
    - y424 x66: 「製品定例」 17/26 太 `rowTitle` 文字
    - y433 x32: アイコン `.calendar` 22×22
    - y449 x66: 「毎週金曜 19:00 · 前回 12/18」 13/20 `metadata` 薄い文字
    - y493 x66: 「デザインの相談」 17/26 太 `rowTitle` 文字
    - y502 x32: アイコン `.calendar` 22×22
    - y518 x66: 「隔週水曜 11:00 · 止めています」 13/20 `metadata` 薄い文字
    - y563 x32: アイコン `.plus` 22×22 ｜ 「カレンダーから選ぶ」 17/26 `body` 文字
  - y610 x20: 「カレンダーの予定から録音を始めると、このフォルダに入ります。」 13/20 `metadata` 薄い文字
  - y668 カード（358×104、x16、角24、白）
    - y683 x32: アイコン `.folder` 22×22 ｜ 「別のフォルダの中へ移す」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
    - y736 x32: 「フォルダを削除」 17/26 `body` 赤(danger)

### `SMat` 資料の詳細 済
- ファイル: `ProjectSourceDetailView`
- 気をつけること: 要約・本文・元のファイルの切り替え
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「資料」 ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y110 x20: 「印刷の見積もり」 24/34 太 `memoraDrawingTitle` 文字
  - y144 x20: 「PDF · 4ページ · 12/24(木) に追加」 13/20 `metadata` 薄い文字 ｜ アイコン `.docRichtext` 14×14
  - y164 x20: 「製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y202 面（64×40、x20、角20、selection）: 「要約」 15/23 太 `secondary 太め` 文字
  - y213 x107: 「本文」 15/23 `secondary` 薄い文字 ｜ 「元のファイル」 15/23 `secondary` 薄い文字
  - y266 x20: 「要点」 20/30 太 `sectionHeading` 文字
  - y300 x35: 「3枚なら12万円、5枚なら17万円」 17/26 `body` 文字
  - y325 x35: 「2ページ」 13/20 `metadata` 薄い文字
  - y352 x35: 「入稿は1月10日の正午まで」 17/26 `body` 文字
  - y377 x35: 「3ページ」 13/20 `metadata` 薄い文字
  - y404 x35: 「色の直しは1回まで料金に入っている」 17/26 `body` 文字
  - y429 x35: 「3ページ」 13/20 `metadata` 薄い文字
  - y474 x20: 「使われている所」 20/30 太 `sectionHeading` 文字 ｜ 「2件」 13/20 `metadata` 薄い文字
  - y518 x20: 「製品定例 12月第3週」 17/26 太 `rowTitle` 文字
  - y530 x354: アイコン `.chevronRight` 16×16
  - y543 x20: 「議事録 · 12/18(金)」 13/20 `metadata` 薄い文字
  - y591 x20: 「案内の進め方」 17/26 太 `rowTitle` 文字
  - y603 x354: アイコン `.chevronRight` 16×16
  - y616 x20: 「成果物 · 12/25(金)」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「この資料に質問」 ／ アイコン `.paperclip`（この資料に質問）

### `SDoc` 成果物の詳細 済
- ファイル: `DocumentDetailView` `ArtifactSourceDetailView`
- 気をつけること: 「もとにした記録」は本当の出典だけ
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「文書」 ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y110 x20: 「案内の進め方」 24/34 太 `memoraDrawingTitle` 文字
  - y144 x20: 「12/25(金) 16:40 に作成 · 製品」 13/20 `metadata` 薄い文字
  - y180 カード（84×38、x20、角19、白）: 「直す」 15/23 `secondary` 文字 ｜ アイコン `.pencil` 17×17
  - y180 カード（112×38、x112、角19、白）: 「前の版 2」 15/23 `secondary` 文字 ｜ アイコン `.clockArrowCirclepath` 17×17
  - y240 x20: 「公開日の1月20日に合わせて、案内を3枚で作る。1枚目だけ先に見せ、残りは反応を見てから出す。」 17/28 `body` 文字
  - y342 x20: 「進める順番」 20/30 太 `sectionHeading` 文字
  - y376 x35: 「1月6日までに下書きを作る」 17/26 `body` 文字
  - y408 x35: 「1月8日に、佐藤さんと鈴木さんが見る」 17/26 `body` 文字
  - y440 x35: 「1月10日の正午までに入稿する」 17/26 `body` 文字
  - y488 x20: 「気をつけること」 20/30 太 `sectionHeading` 文字
  - y520 x20: 「印刷は、色の直しが1回まで。2回目からは料金がかかる。」 17/28 `body` 文字
  - y594 x20: 「もとにした記録」 20/30 太 `sectionHeading` 文字 ｜ 「2件」 13/20 `metadata` 薄い文字
  - y638 x52: 「製品定例 12月第3週」 17/26 太 `rowTitle` 文字
  - y648 x20: アイコン `.waveform` 20×20 ｜ アイコン `.chevronRight` 16×16
  - y663 x52: 「12/18(金) 16:20 の発言」 13/20 `metadata` 薄い文字
  - y711 x52: 「印刷の見積もり」 17/26 太 `rowTitle` 文字
  - y721 x20: アイコン `.docRichtext` 20×20 ｜ アイコン `.chevronRight` 16×16
  - y736 x52: 「PDF · 3ページ」 13/20 `metadata` 薄い文字

### `SAdd` 資料の追加 済
- ファイル: `ProjectSourceAddSheet` `ProjectSourceIntakeSheet`
- 見本:
  - 前の画面の上に出る面: y190から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる）
  - y222 x144: 「ノートと資料」 17/26 太 `rowTitle` 文字 中央
  - y270 カード（358×52、x16、角24、白）: 「入れる場所」 17/26 `body` 文字 ｜ 「製品」 17/26 `body` 薄い文字 ｜ 「変更」 15/23 太 `secondary 太め` 文字
  - y350 x80: 「ノートを書く」 17/26 太 `rowTitle` 文字
  - y358 x31: アイコン `.squareAndPencil` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y375 x80: 「会議のメモや、思いついたこと」 13/20 `metadata` 薄い文字
  - y418 x80: 「リンクを貼る」 17/26 太 `rowTitle` 文字
  - y426 x31: アイコン `.link` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y443 x80: 「Webページ、動画」 13/20 `metadata` 薄い文字
  - y486 x80: 「ファイルを選ぶ」 17/26 太 `rowTitle` 文字
  - y494 x31: アイコン `.doc` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y511 x80: 「PDF、Word、PowerPoint、Excel」 13/20 `metadata` 薄い文字
  - y554 x80: 「写真を選ぶ」 17/26 太 `rowTitle` 文字
  - y562 x31: アイコン `.photo` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y579 x80: 「写っている文字も読み取ります」 13/20 `metadata` 薄い文字
  - y622 x80: 「カメラで撮る」 17/26 太 `rowTitle` 文字
  - y630 x31: アイコン `.camera` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y647 x80: 「ホワイトボードや紙の資料」 13/20 `metadata` 薄い文字
  - y690 x80: 「ライブラリから選ぶ」 17/26 太 `rowTitle` 文字
  - y698 x31: アイコン `.rectangleOnRectangleAngled` 24×24 ｜ アイコン `.chevronRight` 16×16
  - y715 x80: 「もう入れてある資料を、ここでも使う」 13/20 `metadata` 薄い文字

### `SDocs` 成果物の一覧 済
- ファイル: `DocumentsView` `LibraryKnowledgeCard`
- 気をつけること: DOCX・PPTX がある時だけ `MemoraFileIcon`（純正の絵）
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「成果物」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.plus`（新しく作る）
  - y108 面（77×40、x20、角20、selection）: 「すべて」 15/23 太 `secondary 太め` 文字
  - y119 x120: 「文書」 15/23 `secondary` 薄い文字 ｜ 「スライド」 15/23 `secondary` 薄い文字 ｜ 「メール」 15/23 `secondary` 薄い文字 ｜ 「会社の書式」 15/23 `secondary` 薄い文字
  - y173 x20: スライドの縮小 76×43 ｜ アイコン `.chevronRight` 16×16
  - y174 x108: 「案内のたたき台」 17/26 太 `rowTitle` 文字
  - y199 x108: 「スライド 6枚 · 昨日 · 製品」 13/20 `metadata` 薄い文字
  - y244 x36: 紙の絵 MemoraDrawnTemplateThumb 43×57 ｜ アイコン `.chevronRight` 16×16
  - y253 x108: 「案内の進め方」 17/26 太 `rowTitle` 文字
  - y278 x108: 「文書 · 今日 16:40 · 製品」 13/20 `metadata` 薄い文字
  - y328 x36: 紙の絵 MemoraDrawnTemplateThumb 43×57 ｜ アイコン `.chevronRight` 16×16
  - y337 x108: 「12月第3週の週報」 17/26 太 `rowTitle` 文字
  - y362 x108: 「文書 · 昨日 · 会社」 13/20 `metadata` 薄い文字
  - y417 x108: 「佐藤さんへのお礼」 17/26 太 `rowTitle` 文字
  - y424 x45: アイコン `.envelope` 26×26 ｜ アイコン `.chevronRight` 16×16
  - y442 x108: 「メールの下書き · 12/22」 13/20 `metadata` 薄い文字
  - y491 x20: スライドの縮小 76×43 ｜ アイコン `.chevronRight` 16×16
  - y492 x108: 「調査の報告」 17/26 太 `rowTitle` 文字
  - y517 x108: 「スライド 9枚 · 12/18 · 調査」 13/20 `metadata` 薄い文字
  - y562 x36: 紙の絵 MemoraDrawnTemplateThumb 43×57 ｜ アイコン `.chevronRight` 16×16
  - y571 x108: 「採用の条件まとめ」 17/26 太 `rowTitle` 文字
  - y596 x108: 「文書 · 12/16 · 会社」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「何を作りますか」 ／ アイコン `.paperclip`（何を作りますか） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `SSlide` スライドの編集 済
- ファイル: `PresentationEditorView` `PresentationSlideEditor`
- 気をつけること: スライドの見た目は変えない
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「案内のたたき台」 ／ アイコン `.arrowUturnBackward`（戻す） ／ アイコン `.squareAndArrowUp`（共有）
  - y108 カード（350×201、x20、角24、白）
    - y134 x45: 「案内は 3枚で始める」 20/30 太 `sectionHeading` 文字
    - y131 x225: 絵 120×150
    - y201 x45: 「1枚目だけ先に出し、 反応を見て残りを決める」 12/16 `caption` 薄い文字
  - y327 x20: スライドの縮小 92×52 ｜ スライドの縮小 92×52 ｜ スライドの縮小 92×52 ｜ スライドの縮小 92×52
  - y381 x62: 「1」 13/20 `metadata` 薄い文字 ｜ 「2」 13/20 `metadata` 薄い文字 ｜ 「3」 13/20 `metadata` 薄い文字 ｜ 「4」 13/20 `metadata` 薄い文字
  - y419 x24: 「この1枚」 15/23 太 `secondary 太め` 文字
  - y448 カード（350×104、x20、角24、白）
    - y463 x36: 「題名」 17/26 `body` 文字 ｜ 「案内は3枚で始める」 17/26 `body` 薄い文字
    - y516 x36: 「並べ方」 17/26 `body` 文字 ｜ 「文と棒グラフ」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y570 カード（350×88、x20、角24、白）
    - y583 x36: 「話すこと」 13/20 `metadata` 薄い文字
    - y583 x36: 「最初から全部は見せません。1枚目の反応で決めます。」 15/23 `secondary` 文字 ｜ アイコン `.pencil` 18×18
  - 下（ガラス）: 「この1枚をどう直しますか」 ／ アイコン `.paperclip`（この1枚をどう直しますか）

### `VTask` タスク 済
- ファイル: `TasksView` `TaskRow`
- 気をつけること: 完了は `MemoraCheckCircle` と `.memoraStruck`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「タスク」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.plus`（タスクを追加）
  - y114 x20: 「今日」 20/30 太 `sectionHeading` 文字 ｜ 「3件」 13/20 `metadata` 薄い文字
  - y156 x20: アイコン `.circle` 23×23 ｜ 「印刷の枚数を伝える」 17/26 太 `rowTitle` 文字
  - y180 x56: 「期限切れ · 12/24(木)」 13/20 `metadata` 赤(danger)
  - y227 x20: アイコン `.circle` 23×23 ｜ 「見積もりを送る」 17/26 太 `rowTitle` 文字
  - y251 x56: 「佐藤さん · 製品定例」 13/20 `metadata` 薄い文字
  - y298 x20: アイコン `.checkmarkCircle` 23×23 ｜ 「会場を予約する」 17/26 太 `rowTitle` #7D7D7D ｜ 取り消し線 .memoraStruck 119×8
  - y322 x56: 「田中さん · 採用の打ち合わせ」 13/20 `metadata` 薄い文字
  - y378 x20: 「これから」 20/30 太 `sectionHeading` 文字 ｜ 「4件」 13/20 `metadata` 薄い文字
  - y420 x20: アイコン `.circle` 23×23 ｜ 「案内の下書きを作る」 17/26 太 `rowTitle` 文字
  - y444 x56: 「1/6(水) · 田中さん」 13/20 `metadata` 薄い文字
  - y491 x20: アイコン `.circle` 23×23 ｜ 「窓口の番号を決める」 17/26 太 `rowTitle` 文字
  - y515 x56: 「1/8(金) · 鈴木さん」 13/20 `metadata` 薄い文字
  - y562 x20: アイコン `.circle` 23×23 ｜ 「印刷の入稿日を決める」 17/26 太 `rowTitle` 文字
  - y586 x56: 「1/10(日)」 13/20 `metadata` 薄い文字
  - y633 x20: アイコン `.circle` 23×23 ｜ 「公開日を案内に入れる」 17/26 太 `rowTitle` 文字
  - y657 x56: 「1/12(火)」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「タスクについて質問」 ／ アイコン `.paperclip`（タスクについて質問） ／ アイコン `.plus`（追加）

### `ETask` タスク 全部終わった時 済
- ファイル: `TasksView`
- 気をつけること: 全部終わった時。`MemoraEmptyState(illustration: .tasks, …)`。カップの湯気は動き続ける
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「タスク」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.plus`（タスクを追加）
  - y291 x79: 絵 `tasks` 232×174
  - y485 x99: 「全部終わりました」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y524 x60: 「新しいタスクができると、ここに出ます」 15/23 `secondary` 薄い文字 中央
  - 下（ガラス）: 「タスクについて質問」 ／ アイコン `.paperclip`（タスクについて質問） ／ アイコン `.plus`（追加）

### `LTask` 新しいタスク 済
- ファイル: `AddTaskView` `TaskAssigneeFields`
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「新しいタスク」
  - y90 x342: アイコン `.checkmark` 21×21
  - y138 カード（358×146、x16、角24、白）
    - y151 x32: 「案内の下書きを作る」 17/26 太 `rowTitle` 文字
    - y224 x32: 「メモ・完了条件」 17/26 `body` 薄い文字
  - y306 カード（358×106、x16、角24、白）
    - y320 x32: 「自分のタスク」 17/26 `body` 文字
    - y372 x32: 「担当」 17/26 `body` 文字 ｜ 顔 28×28 ｜ 「田中さん」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y434 カード（358×212、x16、角24、白）
    - y448 x32: 「期限を設定」 17/26 `body` 文字
    - y501 x32: 「期限」 17/26 `body` 文字 ｜ 「1月6日(水)」 17/26 `body` 薄い文字
    - y554 x32: 「期限に通知」 17/26 `body` 文字
    - y607 x32: 「通知の時刻」 17/26 `body` 文字 ｜ 「9:00」 17/26 `body` 薄い文字
  - y654 x20: 「通知は期限日の選んだ時刻に届きます」 13/20 `metadata` 薄い文字

### `JPeople` 人物 済
- ファイル: `PeopleView`
- 気をつけること: 顔は `PersonAvatar(name:size:photoData:)`（46）
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「人物」 ／ アイコン `.personBadgePlus`（人を追加）
  - y117 x20: 顔 46×46 ｜ アイコン `.chevronRight` 16×16
  - y120 x80: 「佐藤さん」 17/26 太 `rowTitle` 文字
  - y143 x80: 「記録 12件 · 今日」 13/20 `metadata` 薄い文字
  - y186 x20: 顔 46×46 ｜ アイコン `.chevronRight` 16×16
  - y189 x80: 「田中さん」 17/26 太 `rowTitle` 文字
  - y212 x80: 「記録 9件 · 今日」 13/20 `metadata` 薄い文字
  - y255 x20: 顔 46×46 ｜ アイコン `.chevronRight` 16×16
  - y258 x80: 「鈴木さん」 17/26 太 `rowTitle` 文字
  - y281 x80: 「記録 6件 · 昨日」 13/20 `metadata` 薄い文字
  - y324 x20: 顔 46×46 ｜ アイコン `.chevronRight` 16×16
  - y327 x80: 「高橋さん」 17/26 太 `rowTitle` 文字
  - y350 x80: 「記録 5件 · 12/22」 13/20 `metadata` 薄い文字
  - y393 x20: 顔 46×46 ｜ アイコン `.chevronRight` 16×16
  - y396 x80: 「伊藤さん」 17/26 太 `rowTitle` 文字
  - y419 x80: 「記録 3件 · 12/18」 13/20 `metadata` 薄い文字
  - y462 x20: 顔 46×46 ｜ アイコン `.chevronRight` 16×16
  - y465 x80: 「渡辺さん」 17/26 太 `rowTitle` 文字
  - y488 x80: 「記録 2件 · 12/11」 13/20 `metadata` 薄い文字
  - y531 x20: 顔 46×46 ｜ アイコン `.chevronRight` 16×16
  - y534 x80: 「山本さん」 17/26 太 `rowTitle` 文字
  - y557 x80: 「記録 1件 · 12/4」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `LPers` 人物の詳細 済
- ファイル: `PersonDetailView` `PersonSupplementarySections`
- 気をつけること: 顔は `PersonAvatar(…, size: 96, isIdle: true)`。概要・関連する記録はカード
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ アイコン `.ellipsis`（その他）
  - y108 x147: 顔 96×96
  - y214 x147: 「佐藤さん」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y254 x118: 「記録 12件 · 最新 12/25(金)」 13/20 `metadata` 薄い文字 中央
  - y300 x20: 「概要」 15/23 太 `secondary 太め` 文字
  - y329 カード（358×78、x16、角24、白）: 「公開日は1月20日。印刷を1月10日までに決めるのが条件です。」 17/28 `body` 文字
  - y431 x20: 「関連する記録」 15/23 太 `secondary 太め` 文字
  - y460 カード（358×137、x16、角24、白）
    - y471 x32: 「製品定例 12月第3週」 17/26 太 `rowTitle` 文字
    - y486 x342: アイコン `.chevronRight` 16×16
    - y497 x32: 「12/18(金) 19:00 · 48分」 13/20 `metadata` 薄い文字
    - y540 x32: 「ユーザーインタビュー」 17/26 太 `rowTitle` 文字
    - y555 x342: アイコン `.chevronRight` 16×16
    - y566 x32: 「12/25(金) 14:00 · 1時間5分」 13/20 `metadata` 薄い文字
  - y619 カード（358×104、x16、角24、白）
    - y632 x32: 「担当する未完了タスク」 17/26 `body` 文字 ｜ 「2」 17/26 `body` 薄い文字 ｜ アイコン `.chevronDown` 16×16
    - y684 x32: 「一緒の会議で残っていること」 17/26 `body` 文字 ｜ 「1」 17/26 `body` 薄い文字 ｜ アイコン `.chevronDown` 16×16
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `SFace` 顔を選ぶ 済
- ファイル: `PersonFacePickerSheet`（新しい） `PersonDetailView`
- 気をつけること: `MemoraFaceBook.shared.choose(_:for:)`。12の顔、写真を選ぶ、自動に戻す。人物の「…」メニューと、大きい顔を押した時に開く
- 見本:
  - 前の画面の上に出る面: y110から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる）
  - y142 x161: 「顔を選ぶ」 17/26 太 `rowTitle` 文字 中央 ｜ アイコン `.checkmark` 21×21
  - y190 x133: 顔 124×124
  - y323 x155: 「佐藤さん」 20/30 太 `sectionHeading` 文字 中央
  - y368 カード（358×276、x16、角24、白）
    - y394 x43: 顔 56×56 ｜ 顔 56×56 ｜ 顔 56×56 ｜ 顔 56×56
    - y478 x43: 顔 56×56 ｜ 顔 56×56 ｜ 顔 56×56 ｜ 顔 56×56
    - y562 x43: 顔 56×56 ｜ 顔 56×56 ｜ 顔 56×56 ｜ 顔 56×56
  - y662 カード（358×104、x16、角24、白）
    - y677 x32: アイコン `.photo` 22×22 ｜ 「写真を選ぶ」 17/26 `body` 文字
    - y729 x32: アイコン `.arrowCounterclockwise` 22×22 ｜ 「自動に戻す」 17/26 `body` 文字

### `SMkt` マーケットプレイス 済
- ファイル: `MarketplaceHomeView` `MarketplaceShelf` `MarketplaceListRow` `MarketplaceSearchBar`
- 気をつけること: 紙の絵は `MemoraDrawnTemplateThumb`
- 見本:
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「マーケットプレイス」 ／ アイコン `.ellipsis`（その他）
  - y108 面（77×40、x20、角20、selection）: 「すべて」 15/23 太 `secondary 太め` 文字
  - y119 x120: 「スキル」 15/23 `secondary` 薄い文字 ｜ 「テンプレート」 15/23 `secondary` 薄い文字 ｜ 「連携」 15/23 `secondary` 薄い文字
  - y174 x20: 「テンプレート」 20/30 太 `sectionHeading` 文字 ｜ 「すべて」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronRight` 14×14
  - y210 面（128×128、x20、角22、selection）: 紙の絵 MemoraDrawnTemplateThumb 68×91
  - y210 面（128×128、x160、角22、selection）: 紙の絵 MemoraDrawnTemplateThumb 68×91
  - y210 面（128×128、x300、角22、selection）: 紙の絵 MemoraDrawnTemplateThumb 68×91
  - y348 x20: 「定例会議」 15/23 太 `secondary 太め` 文字 ｜ 「商談」 15/23 太 `secondary 太め` 文字 ｜ 「取材」 15/23 太 `secondary 太め` 文字
  - y371 x20: 「進み具合と決定」 13/20 `metadata` 薄い文字 ｜ 「要望と次の一手」 13/20 `metadata` 薄い文字 ｜ 「話の順に残す」 13/20 `metadata` 薄い文字
  - y415 x20: 「スキル」 20/30 太 `sectionHeading` 文字 ｜ 「すべて」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronRight` 14×14
  - y461 x82: 「会議の準備」 17/26 太 `rowTitle` 文字
  - y467 x31: アイコン `.wandAndStars` 28×28 ｜ 「追加済み」 13/20 `metadata` 薄い文字
  - y486 x82: 「前回の内容から、話すことを並べる」 13/20 `metadata` 薄い文字
  - y538 x82: 「お礼のメール」 17/26 太 `rowTitle` 文字
  - y544 x31: アイコン `.envelope` 28×28 ｜ アイコン `.plus` 20×20
  - y563 x82: 「決まったことを入れて下書きする」 13/20 `metadata` 薄い文字
  - y623 x20: 「連携」 20/30 太 `sectionHeading` 文字 ｜ 「すべて」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronRight` 14×14
  - y669 x82: 「Gmail」 17/26 太 `rowTitle` 文字
  - y675 x31: アイコン `.envelope` 28×28 ｜ アイコン `.plus` 20×20
  - y694 x82: 「メールを探して読む。送りません」 13/20 `metadata` 薄い文字
  - y746 x82: 「Google Drive」 17/26 太 `rowTitle` 文字
  - y823 x82: 「みんなの投稿」 17/26 太 `rowTitle` 文字
  - y829 x31: アイコン `.person3` 28×28 ｜ 「準備中」 13/20 `metadata` 薄い文字
  - 下（ガラス）: アイコン `.externaldrive` ／ 「検索」 ／ アイコン `.magnifyingglass` ／ 「ファイルを探して読む」 ／ 「準備中」

### `SMktD` 追加するものの詳細 済
- ファイル: `MarketplaceDetailSheet` `MarketplaceDetailHero` `MarketplaceDetailFacts` `MarketplaceDetailFooter`
- 見本:
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「スキル」 ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y108 面（92×92、x20、角26、selection）: アイコン `.envelope` 52×52
  - y129 x130: 「お礼のメール」 24/34 太 `memoraDrawingTitle` 文字
  - y163 x130: 「提供: Memora」 13/20 `metadata` 薄い文字
  - y226 x20: 「会議のあとのお礼を下書きします。決まったことと、次にすることが入ります。」 17/28 `body` 文字
  - y304 x20: 「こう頼めます」 20/30 太 `sectionHeading` 文字
  - y338 面（350×48、x20、角22、selection）: 「今日の商談のお礼を書いて」 17/26 `body` 文字
  - y408 カード（350×156、x20、角24、白）
    - y424 x36: 「使うもの」 17/26 `body` 文字 ｜ 「議事録、タスク」 17/26 `body` 薄い文字
    - y476 x36: 「動かすAI」 17/26 `body` 文字 ｜ 「「使うAI」で選んだもの」 17/26 `body` 薄い文字
    - y528 x36: 「料金」 17/26 `body` 文字 ｜ 「選んだAIによります」 17/26 `body` 薄い文字
  - y588 x24: 「下書きは成果物に入ります。送る前に、自分で読んで直せます。」 13/20 `metadata` 薄い文字
  - y758 ボタン（350×52、x20、角26、文字）: 「追加する」 17 太 `rowTitle` 白 中央

## さわった時の反応

| 済 | 名前 | 場所 | いつ | 動き | 震え |
|---|---|---|---|---|---|
| | しぼり込む | `LibraryCollectionView`・`RecordSearchSheet`・`TasksView` | 押した時 | `.memoraChipPop(isOn:)`、件数は `.memoraCount(件数)` | .selection |
| | まとめて選ぶ | `LibraryCollectionView` | 選ぶ画面に入った時 | 行が右へ38pt（0.35秒）。丸は0.05秒ずつおくれて0.4倍から0.33秒のばね。チェックは0.3倍からのばね。上の「2件を選んでいます」は数字だけ入れ替わる | .selection（選ぶたび） |
| | 上に固定する | `LibraryFolderRow`・`LibraryFolderCard` | 固定した時 | ピンが（10, −34）・28°から0.25秒で刺さり、−12°→0°のばね0.3秒。0.4秒後に行が一番上へ0.45秒で動く | .tap |
| 済 | 図柄を選ぶ | `FolderIconPicker` | 選んだ時 | 選んだ絵が、上の大きい絵の場所へ0.36秒で飛び、1.12→1のばね（`matchedGeometryEffect`） | .selection |
| | 消す | 記録・タスク・成果物・人物 | スワイプ以外で消した時も | `withAnimation(reduceMotion ? nil : MemoraMotion.standard)` の中で行を消す。取り消しの輪は土台で済 | .tap |
| 済 | タスク完了 | `TaskRow` | 完了にした時 | `MemoraCheckCircle` と `.memoraStruck` | .tap |
| 済 | 全部終わりました | `TasksView` | 見ている間に最後の1つが終わった時 | `MemoraEmptyState(illustration: .tasks, …)` | .success |
| 済 | 顔を選ぶ | `PersonFacePickerSheet` | 選んだ時 | 大きい顔が 7°・下5pt→−4°→0°（全部で0.7秒）。その間0.58秒だけ口を開ける（`isSpeaking`）。選んだ枠は2pt、0.88→1のばね | .selection |
| 済 | 検索 | `RecordSearchSheet` | 文字を打った時 | 動かさない。ヒット語は `MemoraSearchHighlight` | なし |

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

- [ ] `AddTaskView`・`TaskEditView` — 変えること: 3つのまとまりにする：題名とメモ／担当／期限と通知。題名は太め。担当の行は右に顔と名前
- [x] `FolderCreationSheet`・`FolderIconPickerSheet` — 変えること: 上に選んだ図柄を96の面で大きく見せる。名前は20・中央。図柄は6列、選んだものは `textPrimary` の2ptの枠。右上はチェック
- [x] `PersonDetailView` — 変えること: 顔96・名前24を中央に。右上は「…」だけ。概要・関連する記録はカード、残りは今の開閉のまま
- [x] `LibraryView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 上の3つの行、「フォルダ」の見出し、フォルダの行
- [x] `SpaceDetailView`・`FolderOverviewContent` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 次の会議、見出し、タスク、決まったこと、ファイル
- [ ] `DocumentDetailView`・`ProjectSourceDetailView` — 題名（1文字ずつ）: 題名 — `.memoraEnter()` を付けるもの: 補足、本文のまとまり
- [x] `TasksView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 見出し、行
- [ ] `AddTaskView`・`TaskEditView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: まとまり3つ
- [ ] `DocumentsView`・`AllMeetingsView`・`ToolsView`・`FavoriteFoldersView`・`GlossaryView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 見出し、行
- [x] `FolderCreationSheet`・`FolderIconPickerSheet` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 大きい図柄、名前、図柄の一覧
- [ ] `PeopleManagerSheet`・`PeopleView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 行
- [x] `PersonDetailView` — 題名（1文字ずつ）: 名前 — `.memoraEnter()` を付けるもの: 補足、概要、記録、開閉の行
- [ ] フォルダの絵柄 — 場所: `FolderIconTile` を使う一覧 — 変えること: 行の `.memoraEnter()` だけ。絵柄は別に動かさない
- [x] 大きく見せる絵柄 — 場所: `FolderCreationSheet`・`FolderIconPickerSheet` — 変えること: `.memoraDrawIn(on: 選んだ絵柄)`。選ぶたびに書き直す
- [x] お気に入り — 使うもの: 絵柄を `MemoraFavoriteMoment(isFavorite:) { FolderIconTile(…) }` で包む — 場所: `LibraryFolderRow`、フォルダのカード
- [ ] しぼり込む — 使うもの: `.memoraChipPop(isOn:)`、件数に `.memoraCount(件数)` — 場所: `SearchView`、`LibraryView`、`TasksView`
- [ ] `CompanyTemplatesView`・`CompanyTemplateDetailView` — 変えたあと: `template.fileReference`、28
- [ ] `ProjectSourceThumbnail` — 変えたあと: 種類が `.document`・`.pdf` で、縮小画像も取り込み元のロゴもない時に `localFileReference` を渡す
- [ ] `LibraryKnowledgeCard`・`FolderOverviewContent`・`ProjectFilePickerSheet` — 変えたあと: 同じ決まり。成果物は、書き出したファイル（DOCX・PPTX）がある時だけ
- [ ] `DocumentDetailView` の書き出したファイルの行、`CompanyPresentationExportControls` — 変えたあと: `artifactFileReference`

## 終わりの印
- 上の全画面が見本どおりで、`check_owner.py` が合格。
- 自分の作業場所に記録（commit）が1つ以上ある。push はしない。
- `docs/renewal/requests/library.md` に、共通への要望、直しが要るテスト、できなかった所、実機で見る所を書いた（なければ「なし」）。

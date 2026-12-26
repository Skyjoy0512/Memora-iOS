# 2D ホームと録音（21画面）

受け持ち名: `home`。画像は `docs/renewal/screens/<名前>.png` と `<名前>-dark.png`。画像が見られない時は、下の書き出しだけで作れます。

## 守ること
- **画面はこのとおりで決まりです。** 並び、文、大きさを変えたり、足したりしない。迷ったら見本に合わせる。
- **今ある機能は1つも消さない。** 見本に描いていない項目（エラー、最大の文字の並び、メニューの中身など）は今のまま残す。見本の名前・日付・件数は例なので、画面に固定しない。
- 直してよいのは、`docs/renewal/owners.json` の自分の行のファイルと、自分で新しく作るファイルだけ。`shared` とほかの受け持ちは直さない。足りない物は `docs/renewal/requests/home.md` に「何を・どこに・なぜ」を1行ずつ書き、まとめに任せる。
- 位置の数字（y、x）は幅390の見本の目安。固定の座標にせず、部品と余白（`MemoraSpacing`）で組む。色は `MemoraPalette`、文字は `MemoraTypography` の役割だけ。
- Liquid Glass はそのまま。白い丸や枠線で代用しない。
- 1つの型に1つのファイル。`#Preview` は書かない。保存の形、ID、読み上げの名前、識別子（`accessibilityIdentifier`）は変えない。
- 動きは「視差効果を減らす」で止める。録音・保存・画面の切り替えを、動きのために待たせない。

## 確かめ方（ここでは短く）
1. 3〜4画面ごとに `bitrig build`（Debug）を1回。
2. `python3 -B docs/renewal/check_owner.py --lane home`、`python3 -B tools/checks/test_design_consistency.py`、`test_words.py`、`test_liquid_glass.py`、`check-motion-policy.py`。
3. 自分の画面だけを、シミュレーターで開いて見本の画像と見比べる（ライトとダーク、文字を最大で1回）。
4. **全部の検査、E2E、見た目の見本の更新はしない。** まとめで1回だけする。文や操作を変えたせいで直しが要るテストは、名前を requests に書く。
5. 同じ理由で2回失敗したら止めて、requests に書いて次へ進む。

## 新しく作るファイル
`App/HomeJournalCard.swift`

## 画面

書き方: 「文」 大きさ/行の高さ 太さ `役割` 色。｜は同じ行に並ぶもの。

### `JFirst` はじめてのホーム 済
- ファイル: `HomeView` `MemoraFirstRunGuide` `UpcomingEventCard`
- 気をつけること: まだ一度も記録がない時だけ。記録を消して0件になった時は `EHome`。「録音する」の動作は今のまま
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（リンクを追加） ／ アイコン `.magnifyingglass`（検索）
  - y110 カード（358×142、x16、角24、白）
    - y130 x336: アイコン `.xmark` 18×18
    - y133 x165: 「予定から、すぐ録音」 17/26 太 `rowTitle` 文字
    - y159 x165: 「次の会議をホームに出せます」 13/20 `metadata` 薄い文字
    - y138 x33: 絵 `calendar` 116×87
    - y199 x187: 「つなぐ」 17 太 `rowTitle` 白
  - y306 x20: 3つの絵 MemoraFirstRunGuide 350×131
  - y455 x61: 「録る」 17/26 太 `rowTitle` 文字 ｜ 「まとまる」 17/26 太 `rowTitle` 文字 中央 ｜ 「聞ける」 17/26 太 `rowTitle` 文字
  - y478 x52: 「話すだけ」 13/20 `metadata` 薄い文字 ｜ 「文字と要約に」 13/20 `metadata` 薄い文字 中央 ｜ 「あとで質問」 13/20 `metadata` 薄い文字
  - y527 x56: 「最初の会議を録ってみましょう」 20/30 太 `sectionHeading` 文字 中央
  - y580 ボタン（120×48、x135、角24、文字）: 「録音する」 17 太 `rowTitle` 白 中央
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `QHome` ホーム 済
- ファイル: `HomeView` `HomeMeetingNoteRow` `HomeCalendarCards` `MeetingRow`
- 気をつけること: 記録の行は線だけ（カードにしない）。予定は一番近い1つ
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（リンクを追加） ／ アイコン `.magnifyingglass`（検索）
  - y110 カード（350×72、x20、角24、白）
    - y126 x47: 「DEC」 10/12 赤(danger) ｜ 「製品定例」 17/26 太 `rowTitle` 文字
    - y134 x295: 「録音」 17 太 `rowTitle` 白
    - y140 x44: 「25」 20/24 文字
    - y149 x93: 「19:00 · 30分」 13/20 `metadata` 薄い文字
  - y206 x20: 「議事録」 20/30 太 `sectionHeading` 文字 ｜ 「日付順」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronDown` 14×14
  - y246 x20: 「今日」 13/20 `metadata` 薄い文字
  - y282 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字
  - y308 x20: 「16:30 · 32分 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y358 x20: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字
  - y384 x20: 「14:00 · 1時間5分 調査」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y434 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字
  - y460 x20: 「11:20 · 24分 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y505 x20: 「昨日」 13/20 `metadata` 薄い文字
  - y541 x20: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字
  - y567 x20: 「10:00 · 45分 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y617 x20: 「週のふりかえり」 17/26 太 `rowTitle` 文字
  - y643 x20: 「9:00 · 28分 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y693 x20: 「取材の準備」 17/26 太 `rowTitle` 文字
  - 下（ガラス）: 「17:30 · 21分 調査」 ／ 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.folder` ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `PHomeLoad` ホーム 読み込み中 済
- ファイル: `HomeView`
- 気をつけること: 読み込みは `MemoraSkeleton` 1つだけ
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（リンクを追加） ／ アイコン `.magnifyingglass`（検索）
  - y114 カード（350×79、x20、角24、白）: 読み込みの線 MemoraSkeleton 300×37
  - y218 x20: 「議事録」 20/30 太 `sectionHeading` 文字
  - y267 x20: 読み込みの線 MemoraSkeleton 350×320
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `EHome` ホーム 記録がない時 済
- ファイル: `HomeView`
- 気をつけること: 記録を消して0件になった時
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（リンクを追加） ／ アイコン `.magnifyingglass`（検索）
  - y211 x79: 絵 `minutes` 232×174
  - y405 x63: 「まだ議事録がありません」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y444 x83: 「会議を録音すると、文字起こしと 要約がひとつにまとまります」 15/23 `secondary` 薄い文字 中央
  - y507 ボタン（120×48、x135、角24、文字）: 「録音する」 17 太 `rowTitle` 白 中央
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `VSide` サイドバー 済
- ファイル: `FileSidebarView` `SidebarHeaderView` `SidebarAccountFooter`
- 気をつけること: 項目の順番は見本のとおり。ジャーナルは土台で追加済み
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー）
  - y0 面（391×844、x326、角44、背景）
    - y128 x374: 「DEC」 10/12 赤(danger) 濃さ0.6
    - y142 x371: 「25」 20/24 文字 濃さ0.6
    - y208 x347: 「議事録」 20/30 太 `sectionHeading` 文字 濃さ0.6
    - y248 x347: 「今日」 13/20 `metadata` 薄い文字 濃さ0.6
    - y284 x347: 「料金プランの検討」 17/26 太 `rowTitle` 文字 濃さ0.6
    - y310 x347: 「16:30 · 32分 製品」 13/20 `metadata` 薄い文字 濃さ0.6
    - y360 x347: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字 濃さ0.6
    - y386 x347: 「14:00 · 1時間5分 調査」 13/20 `metadata` 薄い文字 濃さ0.6
    - y436 x347: 「デザインの相談」 17/26 太 `rowTitle` 文字 濃さ0.6
    - y462 x347: 「11:20 · 24分 製品」 13/20 `metadata` 薄い文字 濃さ0.6
    - y507 x347: 「昨日」 13/20 `metadata` 薄い文字 濃さ0.6
    - y543 x347: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字 濃さ0.6
    - y569 x347: 「10:00 · 45分 会社」 13/20 `metadata` 薄い文字 濃さ0.6
  - y57 x24: ロゴ MemoraSymbol(.compact) 40×18 ｜ 「Memora」 28/31 太 文字 ｜ アイコン `.magnifyingglass` 22×22
  - y101 ボタン（288×48、x12、角14、selection）: 「ホーム」 17/26 太 `rowTitle` 文字 ｜ アイコン `.houseFill` 22×22
  - y162 x24: 「ライブラリ」 17/26 太 `rowTitle` 文字 ｜ アイコン `.folder` 22×22
  - y210 x24: 「ジャーナル」 17/26 太 `rowTitle` 文字 ｜ アイコン `.journal` 22×22
  - y258 x24: 「Ask AI」 17/26 太 `rowTitle` 文字 ｜ アイコン `.chatBubble` 22×22
  - y306 x24: 「マーケットプレイス」 17/26 太 `rowTitle` 文字 ｜ アイコン `.bag` 22×22
  - y354 x24: 「タスク」 17/26 太 `rowTitle` 文字 ｜ アイコン `.checkmarkSquare` 22×22
  - y402 x24: 「成果物」 17/26 太 `rowTitle` 文字 ｜ アイコン `.docRichtext` 22×22
  - y450 x24: 「人物」 17/26 太 `rowTitle` 文字 ｜ アイコン `.person2` 22×22
  - y505 x24: 「チャット履歴」 13/20 `metadata` 薄い文字
  - y538 x24: 「先週の決定をまとめて」 15/23 `secondary` 文字
  - y578 x24: 「公開日、いつになったっけ？」 15/23 `secondary` 文字
  - y618 x24: 「田中さんのタスクを教えて」 15/23 `secondary` 文字
  - y776 x76: 「このiPhone」 15/23 太 `secondary 太め` 文字
  - y786 x34: アイコン `.person` 20×20 ｜ アイコン `.gearshape` 22×22
  - y798 x76: 「設定」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問）

### `LMeet` 会議の前 済
- ファイル: `RecordingMethodSheet` `CalendarEventSheet`
- 気をつけること: 録音方法が1つの時は下の大きいボタン。2つある時は今の行のまま。「前回から」の中身 `MeetingBriefSection` は今のまま使う
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる）
  - y140 x32: 「DEC」 10/12 赤(danger) ｜ 「製品定例」 24/34 太 `memoraDrawingTitle` 文字
  - y159 x29: 「25」 20/24 文字
  - y172 x78: 「12月25日(金) 19:00〜19:30」 13/20 `metadata` 薄い文字
  - y214 カード（358×62、x16、角24、白）: アイコン `.folder` 22×22 ｜ 「保存先」 17/26 `body` 文字 ｜ 「製品」 17/26 `body` 薄い文字 ｜ 「変更」 15/23 太 `secondary 太め` 文字
  - y301 x20: 「前回から」 20/30 太 `sectionHeading` 文字
  - y344 x20: 「未完了のタスク 2」 15/23 太 `secondary 太め` 薄い文字
  - y367 x35: 「見積もりを送る」 17/26 `body` 文字
  - y397 x35: 「案内の下書きを作る」 17/26 `body` 文字
  - y441 x20: 「まだ決まっていないこと 1」 15/23 太 `secondary 太め` 薄い文字
  - y464 x35: 「料金ページの見出し」 17/26 `body` 文字
  - y508 x20: 「前回決まったこと 2」 15/23 太 `secondary 太め` 薄い文字
  - y531 x35: 「最初の案内は3枚に減らす」 17/26 `body` 文字
  - y561 x35: 「問い合わせ窓口を1つにまとめる」 17/26 `body` 文字
  - y758 ボタン（350×52、x20、角26、文字）: 「録音する」 17 太 `rowTitle` 白 中央

### `CalB1` つなぐ前のホーム 済
- ファイル: `UpcomingEventCard` `HomeCalendarCards` `HomeView`
- 気をつけること: つなぐ前。右上の「×」で閉じたら `CalF7`。閉じたことは端末に残し、もう出さない
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（録音デバイス） ／ アイコン `.magnifyingglass`（検索）
  - y110 カード（358×142、x16、角24、白）
    - y130 x336: アイコン `.xmark` 18×18
    - y136 x165: 「予定から、すぐ録音」 17/26 太 `rowTitle` 文字
    - y161 x165: 「次の会議をホームに出せます」 13/20 `metadata` 薄い文字
    - y138 x33: 絵 `calendar` 116×87
    - y203 x187: 「つなぐ」 17 太 `rowTitle` 白
  - y276 x20: 「議事録」 20/30 太 `sectionHeading` 文字 ｜ 「日付順」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronDown` 14×14
  - y314 x20: 「今日」 13/20 `metadata` 薄い文字
  - y349 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字
  - y374 x20: 「16:30 · 32分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y424 x20: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字
  - y449 x20: 「14:00 · 1時間5分 · 調査」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y499 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字
  - y524 x20: 「11:20 · 24分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y570 x20: 「昨日」 13/20 `metadata` 薄い文字
  - y605 x20: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字
  - y630 x20: 「10:00 · 45分 · 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y680 x20: 「週のふりかえり」 17/26 太 `rowTitle` 文字
  - 下（ガラス）: 「9:00 · 28分 · 会社」 ／ 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.folder` ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `CalB2` つなぐ先を選ぶ 済
- ファイル: `CalendarConnectionSheet`
- 気をつけること: Googleカレンダーは「準備中」（押せない）。「あとで」は閉じるだけ
- 見本:
  - 前の画面の上に出る面: y250から下（幅390、上の角38）。後ろの画面は変えない
  - y282 x79: 絵 `calendar` 232×174
  - y478 x52: 「予定と議事録を、ひとつに」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y518 x68: 「つなぐカレンダーを選んでください。」 15/23 `secondary` 薄い文字 中央
  - y559 カード（342×74、x24、角24、白）
    - y576 x78: 「iPhoneのカレンダー」 17/26 `body` 文字
    - y584 x41: アイコン `.calendar` 24×24 ｜ アイコン `.chevronRight` 16×16
    - y601 x78: 「Googleの予定も、入れてあれば出ます」 13/20 `metadata` 薄い文字
  - y643 カード（342×74、x24、角24、白）
    - y660 x78: 「Googleカレンダー」 17/26 `body` 薄い文字
    - y668 x41: アイコン `.calendar` 24×24 ｜ 「準備中」 13/20 `metadata` 薄い文字
    - y685 x78: 「Googleに直接つなぐ」 13/20 `metadata` 薄い文字
  - y780 x173: 「あとで」 15 `secondary` 薄い文字 中央

### `CalF3` つながりました 済
- ファイル: `CalendarConnectionSheet` `CalendarSelectionView`
- 気をつけること: 許可されたら同じシートの中で、この中身に切り替える。`MemoraDoneFlower`（幅120）と `.success`。家族・誕生日は初めはオフ
- 見本:
  - 前の画面の上に出る面: y196から下（幅390、上の角38）。後ろの画面は変えない
  - y228 x135: 絵 `MemoraDoneFlower` 120×90
  - y324 x111: 「つながりました」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y362 x75: 「ホームに出すカレンダーを選べます」 15/23 `secondary` 薄い文字 中央
  - y405 カード（350×275、x20、角24、白）
    - y419 x60: 「仕事」 17/26 `body` 文字
    - y444 x60: 「iCloud」 13/20 `metadata` 薄い文字
    - y488 x60: 「会議」 17/26 `body` 文字
    - y513 x60: 「Google」 13/20 `metadata` 薄い文字
    - y557 x60: 「家族」 17/26 `body` 文字
    - y582 x60: 「iCloud」 13/20 `metadata` 薄い文字
    - y626 x60: 「誕生日」 17/26 `body` 文字
    - y651 x60: 「連絡先」 13/20 `metadata` 薄い文字
  - y694 x24: 「あとから 設定 › 連携サービス で変えられます」 13/20 `metadata` 薄い文字
  - y758 ボタン（350×52、x20、角26、文字）: 「ホームに出す」 17 太 `rowTitle` 白 中央

### `CalF4` 予定が出たホーム 済
- ファイル: `UpcomingEventCard` `HomeCalendarCards`
- 気をつけること: 「録音」を押すと `RecordingMethodSheet`
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（録音デバイス） ／ アイコン `.magnifyingglass`（検索）
  - y110 カード（358×76、x16、角24、白）
    - y128 x43: 「DEC」 10/12 赤(danger) ｜ 「製品定例」 17/26 太 `rowTitle` 文字
    - y140 x40: 「25」 20/24 文字 ｜ 「録音」 17 太 `rowTitle` 白
    - y153 x88: 「19:00〜19:30」 13/20 `metadata` 薄い文字
  - y210 x20: 「議事録」 20/30 太 `sectionHeading` 文字 ｜ 「日付順」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronDown` 14×14
  - y248 x20: 「今日」 13/20 `metadata` 薄い文字
  - y283 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字
  - y308 x20: 「16:30 · 32分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y358 x20: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字
  - y383 x20: 「14:00 · 1時間5分 · 調査」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y433 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字
  - y458 x20: 「11:20 · 24分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y504 x20: 「昨日」 13/20 `metadata` 薄い文字
  - y539 x20: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字
  - y564 x20: 「10:00 · 45分 · 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y614 x20: 「週のふりかえり」 17/26 太 `rowTitle` 文字
  - y639 x20: 「9:00 · 28分 · 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `CalF5` 予定がない日 済
- ファイル: `UpcomingEventCard` `HomeCalendarCards`
- 気をつけること: 予定がない日。次の予定が分かる時だけ2行目を出す
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（録音デバイス） ／ アイコン `.magnifyingglass`（検索）
  - y117 x32: 「DEC」 10/12 赤(danger) ｜ 「今日はもう予定がありません」 17/26 太 `rowTitle` 文字
  - y131 x29: 「25」 20/24 文字
  - y142 x77: 「次は 12/28(月) 10:00 週の打ち合わせ」 13/20 `metadata` 薄い文字
  - y188 x20: 「議事録」 20/30 太 `sectionHeading` 文字 ｜ 「日付順」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronDown` 14×14
  - y226 x20: 「今日」 13/20 `metadata` 薄い文字
  - y261 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字
  - y286 x20: 「16:30 · 32分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y336 x20: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字
  - y361 x20: 「14:00 · 1時間5分 · 調査」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y411 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字
  - y436 x20: 「11:20 · 24分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y482 x20: 「昨日」 13/20 `metadata` 薄い文字
  - y517 x20: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字
  - y542 x20: 「10:00 · 45分 · 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y592 x20: 「週のふりかえり」 17/26 太 `rowTitle` 文字
  - y617 x20: 「9:00 · 28分 · 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `CalF6` 許可しなかった時 済
- ファイル: `CalendarConnectionSheet`
- 気をつけること: 断られた時。「設定を開く」は iPhone の設定の Memora の画面
- 見本:
  - 前の画面の上に出る面: y250から下（幅390、上の角38）。後ろの画面は変えない
  - y286 x105: 絵 `lock` 180×135
  - y443 x51: 「カレンダーを見られません」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y483 x29: 「iPhoneの設定で、Memoraにカレンダーを許可してください。録音は、つながなくても使えます。」 15/23 `secondary` 薄い文字
  - y547 カード（342×104、x24、角24、白）
    - y563 x40: 「1」 16 薄い文字 ｜ 「「設定を開く」を押す」 17/26 `body` 文字
    - y615 x40: 「2」 16 薄い文字 ｜ 「カレンダーを許可する」 17/26 `body` 文字
  - y704 ボタン（350×52、x20、角26、文字）: 「設定を開く」 17 太 `rowTitle` 白 中央
  - y780 x173: 「あとで」 15 `secondary` 薄い文字 中央

### `CalF7` ×で閉じたあと 済
- ファイル: `HomeView`
- 気をつけること: 下の知らせは4秒で消える。質問欄のすぐ上
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（録音デバイス） ／ アイコン `.magnifyingglass`（検索）
  - y114 x20: 「議事録」 20/30 太 `sectionHeading` 文字 ｜ 「日付順」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronDown` 14×14
  - y152 x20: 「今日」 13/20 `metadata` 薄い文字
  - y187 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字
  - y212 x20: 「16:30 · 32分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y262 x20: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字
  - y287 x20: 「14:00 · 1時間5分 · 調査」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y337 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字
  - y362 x20: 「11:20 · 24分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y408 x20: 「昨日」 13/20 `metadata` 薄い文字
  - y443 x20: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字
  - y468 x20: 「10:00 · 45分 · 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y518 x20: 「週のふりかえり」 17/26 太 `rowTitle` 文字
  - y543 x20: 「9:00 · 28分 · 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ 「あとから設定の「連携サービス」でつなげます」 ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `LAdd` 追加する 済
- ファイル: `CaptureMenuSheet` `CaptureAction`
- 気をつけること: 中身は今の項目のまま。絵を48の面に載せる
- 見本:
  - 前の画面の上に出る面: y574から下（幅390、上の角38）。後ろの画面は変えない
  - y623 x78: 「録音する」 17/26 太 `rowTitle` 文字
  - y633 x27: アイコン `.mic` 26×26
  - y649 x78: 「このiPhoneのマイクで録音します」 13/20 `metadata` 薄い文字
  - y695 x78: 「音声を取り込む」 17/26 太 `rowTitle` 文字
  - y705 x27: アイコン `.squareAndArrowDown` 26×26
  - y721 x78: 「保存済みの音声ファイルを読み込みます」 13/20 `metadata` 薄い文字 中央
  - y767 x78: 「ノートと資料を追加」 17/26 太 `rowTitle` 文字
  - y777 x27: アイコン `.squareAndPencil` 26×26
  - y793 x78: 「ノート、リンク、ファイル、写真」 13/20 `metadata` 薄い文字

### `RCompact` 録音中 済
- ファイル: `CaptureSessionView`
- 気をつけること: 声の線は `MemoraVoiceLine`（見本の画像では動きの途中）。録音の開始を待たせない
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（リンクを追加） ／ アイコン `.magnifyingglass`（検索）
  - y0 面（390×844、x0、角0、背景）
    - y126 x47: 「DEC」 10/12 赤(danger) 濃さ0.35 ｜ 「製品定例」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y134 x295: 「録音」 17 太 `rowTitle` 白 濃さ0.35
    - y140 x44: 「25」 20/24 文字 濃さ0.35
    - y149 x93: 「19:00 · 30分」 13/20 `metadata` 薄い文字 濃さ0.35
    - y206 x20: 「議事録」 20/30 太 `sectionHeading` 文字 濃さ0.35 ｜ 「日付順」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.chevronDown` 14×14
    - y246 x20: 「今日」 13/20 `metadata` 薄い文字 濃さ0.35
    - y282 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y308 x20: 「16:30 · 32分 製品」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y358 x20: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y384 x20: 「14:00 · 1時間5分 調査」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y434 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y449 x28: アイコン `.xmark` 21×21 ｜ 「製品定例」 17/26 太 `rowTitle` 文字 中央
    - y460 x20: 「11:20 · 24分 製品」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y505 x20: 「昨日」 13/20 `metadata` 薄い文字 濃さ0.35
    - y535 x166: 「録音中」 13/20 `metadata` 薄い文字 中央 ｜ 赤い点 MemoraRecordingDot 11×11
    - y541 x20: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y567 x20: 「10:00 · 45分 会社」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y566 x123: 「12:48」 52/58 文字 中央
    - y617 x20: 「週のふりかえり」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y643 x20: 「9:00 · 28分 会社」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y641 x45: 声の線 MemoraVoiceLine 300×75
    - y693 x20: 「取材の準備」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y778 x70: 「一時停止」 17 太 `rowTitle` 文字 ｜ 「終了して保存」 17 太 `rowTitle` 白
  - 下（ガラス）: 「17:30 · 21分 調査」 ／ 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.folder` ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `RPaused` 一時停止中 済
- ファイル: `CaptureSessionView`
- 気をつけること: 声の線は平らになって止まる
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（リンクを追加） ／ アイコン `.magnifyingglass`（検索）
  - y0 面（390×844、x0、角0、背景）
    - y126 x47: 「DEC」 10/12 赤(danger) 濃さ0.35 ｜ 「製品定例」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y134 x295: 「録音」 17 太 `rowTitle` 白 濃さ0.35
    - y140 x44: 「25」 20/24 文字 濃さ0.35
    - y149 x93: 「19:00 · 30分」 13/20 `metadata` 薄い文字 濃さ0.35
    - y206 x20: 「議事録」 20/30 太 `sectionHeading` 文字 濃さ0.35 ｜ 「日付順」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.chevronDown` 14×14
    - y246 x20: 「今日」 13/20 `metadata` 薄い文字 濃さ0.35
    - y282 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y308 x20: 「16:30 · 32分 製品」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y358 x20: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y384 x20: 「14:00 · 1時間5分 調査」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y434 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y449 x28: アイコン `.xmark` 21×21 ｜ 「製品定例」 17/26 太 `rowTitle` 文字 中央
    - y460 x20: 「11:20 · 24分 製品」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y505 x20: 「昨日」 13/20 `metadata` 薄い文字 濃さ0.35
    - y535 x162: 「一時停止中」 13/20 `metadata` 薄い文字 中央
    - y541 x20: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y567 x20: 「10:00 · 45分 会社」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y566 x123: 「12:48」 52/58 文字 中央
    - y617 x20: 「週のふりかえり」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y643 x20: 「9:00 · 28分 会社」 13/20 `metadata` 薄い文字 濃さ0.35 ｜ アイコン `.folder` 14×14
    - y641 x45: 声の線 MemoraVoiceLine 300×75
    - y693 x20: 「取材の準備」 17/26 太 `rowTitle` 文字 濃さ0.35
    - y778 x87: 「再開」 17 太 `rowTitle` 文字 ｜ 「終了して保存」 17 太 `rowTitle` 白
  - 下（ガラス）: 「17:30 · 21分 調査」 ／ 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.folder` ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `RLarge` 録音中 大きい表示 済
- ファイル: `CaptureSessionView` `CaptureSessionDetails`
- 気をつけること: 重要マークの数は右上の旗の横
- 見本:
  - y44 カード（390×800、x0、角34、白）
    - y79 x28: アイコン `.xmark` 21×21 ｜ 「2」 13 `metadata` 文字 ｜ アイコン `.flag` 21×21 ｜ アイコン `.ellipsis` 21×21
    - y258 x147: 「製品定例」 24/34 太 `memoraDrawingTitle` 文字 中央
    - y310 x166: 「録音中」 13/20 `metadata` 薄い文字 中央 ｜ 赤い点 MemoraRecordingDot 11×11
    - y346 x103: 「12:48」 68/74 文字 中央
    - y444 x25: 声の線 MemoraVoiceLine 340×85
    - y549 x144: 「保存先：製品」 13/20 `metadata` 薄い文字 中央 ｜ アイコン `.folder` 16×16
    - y724 x122: アイコン `.noteText` 18×18 ｜ 「メモ・文字起こし」 15 `secondary` 薄い文字 中央
    - y778 x70: 「一時停止」 17 太 `rowTitle` 文字 ｜ 「終了して保存」 17 太 `rowTitle` 白

### `RNotes` 録音中 文字起こし 済
- ファイル: `CaptureSessionView` `CaptureSessionDetails`
- 気をつけること: ノート・文字起こし・重要マークの切り替えは `MemoraSectionPicker(showsTrack: true)`
- 見本:
  - y44 カード（390×800、x0、角34、白）
    - y79 x28: アイコン `.xmark` 21×21 ｜ 「2」 13 `metadata` 文字 ｜ アイコン `.flag` 21×21 ｜ アイコン `.ellipsis` 21×21
    - y115 x89: 赤い点 MemoraRecordingDot 10×10 ｜ 「12:48」 20/30 文字 ｜ 声の線 MemoraVoiceLine 120×30
    - y171 x55: 「ノート」 15 `secondary` 薄い文字 ｜ 「文字起こし」 15 太 `secondary 太め` 文字 中央 ｜ 「重要マーク」 15 `secondary` 薄い文字
    - y225 x47: 「12:04」 12/16 `caption` 薄い文字
    - y231 x22: 赤い点 MemoraRecordingDot 13×13
    - y242 x47: 「公開日は1月20日でどうでしょう。」 17/28 `body` 文字
    - y287 x47: 「12:15」 12/16 `caption` 薄い文字
    - y293 x22: アイコン `.circle` 13×13
    - y304 x47: 「準備が間に合うなら、それで進めたいです。」 17/28 `body` 文字
    - y377 x47: 「12:31」 12/16 `caption` 薄い文字
    - y383 x22: 赤い点 MemoraRecordingDot 13×13
    - y394 x47: 「案内は3枚に減らして、先に見せます。」 17/28 `body` 文字 中央
    - y439 x47: 読み込みの線 MemoraSkeleton 220×18
    - y780 x123: アイコン `.chevronDown` 16×16 ｜ 「録音の概要に戻る」 15 `secondary` 薄い文字 中央

### `RHome` 録音中のホーム 済
- ファイル: `ActiveRecordingStrip` `HomeView`
- 気をつけること: 録音を続けたまま閉じた時。押すと録音画面へ戻る
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（リンクを追加） ／ アイコン `.magnifyingglass`（検索）
  - y110 ボタン（350×56、x20、角16、白）: 赤い点 MemoraRecordingDot 12×12 ｜ 「録音を続けています」 17/26 太 `rowTitle` 文字 ｜ ロゴ MemoraSymbol(.compact) 44×20 ｜ 「12:48」 15 `secondary` 文字
  - y190 x20: 「議事録」 20/30 太 `sectionHeading` 文字 ｜ 「日付順」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronDown` 14×14
  - y230 x20: 「今日」 13/20 `metadata` 薄い文字
  - y266 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字
  - y292 x20: 「16:30 · 32分 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y342 x20: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字
  - y368 x20: 「14:00 · 1時間5分 調査」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y418 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字
  - y444 x20: 「11:20 · 24分 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y489 x20: 「昨日」 13/20 `metadata` 薄い文字
  - y525 x20: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字
  - y551 x20: 「10:00 · 45分 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y601 x20: 「週のふりかえり」 17/26 太 `rowTitle` 文字
  - y627 x20: 「9:00 · 28分 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y677 x20: 「取材の準備」 17/26 太 `rowTitle` 文字
  - 下（ガラス）: 「17:30 · 21分 調査」 ／ 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.folder` ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `KImport` 取り込み中 済
- ファイル: `ImportProgressOverlay`
- 気をつけること: 進み具合が分かる時だけ `MemoraPlaneProgress(value:)`。分からない時は `MemoraSpinner`
- 見本:
  - 前の画面の上に出る面: y302から下（幅310、上の角24）。後ろの画面は変えない
  - y290 x63: 動く絵 MemoraFramePlayer / MemoraPlaneProgress 264×198
  - y469 x127: 「取り込んでいます」 17/26 太 `rowTitle` 文字 中央
  - y496 x72: 「元のファイルを残して、内容を準備します」 13/20 `metadata` 薄い文字 中央

### `LgHome` 夜のホーム 済
- ファイル: `HomeView` `HomeJournalCard`（新しい）
- 気をつけること: 21時（設定の時刻）を過ぎて、その日のふりかえりがある時だけ、予定のカードの場所に出す。押すとジャーナルのふりかえりへ（`model.openSystemDestination(.journal)` のあとに経路を足す）。ふりかえりの中身はジャーナル担当が作る。ここでは `JournalDailyRecap` を読むだけ
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ホーム」 ／ アイコン `.link`（録音デバイス） ／ アイコン `.magnifyingglass`（検索）
  - y110 カード（358×121、x16、角24、白）
    - y128 x35: 「今日のふりかえり」 13/20 `metadata` 薄い文字
    - y141 x339: アイコン `.chevronRight` 16×16
    - y149 x35: 「3つの話が、前に進んだ日」 17/26 太 `rowTitle` 文字
    - y180 x35: 1日の線 MemoraDayLine 300×34
  - y255 x20: 「議事録」 20/30 太 `sectionHeading` 文字 ｜ 「日付順」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronDown` 14×14
  - y293 x20: 「今日」 13/20 `metadata` 薄い文字
  - y328 x20: 「料金プランの検討」 17/26 太 `rowTitle` 文字
  - y353 x20: 「16:30 · 32分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y403 x20: 「ユーザーインタビュー 佐藤さん」 17/26 太 `rowTitle` 文字
  - y428 x20: 「14:00 · 1時間5分 · 調査」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y478 x20: 「デザインの相談」 17/26 太 `rowTitle` 文字
  - y503 x20: 「11:20 · 24分 · 製品」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y549 x20: 「昨日」 13/20 `metadata` 薄い文字
  - y584 x20: 「採用の打ち合わせ」 17/26 太 `rowTitle` 文字
  - y609 x20: 「10:00 · 45分 · 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - y659 x20: 「週のふりかえり」 17/26 太 `rowTitle` 文字
  - y684 x20: 「9:00 · 28分 · 会社」 13/20 `metadata` 薄い文字 ｜ アイコン `.folder` 14×14
  - 下（ガラス）: 「Memoraに質問」 ／ アイコン `.paperclip`（Memoraに質問） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

## さわった時の反応

| 済 | 名前 | 場所 | いつ | 動き | 震え |
|---|---|---|---|---|---|
| 済 | 録音を始める | `CaptureSessionView` | 録音が始まった時に1回 | 声の線に `.memoraLineIn()` | なし（録音中） |
| | 一時停止と再開 | `CaptureSessionView` | 押した時 | 声の線の高さ 1→0.03 を0.40秒（easeOut）。再開は0.03→1を0.45秒のばね（bounce 0.35） | なし（録音中） |
| 済 | 録音を続けたまま閉じる | `CaptureSessionView` → `ActiveRecordingStrip` | 下へ引いた時・× | 帯は、0.2秒おくれて下36ptから0.45秒のばねで出る。シートの閉じ方は標準のまま | なし（録音中） |
| 済 | 声が入っていない時 | `CaptureSessionView` | 今ある無音の知らせの条件 | 線の高さ1→0.03・濃さ1→0.4を0.40秒。0.5秒後に「声が入っていません」の札が下6ptから0.26秒で出て、マイクが −14°→12°→−8°→5°→0°（全部で0.49秒） | なし（録音中） |
| 済 | 録音を終える | `CaptureSessionView` | `isSavingCapture` の間 | 声の線の場所を `MemoraGatheringLine()` に替える。保存を待たせない | .success（保存できた時に1回） |
| 済 | 重要マーク | `CaptureSessionView` | 押した時 | `MemoraFlagMark` | なし（録音中） |
| 済 | 取り込み | `ImportProgressOverlay` | 進んだ分だけ | `MemoraPlaneProgress(value:)` | できた時に .success |
| 済 | 会議まで5分 | `UpcomingEventCard` の日付タイル | 始まる5分前〜始まって10分後。一番近い予定1つ | `.memoraCircled(true)`。文は「あと5分」「まもなく」「始まっています」 | なし |
| 済 | 引っぱって更新 | `HomeView` | 一番上でさらに引いた時 | 引いた長さ62ptで線（輪3つ）を0→100%書く。離すと高さ1→1.35→1のばね0.3秒。することは予定の読み直しだけ | .tap（離した時） |
| 済 | 新しいものが届いた | `HomeView` | 見ている間に行が増えた時 | 新しい行は上14pt・高さ0.6から0.35秒。後ろに `selection` の色を0.5秒残し、1秒で消す。下の行は0.4秒のばねでよける | なし |
| 済 | 検索を開く | `HomeView` | 虫めがねを押した時 | 今の検索の開き方のまま（標準）。結果の行は `.memoraEnter()` | .tap |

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

- [x] ホームの `homeEmptyState` — 変えたあと: **まだ一度も記録がない時だけ** `MemoraFirstRunGuide`。録音のボタンの動作は今のまま。下の `emptyHomeOptions` も残す。記録を消して0件になった時は、今の `MemoraEmptyState(illustration: .minutes)`
- [x] `ImportProgressOverlay` — いつ: 進み具合が分かる時 — 使う部品: `MemoraProgressLine` を `MemoraPlaneProgress(value:)` に替える。分からない時の `MemoraSpinner` は今のまま
- [x] `CaptureMenuSheet` — 変えること: 絵を48の面（`selection`・角丸14）に乗せる。行は72、区切り線はなくす。題名は太め。高さは中身に合わせる（標準の文字で約270）
- [x] `RecordingMethodSheet` — 変えること: 上に日付タイル（ホームと同じもの）と題名。録音方法が1つだけの時は、行ではなく下の大きいボタン「録音する」。2つある時は今の行のまま。「前回から」は見出し20、小見出し15、点は5pt
- [x] `CalendarEventSheet` — 変えること: 上の部分だけ同じ形（日付タイル・題名・時刻）。録音できる時間なら、下に大きいボタン「録音を開始」
- [x] `HomeView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 予定のカード、「議事録」の見出し、日付、行
- [x] `FileSidebarView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 行、履歴。引き出しが開き切る前に始めてよい
- [x] `CaptureMenuSheet` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 3つの行
- [x] `CaptureSessionView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 録音中の印と時間、声の線、ボタン。**録音の開始を待たせない**
- [x] `RecordingMethodSheet`・`CalendarEventSheet` — 題名（1文字ずつ）: 予定の題名 — `.memoraEnter()` を付けるもの: 保存先、前回の内容、ボタン
- [x] `CalendarConnectionSheet` — 題名（1文字ずつ）: 「予定を、記録へ。」 — `.memoraEnter()` を付けるもの: 絵、説明、ボタン
- [x] 声と紙と吹き出しの帯 — 場所: `MemoraFirstRunGuide` — 変えること: 3つの絵と文に、左から順に `.memoraDrawIn(delay: 0 / 0.25 / 0.5)`

## 終わりの印
- 上の全画面が見本どおりで、`check_owner.py` が合格。
- 自分の作業場所に記録（commit）が1つ以上ある。push はしない。
- `docs/renewal/requests/home.md` に、共通への要望、直しが要るテスト、できなかった所、実機で見る所を書いた（なければ「なし」）。

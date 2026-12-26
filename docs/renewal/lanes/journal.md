# 2B ジャーナル（9画面）

受け持ち名: `journal`。画像は `docs/renewal/screens/<名前>.png` と `<名前>-dark.png`。画像が見られない時は、下の書き出しだけで作れます。

## 守ること
- **画面はこのとおりで決まりです。** 並び、文、大きさを変えたり、足したりしない。迷ったら見本に合わせる。
- **今ある機能は1つも消さない。** 見本に描いていない項目（エラー、最大の文字の並び、メニューの中身など）は今のまま残す。見本の名前・日付・件数は例なので、画面に固定しない。
- 直してよいのは、`docs/renewal/owners.json` の自分の行のファイルと、自分で新しく作るファイルだけ。`shared` とほかの受け持ちは直さない。足りない物は `docs/renewal/requests/journal.md` に「何を・どこに・なぜ」を1行ずつ書き、まとめに任せる。
- 位置の数字（y、x）は幅390の見本の目安。固定の座標にせず、部品と余白（`MemoraSpacing`）で組む。色は `MemoraPalette`、文字は `MemoraTypography` の役割だけ。
- Liquid Glass はそのまま。白い丸や枠線で代用しない。
- 1つの型に1つのファイル。`#Preview` は書かない。保存の形、ID、読み上げの名前、識別子（`accessibilityIdentifier`）は変えない。
- 動きは「視差効果を減らす」で止める。録音・保存・画面の切り替えを、動きのために待たせない。

## 確かめ方（ここでは短く）
1. 3〜4画面ごとに `bitrig build`（Debug）を1回。
2. `python3 -B docs/renewal/check_owner.py --lane journal`、`python3 -B tools/checks/test_design_consistency.py`、`test_words.py`、`test_liquid_glass.py`、`check-motion-policy.py`。
3. 自分の画面だけを、シミュレーターで開いて見本の画像と見比べる（ライトとダーク、文字を最大で1回）。
4. **全部の検査、E2E、見た目の見本の更新はしない。** まとめで1回だけする。文や操作を変えたせいで直しが要るテストは、名前を requests に書く。
5. 同じ理由で2回失敗したら止めて、requests に書いて次へ進む。

## 新しく作るファイル
`App/JournalDayStrip.swift` `App/JournalDayView.swift` `App/JournalItemSheet.swift` `App/JournalMonthView.swift` `App/JournalRecapView.swift` `App/JournalSettingsView.swift` `App/JournalWeekView.swift` `App/JournalWriteSheet.swift`

## 画面

書き方: 「文」 大きさ/行の高さ 太さ `役割` 色。｜は同じ行に並ぶもの。

### `LgDay` ジャーナル 今日 済
- ファイル: `JournalRootView` `JournalDayView`（新しい） `JournalDayStrip`（新しい） `JournalTimelineBuilder` `JournalTimelineItem`
- 気をつけること: 縦の線は `MemoraDayLine`。長さは時間に合わせ、話した所だけ輪。「いま」より下は `.next`。週の帯は小さい線（輪の高さ4〜5）
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ジャーナル」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.ellipsis`（その他）
  - y106 面（350×44、x20、角22、selection）: 「日」 15/23 太 `secondary 太め` 文字 ｜ 「週」 15/23 `secondary` 文字 中央 ｜ 「月」 15/23 `secondary` 文字
  - y168 x33: 「月」 12/16 `caption` 薄い文字 ｜ 「火」 12/16 `caption` 薄い文字 ｜ 「水」 12/16 `caption` 薄い文字 ｜ 「木」 12/16 `caption` 薄い文字 中央 ｜ 「金」 12/16 `caption` 薄い文字 ｜ 「土」 12/16 `caption` 薄い文字 ｜ 「日」 12/16 `caption` 薄い文字
  - y186 x27: 「21」 18/25 `body` 文字 ｜ 「22」 18/25 `body` 文字 ｜ 「23」 18/25 `body` 文字 ｜ 「24」 18/25 `body` 文字 中央 ｜ 「25」 18/25 `body` 文字 ｜ 「26」 18/25 `body` 矢印の色 ｜ 「27」 18/25 `body` 矢印の色
  - y211 x23: 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13
  - y249 x70: 1日の線 MemoraDayLine 30×446
  - y251 カード（258×97、x112、角20、白）
    - y262 x126: 「デザインの相談」 17/26 太 `rowTitle` 文字 ｜ 顔 26×26
    - y290 x126: 「24分 · 製品」 13/20 `metadata` 薄い文字
    - y315 x126: 「案内は3枚で始める」 15/23 `secondary` 文字
  - y263 x21: 「11:20」 13/20 `metadata` 薄い文字
  - y361 x21: 「12:30」 13/20 `metadata` 薄い文字 ｜ 「お昼」 17/26 太 `rowTitle` 文字
  - y365 x285: 紙の絵 MemoraDrawnTemplateThumb 27×34 ｜ アイコン `.cupAndSaucer` 22×22
  - y387 x112: 「会社の近く」 13/20 `metadata` 薄い文字 ｜ アイコン `.mappin` 14×14
  - y413 カード（258×97、x112、角20、白）
    - y424 x126: 「ユーザーインタビュー」 17/26 太 `rowTitle` 文字 ｜ 顔 26×26
    - y452 x126: 「1時間5分 · 調査」 13/20 `metadata` 薄い文字
    - y477 x126: 「探すより、聞けた方が早い」 15/23 `secondary` 文字
  - y425 x21: 「14:00」 13/20 `metadata` 薄い文字
  - y518 カード（258×97、x112、角20、白）
    - y529 x126: 「料金プランの検討」 17/26 太 `rowTitle` 文字 中央 ｜ 顔 26×26
    - y557 x126: 「32分 · 製品」 13/20 `metadata` 薄い文字
    - y582 x126: 「料金は3つに分ける」 15/23 `secondary` 文字
  - y530 x21: 「16:30」 13/20 `metadata` 薄い文字
  - y623 x32: 「いま」 13/20 太 `metadata 太め` 文字 ｜ 「Omiで記録中 · 話している時だけ」 13/20 `metadata` 薄い文字
  - y653 x21: 「19:00」 13/20 `metadata` 薄い文字 ｜ 「製品定例」 17/26 太 `rowTitle` 薄い文字
  - y679 x112: 「これから · 30分」 13/20 `metadata` 薄い文字 ｜ アイコン `.calendar` 14×14
  - 下（ガラス）: 「この日のことを聞く」 ／ アイコン `.paperclip`（この日のことを聞く） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `LgOff` ジャーナル 休みの日 済
- ファイル: `JournalDayView`（新しい）
- 気をつけること: 生活だけの日。仕事の記録がなくても同じ画面
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ジャーナル」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.ellipsis`（その他）
  - y106 面（350×44、x20、角22、selection）: 「日」 15/23 太 `secondary 太め` 文字 ｜ 「週」 15/23 `secondary` 文字 中央 ｜ 「月」 15/23 `secondary` 文字
  - y168 x33: 「月」 12/16 `caption` 薄い文字 ｜ 「火」 12/16 `caption` 薄い文字 ｜ 「水」 12/16 `caption` 薄い文字 ｜ 「木」 12/16 `caption` 薄い文字 中央 ｜ 「金」 12/16 `caption` 薄い文字 ｜ 「土」 12/16 `caption` 薄い文字 ｜ 「日」 12/16 `caption` 薄い文字
  - y186 x27: 「14」 18/25 `body` 文字 ｜ 「15」 18/25 `body` 文字 ｜ 「16」 18/25 `body` 文字 ｜ 「17」 18/25 `body` 文字 中央 ｜ 「18」 18/25 `body` 文字 ｜ 「19」 18/25 `body` 文字 ｜ 「20」 18/25 `body` 文字
  - y211 x23: 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13
  - y249 x70: 1日の線 MemoraDayLine 30×446
  - y255 x29: 「9:40」 13/20 `metadata` 薄い文字 ｜ 「海まで歩く」 17/26 太 `rowTitle` 文字
  - y281 x112: 「50分 · 3.2km」 13/20 `metadata` 薄い文字 ｜ アイコン `.mappin` 14×14
  - y313 カード（258×164、x112、角20、白）
    - y324 x126: 「砂浜で話したこと」 17/26 太 `rowTitle` 文字 中央 ｜ 顔 26×26
    - y352 x126: 「42分 · 生活」 13/20 `metadata` 薄い文字
    - y377 x126: 「来年の夏は、ここで泳ぐ」 15/23 `secondary` 文字
    - y423 x150: アイコン `.photo` 24×24 ｜ アイコン `.photo` 24×24 ｜ アイコン `.photo` 24×24
  - y325 x21: 「11:10」 13/20 `metadata` 薄い文字
  - y493 x21: 「14:20」 13/20 `metadata` 薄い文字 ｜ 「パン屋に寄る」 17/26 太 `rowTitle` 文字
  - y519 x112: 「駅の近く」 13/20 `metadata` 薄い文字 ｜ アイコン `.cupAndSaucer` 14×14
  - y539 カード（258×97、x112、角20、白）
    - y550 x126: 「夕飯の話」 17/26 太 `rowTitle` 文字 ｜ 顔 26×26
    - y578 x126: 「25分 · 生活」 13/20 `metadata` 薄い文字
    - y603 x126: 「年末は、実家に3日いる」 15/23 `secondary` 文字
  - y551 x21: 「18:30」 13/20 `metadata` 薄い文字
  - y651 x21: 「21:05」 13/20 `metadata` 薄い文字 ｜ 「よく歩いた。足が軽い」 17/26 太 `rowTitle` 文字 中央
  - y677 x112: 「自分のひとこと」 13/20 `metadata` 薄い文字 ｜ アイコン `.pencil` 14×14
  - 下（ガラス）: 「この日のことを聞く」 ／ アイコン `.paperclip`（この日のことを聞く） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `LgBack` 1日のふりかえり 済
- ファイル: `JournalRecapView`（入口だけある。中身を作る） `JournalRecapWriter` `JournalReviewView`
- 気をつけること: 文は `JournalRecapWriter`。AIが使えない時は、文を作らず「決まったこと」と線だけ出す。最後の問いは `JournalReviewView` の3つ
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y104 x20: 「12月25日(金)」 13/20 `metadata` 薄い文字
  - y125 x20: 「3つの話が、前に進んだ日」 28/40 太 `screenTitle` 文字
  - y180 x93: 顔 28×28 ｜ 顔 28×28 ｜ 顔 28×28 ｜ 顔 28×28
  - y212 x20: 1日の線 MemoraDayLine 350×40
  - y256 x20: 「8:00」 12/16 `caption` 薄い文字 ｜ 「12:00」 12/16 `caption` 薄い文字 ｜ 「16:00」 12/16 `caption` 薄い文字 ｜ 「20:00」 12/16 `caption` 薄い文字
  - y294 x20: 「案内の形と料金が決まり、佐藤さんの話も聞けました。夜は鍋を囲んで、年末に帰る日を決めました。」 17/28 `body` 文字
  - y396 x20: 「決まったこと」 20/30 太 `sectionHeading` 文字 ｜ 「3件」 13/20 `metadata` 薄い文字
  - y430 x35: 「案内は3枚で始める」 17/26 `body` 文字
  - y462 x35: 「料金は3つに分ける」 17/26 `body` 文字
  - y494 x35: 「実家には30日に帰る」 17/26 `body` 文字
  - y538 カード（350×118、x20、角24、白）
    - y555 x36: 「残しておきたい言葉」 13/20 `metadata` 薄い文字
    - y579 x36: 「探すより、聞けた方が早いです」 20/30 太 `sectionHeading` 文字
    - y615 x36: 顔 26×26 ｜ 「佐藤さん · 14:32」 13/20 `metadata` 薄い文字 ｜ アイコン `.play` 18×18
  - y678 x20: 「自分に聞く」 20/30 太 `sectionHeading` 文字
  - y712 カード（350×66、x20、角24、白）: 「よかったことは？」 17/26 `body` 文字 ｜ アイコン `.mic` 19×19
  - y786 カード（350×66、x20、角24、白）: 「明日に持っていくことは？」 17/26 `body` 文字 ｜ アイコン `.mic` 19×19

### `LgItem` 会議を開いた時 済
- ファイル: `JournalItemSheet`（新しい）
- 気をつけること: 「議事録を開く」は今の記録の画面へ。「ジャーナルから外す」は表示だけ外し、記録は消さない
- 見本:
  - 前の画面の上に出る面: y248から下（幅390、上の角38）。後ろの画面は変えない
  - y288 x22: 「14:00〜15:05 · 会社の会議室」 13/20 `metadata` 薄い文字
  - y289 x320: 顔 48×48
  - y308 x22: 「ユーザーインタビュー」 24/34 太 `memoraDrawingTitle` 文字
  - y362 x22: 「議事録を探すのに時間がかかる、という話でした。「聞きたい」と3回出ています。」 17/28 `body` 文字
  - y432 カード（346×120、x22、角24、白）
    - y447 x38: アイコン `.checkmarkCircle` 22×22 ｜ 「検索の画面を先に直す」 17/26 `body` 文字
    - y498 x72: 「佐藤さんにお礼を送る」 17/26 `body` 文字
    - y507 x38: アイコン `.circle` 22×22
    - y523 x72: 「12/28(月) まで」 13/20 `metadata` 薄い文字
  - y570 面（84×84、x22、角12、selection）: アイコン `.photo` 22×22
  - y570 面（84×84、x116、角12、selection）: 紙の絵 MemoraDrawnTemplateThumb 44×59
  - y570 面（84×84、x210、角12、selection）: アイコン `.photoBadgePlus` 22×22
  - y708 ボタン（350×52、x20、角26、文字）: 「議事録を開く」 17 太 `rowTitle` 白 中央
  - y782 x128: 「ジャーナルから外す」 15 `secondary` 薄い文字 中央

### `LgWrite` ひとこと残す 済
- ファイル: `JournalWriteSheet`（新しい） `JournalReviewView` `LifeLogCreationSheet`
- 気をつけること: 話す・打つ・写真。話した声は今の音声入力の部品を使う。録音中は使えない（今の決まり）
- 見本:
  - 前の画面の上に出る面: y226から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる）
  - y258 x342: アイコン `.checkmark` 21×21
  - y298 x156: 「12月25日(金)」 13/20 `metadata` 薄い文字 中央
  - y320 x99: 「よかったことは？」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y374 カード（346×150、x22、角24、白）: 「佐藤さんに、直してほしい所を先に聞けたこと。料金の話も、その場で決められた」 17/28 `body` 文字 中央
  - y552 x40: 1日の線 MemoraDayLine 310×54
  - y622 x104: 「話した言葉が、文字になります」 13/20 `metadata` 薄い文字 中央
  - y722 面（76×76、x157、角38、文字）: アイコン `.pauseFill` 28×28
  - 下（ガラス）: アイコン `.textformat` ／ アイコン `.photo`

### `LgWeek` ジャーナル 週 済
- ファイル: `JournalWeekView`（新しい）
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ジャーナル」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.ellipsis`（その他）
  - y106 面（350×44、x20、角22、selection）: 「日」 15/23 `secondary` 文字 ｜ 「週」 15/23 太 `secondary 太め` 文字 中央 ｜ 「月」 15/23 `secondary` 文字
  - y168 x31: 「月」 12/16 `caption` 薄い文字 ｜ 1日の線 MemoraDayLine 270×30
  - y193 x24: 「21」 20/24 文字
  - y204 x70: 「展示会の打ち合わせ」 15/23 `secondary` 文字 ｜ 顔 22×22
  - y251 x31: 「火」 12/16 `caption` 薄い文字 ｜ 1日の線 MemoraDayLine 270×30
  - y276 x24: 「22」 20/24 文字
  - y287 x70: 「公開日が決まった」 15/23 `secondary` 文字 ｜ 顔 22×22 ｜ 顔 22×22
  - y334 x31: 「水」 12/16 `caption` 薄い文字 ｜ 1日の線 MemoraDayLine 270×30
  - y359 x24: 「23」 20/24 文字
  - y370 x70: 「早く帰って、鍋にした」 15/23 `secondary` 文字 ｜ 顔 22×22
  - y417 x31: 「木」 12/16 `caption` 薄い文字 ｜ 1日の線 MemoraDayLine 270×30
  - y442 x24: 「24」 20/24 文字
  - y453 x70: 「採用の条件をまとめた」 15/23 `secondary` 文字 ｜ 顔 22×22 ｜ 顔 22×22
  - y500 x31: 「金」 12/16 `caption` 薄い文字 ｜ 1日の線 MemoraDayLine 270×30
  - y525 x24: 「25」 20/24 文字
  - y536 x70: 「今日」 15/23 `secondary` 文字 ｜ 顔 22×22 ｜ 顔 22×22 ｜ 顔 22×22
  - y591 x20: 「この週のこと」 20/30 太 `sectionHeading` 文字
  - y623 x20: 「公開日と料金が決まり、残りは印刷の準備です。佐藤さんとは3回話しました。」 17/28 `body` 文字
  - 下（ガラス）: 「この週のことを聞く」 ／ アイコン `.paperclip`（この週のことを聞く） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `LgMonth` ジャーナル 月 済
- ファイル: `JournalMonthView`（新しい） `JournalActivityDays`
- 気をつけること: 「よく話した人」は、その月の記録の参加者を数えるだけ
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ジャーナル」 ／ アイコン `.magnifyingglass`（検索） ／ アイコン `.ellipsis`（その他）
  - y106 面（350×44、x20、角22、selection）: 「日」 15/23 `secondary` 文字 ｜ 「週」 15/23 `secondary` 文字 中央 ｜ 「月」 15/23 太 `secondary 太め` 文字
  - y167 x20: 「12月」 20/30 太 `sectionHeading` 文字 ｜ アイコン `.chevronLeft` 20×20 ｜ アイコン `.chevronRight` 20×20
  - y200 x34: 「月」 12/16 `caption` 薄い文字 ｜ 「火」 12/16 `caption` 薄い文字 ｜ 「水」 12/16 `caption` 薄い文字 ｜ 「木」 12/16 `caption` 薄い文字 中央 ｜ 「金」 12/16 `caption` 薄い文字 ｜ 「土」 12/16 `caption` 薄い文字 ｜ 「日」 12/16 `caption` 薄い文字
  - y223 x86: 「1」 16/23 文字 ｜ 「2」 16/23 文字 ｜ 「3」 16/23 文字 中央 ｜ 「4」 16/23 文字 ｜ 「5」 16/23 文字 ｜ 「6」 16/23 文字
  - y245 x76: 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13
  - y279 x35: 「7」 16/23 文字 ｜ 「8」 16/23 文字 ｜ 「9」 16/23 文字 ｜ 「10」 16/23 文字 中央 ｜ 「11」 16/23 文字 ｜ 「12」 16/23 文字 ｜ 「13」 16/23 文字
  - y301 x24: 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13
  - y335 x29: 「14」 16/23 文字 ｜ 「15」 16/23 文字 ｜ 「16」 16/23 文字 ｜ 「17」 16/23 文字 中央 ｜ 「18」 16/23 文字 ｜ 「19」 16/23 文字 ｜ 「20」 16/23 文字
  - y357 x24: 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13
  - y391 x29: 「21」 16/23 文字 ｜ 「22」 16/23 文字 ｜ 「23」 16/23 文字 ｜ 「24」 16/23 文字 中央 ｜ 「25」 16/23 文字 ｜ 「26」 16/23 矢印の色 ｜ 「27」 16/23 矢印の色
  - y413 x24: 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13 ｜ 1日の線 MemoraDayLine 32×13
  - y447 x29: 「28」 16/23 矢印の色 ｜ 「29」 16/23 矢印の色 ｜ 「30」 16/23 矢印の色 ｜ 「31」 16/23 矢印の色 中央
  - y514 x20: 「よく話した人」 20/30 太 `sectionHeading` 文字
  - y548 x41: 顔 46×46 ｜ 顔 46×46 ｜ 顔 46×46 ｜ 顔 46×46
  - y600 x44: 「はるか」 13/20 `metadata` 文字 ｜ 「佐藤さん」 13/20 `metadata` 文字 ｜ 「田中さん」 13/20 `metadata` 文字 ｜ 「鈴木さん」 13/20 `metadata` 文字
  - y624 x49: 「25日」 13/20 `metadata` 薄い文字 ｜ 「9日」 13/20 `metadata` 薄い文字 ｜ 「7日」 13/20 `metadata` 薄い文字 ｜ 「5日」 13/20 `metadata` 薄い文字
  - 下（ガラス）: 「12月のことを聞く」 ／ アイコン `.paperclip`（12月のことを聞く） ／ アイコン `.plus`（追加）
  - 一番下: 4つのメニュー（共通。さわらない）

### `LgEmpty` ジャーナル はじめて 済
- ファイル: `JournalRootView`
- 気をつけること: はじめて開いた時。「ジャーナルを始める」で `LgSet` の初めの状態のまま始まる
- 見本:
  - 上（ガラス）: アイコン `.line3Horizontal`（メニュー） ／ 「ジャーナル」 ／ アイコン `.ellipsis`（その他）
  - y198 x50: 1日の線 MemoraDayLine 290×56
  - y282 x53: 「1日が、1本の線になります」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y323 x60: 「話した所だけ、線がほどけます。 夜に、その日のことをまとめます。」 17/26 `body` 薄い文字 中央
  - y398 カード（334×202、x28、角24、白）
    - y419 x84: 「議事録と録音」 17/26 `body` 文字
    - y427 x46: アイコン `.waveform` 24×24
    - y444 x84: 「今あるものを、時間の順に並べます」 13/20 `metadata` 薄い文字
    - y479 x84: 「予定」 17/26 `body` 文字
    - y487 x46: アイコン `.calendar` 24×24
    - y504 x84: 「カレンダーをつなぐと入ります」 13/20 `metadata` 薄い文字
    - y539 x84: 「写真と場所」 17/26 `body` 文字
    - y547 x46: アイコン `.mappin` 24×24
    - y564 x84: 「仕事の日も、休みの日も残ります」 13/20 `metadata` 薄い文字
  - y626 ボタン（334×52、x28、角26、文字）: 「ジャーナルを始める」 17 太 `rowTitle` 白 中央
  - 一番下: 4つのメニュー（共通。さわらない）

### `LgSet` ジャーナルに残すもの 済
- ファイル: `JournalSettingsView`（入口だけある。中身を作る） `ExcludedPlacesView`
- 気をつけること: 「場所」と「Omiの録音」は「準備中」（自動の位置記録と1日の録音はまだ動かさない）。「写真」は選んだ写真だけ
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「ジャーナルに残すもの」
  - y112 カード（358×344、x16、角24、白）
    - y126 x66: 「議事録と録音」 17/26 `body` 文字
    - y135 x32: アイコン `.waveform` 22×22
    - y151 x66: 「今あるものをそのまま並べます」 13/20 `metadata` 薄い文字
    - y195 x66: 「予定」 17/26 `body` 文字
    - y204 x32: アイコン `.calendar` 22×22
    - y220 x66: 「つないだカレンダーから」 13/20 `metadata` 薄い文字
    - y264 x66: 「写真」 17/26 `body` 文字
    - y273 x32: アイコン `.photo` 22×22
    - y289 x66: 「撮った時刻と場所を見ます」 13/20 `metadata` 薄い文字
    - y333 x66: 「場所」 17/26 `body` 文字
    - y342 x32: アイコン `.mappin` 22×22
    - y358 x66: 「着いた所と、移動した時間」 13/20 `metadata` 薄い文字
    - y402 x66: 「Omiの録音」 17/26 `body` 文字
    - y411 x32: アイコン `.antennaRadiowavesLeftAndRight` 22×22
    - y427 x66: 「話している時だけ録ります」 13/20 `metadata` 薄い文字
  - y474 x20: 「生活の記録」 15/23 太 `secondary 太め` 文字
  - y503 カード（358×190、x16、角24、白）
    - y517 x32: 「仕事の共有とワークに使わない」 17/26 `body` 文字
    - y542 x32: 「家や休みの日のことは、混ざりません」 13/20 `metadata` 薄い文字
    - y586 x32: 「録る前に知らせる」 17/26 `body` 文字
    - y611 x32: 「家族や友だちに、録っていることが伝わる音」 13/20 `metadata` 薄い文字
    - y657 x32: 「残さない場所と時間」 17/26 `body` 文字 ｜ 「2件」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y709 カード（358×52、x16、角24、白）: 「ふりかえりを出す時刻」 17/26 `body` 文字 ｜ 「21:00」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y779 x20: 「場所と写真の情報は、このiPhoneに置きます。」 13/20 `metadata` 薄い文字

## さわった時の反応

| 済 | 名前 | 場所 | いつ | 動き | 震え |
|---|---|---|---|---|---|
| 済 | 1日の線をなぞる | `JournalDayView`・`JournalRecapView` | 指で線をなぞった時 | 赤い印（幅2、下に12の丸）が付いてくる。話した所の近くで、まん中へばね0.25秒で吸いつく。題名と時刻は0.12秒で入れ替わる | .selection（吸いつくたび） |
| 済 | 次の日へ動かす | `JournalDayView` | 左右に動かした時 | 今日の中身が左へ消え、次の日が入る（0.4秒）。日の数字は下16ptからのばね0.3秒。線は `MemoraDayLine` が1回書く | .selection（切り替わる時） |
| 済 | 月から日へ | `JournalMonthView` | 日を押した時 | 押した日の場所から、その日のカードが0.44秒で広がる（`.navigationTransition(.zoom)` でよい）。戻る時は同じ場所へ | .tap |
| 済 | 言葉を残す | `JournalRecapView` | 「残しておきたい言葉」に決めた時 | 言葉の下に手描きの線が左から1.0秒で引かれ、0.25秒後に「残しました」の札 | .tap（引き終わり） |
| 済 | ふりかえりが開いた時 | `JournalRecapView` | その日に初めて開いた時 | 題名は `.memoraTitleReveal()`、線は1回書く、ほかは `.memoraEnter()` | なし |
| 済 | ひとことを話す | `JournalWriteSheet` | 話している間 | 声の線は `MemoraVoiceLine`。話した言葉が文字になる | なし（声を録るため） |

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

## 終わりの印
- 上の全画面が見本どおりで、`check_owner.py` が合格。
- 自分の作業場所に記録（commit）が1つ以上ある。push はしない。
- `docs/renewal/requests/journal.md` に、共通への要望、直しが要るテスト、できなかった所、実機で見る所を書いた（なければ「なし」）。

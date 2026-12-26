# 2F 設定とつながり（32画面）

受け持ち名: `settings`。画像は `docs/renewal/screens/<名前>.png` と `<名前>-dark.png`。画像が見られない時は、下の書き出しだけで作れます。

## 守ること
- **画面はこのとおりで決まりです。** 並び、文、大きさを変えたり、足したりしない。迷ったら見本に合わせる。
- **今ある機能は1つも消さない。** 見本に描いていない項目（エラー、最大の文字の並び、メニューの中身など）は今のまま残す。見本の名前・日付・件数は例なので、画面に固定しない。
- 直してよいのは、`docs/renewal/owners.json` の自分の行のファイルと、自分で新しく作るファイルだけ。`shared` とほかの受け持ちは直さない。足りない物は `docs/renewal/requests/settings.md` に「何を・どこに・なぜ」を1行ずつ書き、まとめに任せる。
- 位置の数字（y、x）は幅390の見本の目安。固定の座標にせず、部品と余白（`MemoraSpacing`）で組む。色は `MemoraPalette`、文字は `MemoraTypography` の役割だけ。
- Liquid Glass はそのまま。白い丸や枠線で代用しない。
- 1つの型に1つのファイル。`#Preview` は書かない。保存の形、ID、読み上げの名前、識別子（`accessibilityIdentifier`）は変えない。
- 動きは「視差効果を減らす」で止める。録音・保存・画面の切り替えを、動きのために待たせない。

## 確かめ方（ここでは短く）
1. 3〜4画面ごとに `bitrig build`（Debug）を1回。
2. `python3 -B docs/renewal/check_owner.py --lane settings`、`python3 -B tools/checks/test_design_consistency.py`、`test_words.py`、`test_liquid_glass.py`、`check-motion-policy.py`。
3. 自分の画面だけを、シミュレーターで開いて見本の画像と見比べる（ライトとダーク、文字を最大で1回）。
4. **全部の検査、E2E、見た目の見本の更新はしない。** まとめで1回だけする。文や操作を変えたせいで直しが要るテストは、名前を requests に書く。
5. 同じ理由で2回失敗したら止めて、requests に書いて次へ進む。

## 新しく作るファイル
`App/WhatsNewSheet.swift`

## 画面

書き方: 「文」 大きさ/行の高さ 太さ `役割` 色。｜は同じ行に並ぶもの。

### `DLaunch` 起動 済
- ファイル: なし
- 気をつけること: 起動の画面。今のまま。変更なし
- 見本:
  - y351 x103: ロゴ MemoraSymbol(.full) 184×89
  - y469 x131: 「Memora」の文字 MemoraWordmark 128×24

### `VSign` サインイン 済
- ファイル: `AuthView`
- 気をつけること: 写真は今のまま。Apple・Google のロゴは今の本物を使う。「準備中」の出し方も今の旗（`FeatureFlags`）のまま
- 見本:
  - 前の画面の上に出る面: y640から下（幅358、上の角26）。後ろの画面は変えない
  - 上（ガラス）: 「このiPhoneで続ける」 ／ アイコン `.xmark`（閉じる）
  - y330 x103: ロゴ MemoraSymbol(.full) 184×89
  - y430 x139: 「Memora」 30/33 太 白 中央
  - y654 x120: 「Appleでサインイン」 17 太 `rowTitle` 白 中央
  - y703 ボタン（358×52、x16、角26、白）: 「Googleでサインイン」 17 太 `rowTitle` 白 中央 ｜ 「準備中」 13/20 太 `metadata 太め` 白
  - y770 x123: 「利用規約」 13/20 `metadata` 白 ｜ 「プライバシーポリシー」 13/20 `metadata` 白
  - y770 x59: 「続けると、 と に 同意したことになります」 13/20 `metadata` 白 中央

### `XLock` ロック中 済
- ファイル: `LockScreenView`
- 見本:
  - y269 x79: 絵 `lock` 232×174
  - y465 x63: 「Memoraはロック中です」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y506 x65: 「Face IDまたはパスコードで解除します」 15/23 `secondary` 薄い文字 中央
  - y736 ボタン（326×48、x32、角24、文字）: アイコン `.faceid` 20×20 ｜ 「ロックを解除」 17 太 `rowTitle` 白 中央

### `SNew` 新しくなりました 済
- ファイル: `WhatsNewSheet`（新しい）
- 気をつけること: 更新のあと最初に1回だけ。`gift` の絵。設定 › ヘルプと規約 › 新しくなったこと からも開く。開く所は `ContentView`（共通）なので、部品だけ作って要望に書く
- 見本:
  - 前の画面の上に出る面: y150から下（幅390、上の角38）。後ろの画面は変えない
  - y190 x95: 絵 `gift` 200×150
  - y352 x39: 「Memoraが新しくなりました」 24/34 太 `memoraDrawingTitle` 文字
  - y408 x30: アイコン `.pencil` 26×26 ｜ 「絵とアイコンを描き直しました」 17/26 太 `rowTitle` 文字
  - y436 x71: 「ぜんぶ、同じ手描きの線です」 15/23 `secondary` 薄い文字
  - y477 x30: アイコン `.mic` 26×26 ｜ 「録音中の画面が見やすくなりました」 17/26 太 `rowTitle` 文字
  - y505 x71: 「話すと、声の線が動きます」 15/23 `secondary` 薄い文字
  - y546 x30: アイコン `.magnifyingglass` 26×26 ｜ 「検索から、そのまま聞けます」 17/26 太 `rowTitle` 文字
  - y574 x71: 「言葉を入れて「Memoraに聞く」」 15/23 `secondary` 薄い文字
  - y758 ボタン（350×52、x20、角26、文字）: 「はじめる」 17 太 `rowTitle` 白 中央

### `QSet` 設定 済
- ファイル: `SettingsView`
- 見本:
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「設定」
  - y108 カード（358×72、x16、角24、白）
    - y121 x89: 「プロフィール」 17/26 `body` 文字
    - y133 x43: アイコン `.person` 22×22 ｜ アイコン `.chevronRight` 15×15
    - y147 x89: 「名前は未設定」 13/20 `metadata` 薄い文字
  - y200 x20: 「録音」 15/23 太 `secondary 太め` 文字
  - y228 カード（358×152、x16、角24、白）
    - y241 x32: アイコン `.waveform` 21×21 ｜ 「文字起こし」 17 `body` 文字 ｜ 「日本語」 15 `secondary` 薄い文字 ｜ アイコン `.chevronRight` 15×15
    - y292 x32: アイコン `.person2` 21×21 ｜ 「話者と声」 17 `body` 文字 ｜ アイコン `.chevronRight` 15×15
    - y343 x32: アイコン `.antennaRadiowavesLeftAndRight` 21×21 ｜ 「録音デバイス」 17 `body` 文字 ｜ 「未接続」 15 `secondary` 薄い文字 ｜ アイコン `.chevronRight` 15×15
  - y400 x20: 「AI」 15/23 太 `secondary 太め` 文字
  - y428 カード（358×152、x16、角24、白）
    - y441 x32: アイコン `.appleLogo` 21×21 ｜ 「使うAI」 17 `body` 文字 ｜ 「自動」 15 `secondary` 薄い文字 ｜ アイコン `.chevronRight` 15×15
    - y492 x32: アイコン `.docRichtext` 21×21 ｜ 「要約のしかた」 17 `body` 文字 ｜ アイコン `.chevronRight` 15×15
    - y543 x32: アイコン `.noteText` 21×21 ｜ 「Ask AIの記憶とスキル」 17 `body` 文字 ｜ 「4件」 15 `secondary` 薄い文字 ｜ アイコン `.chevronRight` 15×15
  - y600 x20: 「つながり」 15/23 太 `secondary 太め` 文字
  - y628 カード（358×101、x16、角24、白）
    - y641 x32: アイコン `.plugsConnected` 21×21 ｜ 「連携サービス」 17 `body` 文字 ｜ 「1件」 15 `secondary` 薄い文字 ｜ アイコン `.chevronRight` 15×15
    - y692 x32: アイコン `.person3` 21×21 ｜ 「ワークスペースと共有」 17 `body` 文字 ｜ 「個人」 15 `secondary` 薄い文字 ｜ アイコン `.chevronRight` 15×15
  - y749 x20: 「このiPhone」 15/23 太 `secondary 太め` 文字
  - y777 カード（358×162、x16、角24、白）
    - y790 x32: アイコン `.sliderHorizontal3` 21×21 ｜ 「表示と触覚」 17 `body` 文字 ｜ 「自動」 15 `secondary` 薄い文字 ｜ アイコン `.chevronRight` 15×15
    - y841 x32: アイコン `.lockShield` 21×21 ｜ 「ロックと外部送信」 17 `body` 文字 ｜ 「オン」 15 `secondary` 薄い文字

### `LProf` プロフィール 済
- ファイル: `ProfileEditorView` `ProfileAvatar`
- 気をつけること: 絵は120。写真もステッカーもない時は、名前から決まる顔（`MemoraFaceView(…, isIdle: true)`）
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「プロフィール」
  - y116 x135: 顔 120×120
  - y207 x230: アイコン `.pencil` 20×20
  - y258 カード（358×52、x16、角24、白）: 「名前」 17/26 `body` 文字 ｜ 「山田」 17/26 `body` 薄い文字
  - y332 カード（358×104、x16、角24、白）
    - y345 x32: アイコン `.faceSmiling` 22×22 ｜ 「ミー文字・絵文字を選ぶ」 17/26 `body` 文字
    - y397 x32: アイコン `.photo` 22×22 ｜ 「写真を選ぶ」 17/26 `body` 文字
  - y460 x20: 「アカウント」 15/23 太 `secondary 太め` 文字
  - y489 カード（358×52、x16、角24、白）: アイコン `.personBadgeKey` 22×22 ｜ 「サインイン」 17/26 `body` 文字 ｜ 「このiPhoneのみ」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y565 x20: 「プランと利用状況」 15/23 太 `secondary 太め` 文字
  - y594 カード（358×104、x16、角24、白）
    - y607 x32: アイコン `.crown` 22×22 ｜ 「プラン」 17/26 `body` 文字 ｜ 「無料」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y659 x32: アイコン `.rectangleOnRectangleAngled` 22×22 ｜ 「AIクレジット」 17/26 `body` 文字 ｜ 「未使用」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16

### `SPlan` プラン 済
- ファイル: `PaywallView`
- 気をつけること: 金額とクレジットは `docs/PRICING.md` と今のコードの値を正とする。「Web検索 月30回」の文は無料分ができるまで出さない
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「プラン」
  - y110 カード（358×102、x16、角24、白）
    - y129 x34: 「無料」 20/30 太 `sectionHeading` 文字 ｜ 「¥0」 17/26 `body` 文字
    - y158 x34: 「録音と文字起こし、端末内AIの要約。Web検索 月30回、くわしく調べる 月3回」 13/20 `metadata` 薄い文字
    - y178 x291: 「今のプラン」 13/20 太 `metadata 太め` 文字
  - y231 x20: 「これから出るプラン」 20/30 太 `sectionHeading` 文字 ｜ 「準備中」 13/20 `metadata` 薄い文字
  - y270 カード（358×82、x16、角24、白）
    - y289 x34: 「ライト」 20/30 太 `sectionHeading` 文字 ｜ 「¥480/月」 17/26 `body` 文字
    - y318 x34: 「AIの要約と質問が使える。月300クレジット」 13/20 `metadata` 薄い文字
  - y364 カード（358×82、x16、角24、白）
    - y383 x34: 「Pro」 20/30 太 `sectionHeading` 文字 ｜ 「¥1,480/月」 17/26 `body` 文字
    - y412 x34: 「長い会議もクラウドで正確に。月800クレジット」 13/20 `metadata` 薄い文字
  - y458 カード（358×82、x16、角24、白）
    - y477 x34: 「アンリミテッド」 20/30 太 `sectionHeading` 文字 ｜ 「¥2,980/月」 17/26 `body` 文字
    - y506 x34: 「会議の多い人に。月1,500クレジット」 13/20 `metadata` 薄い文字
  - y552 カード（358×82、x16、角24、白）
    - y571 x34: 「チーム」 20/30 太 `sectionHeading` 文字 ｜ 「¥3,480/人・月」 17/26 `body` 文字
    - y600 x34: 「チームで同じ議事録を見る」 13/20 `metadata` 薄い文字
  - y646 カード（358×52、x16、角24、白）: アイコン `.key` 22×22 ｜ 「会社のライセンスを入れる」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16

### `SStt` 文字起こし 済
- ファイル: `SpeechRecognitionSettingsView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「文字起こし」
  - y112 カード（358×206、x16、角24、白）
    - y126 x32: 「おまかせ」 17/26 `body` 文字
    - y136 x338: アイコン `.checkmark` 20×20
    - y151 x32: 「まず端末内。必要な時だけクラウド」 13/20 `metadata` 薄い文字
    - y195 x32: 「いつも端末内」 17/26 `body` 文字
    - y220 x32: 「音声はiPhoneの外に出ません」 13/20 `metadata` 薄い文字
    - y264 x32: 「いつもクラウド」 17/26 `body` 文字
    - y289 x32: 「音声をAIサービスに送ります。キーが要ります」 13/20 `metadata` 薄い文字
  - y338 カード（358×104、x16、角24、白）
    - y354 x32: 「話す言葉」 17/26 `body` 文字 ｜ 「日本語」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y406 x32: 「用語集」 17/26 `body` 文字 ｜ 「14語」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y464 x20: 「録音中」 15/23 太 `secondary 太め` 文字
  - y493 カード（358×107、x16、角24、白）
    - y510 x32: 「文字起こしを出す」 17/26 `body` 文字
    - y564 x32: 「電池を長持ちさせる」 17/26 `body` 文字
  - y610 x20: 「電池を長持ちさせる間は、文字と声の線の動きを止めます。録音の音はそのままです。」 13/20 `metadata` 薄い文字
  - y670 x20: 「今の状態」 15/23 太 `secondary 太め` 文字
  - y699 カード（358×104、x16、角24、白）
    - y715 x32: 「日本語のモデル」 17/26 `body` 文字 ｜ 「準備できています」 17/26 `body` 薄い文字
    - y767 x32: 「クラウドのキー」 17/26 `body` 文字 ｜ 「まだありません」 17/26 `body` 薄い文字

### `SGlo` 用語集 済
- ファイル: `GlossaryView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「用語集」 ／ アイコン `.plus`（用語を追加）
  - y114 x20: 「会社や製品の名前を入れておくと、文字起こしと要約で正しく書かれやすくなります。」 15/23 `secondary` 薄い文字
  - y176 カード（358×52、x16、角24、白）: 「例: 株式会社メモラ」 17/26 `body` 薄い文字 ｜ 「追加」 17/26 太 `rowTitle` 矢印の色
  - y248 x20: 「用語」 15/23 太 `secondary 太め` 文字 ｜ 「14語」 13/20 `metadata` 薄い文字
  - y277 カード（358×260、x16、角24、白）
    - y293 x32: 「Memora」 17/26 `body` 文字
    - y345 x32: 「山の手スタジオ」 17/26 `body` 文字
    - y397 x32: 「ことり便」 17/26 `body` 文字
    - y449 x32: 「入稿」 17/26 `body` 文字
    - y501 x32: 「ABテスト」 17/26 `body` 文字
  - y555 カード（358×68、x16、角24、白）
    - y569 x66: 「メールから候補を集める」 17/26 `body` 文字
    - y578 x32: アイコン `.envelope` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y594 x66: 「よく出てくる名前を、iPhoneの中で探します」 13/20 `metadata` 薄い文字 中央
  - y643 x20: 「「人物」と「フォルダ」の名前も、いっしょに使います。」 13/20 `metadata` 薄い文字

### `SVox` 話者と声 済
- ファイル: `SpeakerIdentificationSettingsView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「話者と声」
  - y114 x95: 絵 `voice` 200×150
  - y284 カード（358×88、x16、角24、白）
    - y298 x32: 「自分の声」 17/26 `body` 文字
    - y318 x296: 「まだ」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y323 x32: 「登録すると、自分の発言を見つけやすくなります」 13/20 `metadata` 薄い文字
  - y394 x20: 「だれが話したか」 15/23 太 `secondary 太め` 文字
  - y423 カード（358×122、x16、角24、白）
    - y440 x32: 「録音のあとに話者を分ける」 17/26 `body` 文字
    - y491 x32: 「話者を分けるモデル」 17/26 `body` 文字
    - y500 x336: アイコン `.checkmarkCircle` 22×22
    - y516 x32: 「22MB · iPhoneに入っています」 13/20 `metadata` 薄い文字
  - y555 x20: 「初めの名前は「話者1」「話者2」です。文字起こしの画面で、人の名前に直せます。」 13/20 `metadata` 薄い文字
  - y615 x20: 「声の情報は、このiPhoneの中だけに置きます。バックアップやチームの共有にも入りません。」 13/20 `metadata` 薄い文字

### `XVoice` 声の登録 済
- ファイル: `VoiceProfileView` `VoiceEnrollmentProgress`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「声の登録」
  - y112 x79: 絵 `voice` 232×174
  - y306 x111: 「自分の声を登録」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y339 x22: 「録音の中から、あなたの発言を見つけやすくなります。静かな場所で20〜40秒話してください。」 15/23 `secondary` 薄い文字
  - y402 カード（350×140、x20、角24、白）
    - y420 x38: 「読み上げ例」 13/20 `metadata` 薄い文字
    - y441 x38: 「これは私の声のサンプルです。今日は、これから取り組みたいことについて話します。」 17/28 `body` 文字
  - y760 ボタン（342×48、x24、角24、文字）: アイコン `.mic` 20×20 ｜ 「録音を開始」 17 太 `rowTitle` 白 中央

### `SDev` 録音デバイス 済
- ファイル: `ExternalRecorderSettingsView` `OmiDeviceDetailView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「録音デバイス」
  - y112 カード（358×68、x16、角24、白）
    - y126 x88: 「山田のOmi」 17/26 `body` 文字
    - y134 x42: アイコン `.antennaRadiowavesLeftAndRight` 24×24 ｜ アイコン `.chevronRight` 16×16
    - y151 x88: 「つながっています · 電池 82%」 13/20 `metadata` 薄い文字
  - y202 カード（358×52、x16、角24、白）: アイコン `.plus` 22×22 ｜ 「Bluetoothでつなぐ」 17/26 `body` 文字
  - y278 x20: 「音声ファイルを取り込む」 15/23 太 `secondary 太め` 文字
  - y307 カード（358×137、x16、角24、白）
    - y321 x66: 「ほかのアプリの音声」 17/26 `body` 文字
    - y330 x32: アイコン `.iphone` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y346 x66: 「ボイスメモなどから書き出したもの」 13/20 `metadata` 薄い文字
    - y390 x66: 「ICレコーダーの音声」 17/26 `body` 文字
    - y399 x32: アイコン `.mic` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y415 x66: 「ファイルアプリに入れたもの」 13/20 `metadata` 薄い文字
  - y468 x20: 「これから」 15/23 太 `secondary 太め` 文字
  - y497 カード（358×127、x16、角24、白）
    - y511 x32: 「オフラインの録音をまとめて受け取る」 17/26 `body` 文字 ｜ 「準備中」 13/20 `metadata` 薄い文字
    - y588 x32: 「デバイスの更新」 17/26 `body` 文字 ｜ 「準備中」 13/20 `metadata` 薄い文字

### `XFind` デバイスを探す 済
- ファイル: `OmiPairingView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「デバイスを接続」
  - y266 x79: 絵 `device` 232×174
  - y462 x64: 「デバイスを探しています」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y503 x88: 「Omiの電源を入れて、 iPhoneの近くに置いてください」 15/23 `secondary` 薄い文字 中央
  - y710 ボタン（342×48、x24、角24、白）: 「やめる」 17 太 `rowTitle` 文字 中央
  - y776 x98: 「デバイスが見つからない場合」 15 `secondary` 薄い文字 中央

### `XConn` 接続できました 済
- ファイル: `OmiPairingView`
- 気をつけること: `MemoraDoneFlower` と `.success` 1回
- 見本:
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「デバイスを接続」
  - y303 x79: 絵 `MemoraDoneFlower` 232×174
  - y499 x111: 「接続できました」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y540 x79: 「Omi が Memora に接続されました」 15/23 `secondary` 薄い文字 中央
  - y760 ボタン（342×48、x24、角24、文字）: 「完了」 17 太 `rowTitle` 白 中央

### `SAI` 使うAI 済
- ファイル: `AISettingsView` `FeatureAIModelSettingsView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「使うAI」
  - y112 カード（358×259、x16、角24、白）
    - y126 x32: 「自動」 17/26 `body` 文字
    - y136 x338: アイコン `.checkmark` 20×20
    - y151 x32: 「内容に合わせて選びます」 13/20 `metadata` 薄い文字
    - y195 x32: 「端末内AI」 17/26 `body` 文字
    - y220 x32: 「無料。iPhoneの外に送りません」 13/20 `metadata` 薄い文字
    - y264 x32: 「自分のAIサービス」 17/26 `body` 文字
    - y276 x342: アイコン `.chevronRight` 16×16
    - y289 x32: 「キーを入れて使います」 13/20 `metadata` 薄い文字
    - y335 x32: 「ChatGPTでサインイン」 17/26 `body` 文字 ｜ 「準備中」 13/20 `metadata` 薄い文字
  - y393 x20: 「することごとに選ぶ」 15/23 太 `secondary 太め` 文字
  - y422 カード（358×156、x16、角24、白）
    - y438 x32: 「要約」 17/26 `body` 文字 ｜ 「自動」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y490 x32: 「Ask AIの回答」 17/26 `body` 文字 ｜ 「自動」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y542 x32: 「スライドと文書」 17/26 `body` 文字 ｜ 「自動」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y600 x20: 「Macにつなぐ」 15/23 太 `secondary 太め` 文字
  - y629 カード（358×68、x16、角24、白）
    - y643 x66: 「Macとつなぐ」 17/26 `body` 文字
    - y652 x32: アイコン `.desktopcomputer` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y668 x66: 「MacのAIを、要約と質問に使います」 13/20 `metadata` 薄い文字
  - y717 カード（358×104、x16、角24、白）
    - y732 x32: アイコン `.gCircle` 22×22 ｜ 「Web検索」 17/26 `body` 文字 ｜ 「入」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y784 x32: アイコン `.sliderHorizontal3` 22×22 ｜ 「モデルの上限」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16

### `SWeb` Web検索 済
- ファイル: `WebResearchSettingsView`
- 気をつけること: 「今月の無料分」と「プランに入る」は、無料分ができるまで出さない。`WebResearchSettingsView` は設定担当の持ち物
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「Web検索」
  - y112 カード（358×68、x16、角24、白）
    - y126 x32: 「Ask AIでWebも見る」 17/26 `body` 文字
    - y151 x32: 「どこで見たかを、答えに出します」 13/20 `metadata` 薄い文字
  - y204 x20: 「今月の無料分」 15/23 太 `secondary 太め` 文字
  - y233 カード（358×169、x16、角24、白）
    - y257 x66: 「Web検索」 17/26 `body` 文字 ｜ 「あと18回」 15/23 `secondary` 薄い文字
    - y264 x32: アイコン `.gCircle` 22×22
    - y342 x66: 「くわしく調べる」 17/26 `body` 文字 ｜ 「あと2回」 15/23 `secondary` 薄い文字
    - y349 x32: アイコン `.rectangleOnRectangleAngled` 22×22
  - y412 x20: 「1月1日に、元の回数に戻ります。」 13/20 `metadata` 薄い文字
  - y454 x20: 「足りない時」 15/23 太 `secondary 太め` 文字
  - y483 カード（358×137、x16、角24、白）
    - y497 x66: 「プランに入る」 17/26 `body` 文字
    - y506 x32: アイコン `.creditcard` 22×22 ｜ 「準備中」 13/20 `metadata` 薄い文字
    - y522 x66: 「月の回数が増えます」 13/20 `metadata` 薄い文字
    - y566 x66: 「自分のキーを使う」 17/26 `body` 文字
    - y575 x32: アイコン `.key` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y591 x66: 「料金はキーの持ち主に請求されます」 13/20 `metadata` 薄い文字
  - y644 x20: 「調べ方」 15/23 太 `secondary 太め` 文字
  - y673 カード（358×106、x16、角24、白）
    - y690 x32: 「質問の前に毎回聞く」 17/26 `body` 文字
    - y743 x32: 「見ないサイト」 17/26 `body` 文字 ｜ 「なし」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16

### `SModel` AIサービスとモデル 済
- ファイル: `LLMModelPickerView` `RegisteredLLMsView`
- 気をつけること: キーは今の安全な場所のまま。画面には最後の4文字だけ
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「AIサービスとモデル」
  - y112 カード（358×275、x16、角24、白）
    - y126 x32: 「OpenAI」 17/26 `body` 文字
    - y137 x285: 「使用中」 15/23 `secondary` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y151 x32: 「キーを保存しています」 13/20 `metadata` 薄い文字
    - y195 x32: 「Anthropic」 17/26 `body` 文字
    - y207 x342: アイコン `.chevronRight` 16×16
    - y220 x32: 「キーを入れると使えます」 13/20 `metadata` 薄い文字
    - y264 x32: 「Google」 17/26 `body` 文字
    - y276 x342: アイコン `.chevronRight` 16×16
    - y289 x32: 「キーを入れると使えます」 13/20 `metadata` 薄い文字
    - y333 x32: 「ほかのサービス」 17/26 `body` 文字
    - y345 x342: アイコン `.chevronRight` 16×16
    - y358 x32: 「同じ形式で動くもの」 13/20 `metadata` 薄い文字
  - y409 x20: 「OpenAIのキー」 15/23 太 `secondary 太め` 文字
  - y438 カード（358×52、x16、角24、白）: 「••••••••••••4f2a」 17 `body` 文字 ｜ 「削除」 15/23 `secondary` 赤(danger)
  - y500 x20: 「キーはiPhoneの安全な場所に置きます。料金は、OpenAIからキーの持ち主に請求されます。」 13/20 `metadata` 薄い文字
  - y560 x20: 「使うモデル」 15/23 太 `secondary 太め` 文字
  - y589 カード（358×206、x16、角24、白）
    - y603 x32: 「おすすめ」 17/26 `body` 文字
    - y613 x338: アイコン `.checkmark` 20×20
    - y628 x32: 「日本語の要約に合うもの」 13/20 `metadata` 薄い文字
    - y672 x32: 「一覧から選ぶ」 17/26 `body` 文字
    - y684 x342: アイコン `.chevronRight` 16×16
    - y697 x32: 「このキーで使えるもの 12件」 13/20 `metadata` 薄い文字
    - y741 x32: 「名前を入れて使う」 17/26 `body` 文字
    - y753 x342: アイコン `.chevronRight` 16×16
    - y766 x32: 「新しく出たモデルなど」 13/20 `metadata` 薄い文字

### `XMac` Macとつなぐ 済
- ファイル: `BridgeSettingsView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「Memora Bridge」
  - y266 x79: 絵 `mac` 232×174
  - y462 x123: 「Macとつなぐ」 24/34 太 `memoraDrawingTitle` 文字 中央
  - y503 x73: 「MacのBridge画面に出るQRコードを 読み取ると、すぐに使えます」 15/23 `secondary` 薄い文字 中央
  - y710 ボタン（342×48、x24、角24、文字）: 「QRコードを読み取る」 17 太 `rowTitle` 白 中央
  - y776 x150: 「手で入力する」 15 `secondary` 薄い文字 中央

### `SSum` 要約のしかた 済
- ファイル: `SummaryStyleSettingsView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「要約のしかた」
  - y112 面（84×100、x14、角18、selection）: 紙の絵 MemoraDrawnTemplateThumb 56×75
  - y125 x121: 紙の絵 MemoraDrawnTemplateThumb 56×75 ｜ 紙の絵 MemoraDrawnTemplateThumb 56×75 ｜ 紙の絵 MemoraDrawnTemplateThumb 56×75
  - y222 x29: 「おまかせ」 13/20 太 `metadata 太め` 文字 ｜ 「詳細な概要」 13/20 `metadata` 文字 ｜ 「議事録」 13/20 `metadata` 文字 ｜ 「時系列」 13/20 `metadata` 文字
  - y260 x20: 「詳しさ」 15/23 太 `secondary 太め` 文字
  - y289 面（358×44、x16、角22、selection）: 「簡潔」 15/23 `secondary` 文字 ｜ 「標準」 15/23 太 `secondary 太め` 文字 中央 ｜ 「詳細」 15/23 `secondary` 文字
  - y351 カード（358×104、x16、角24、白）
    - y367 x32: 「テンプレート」 17/26 `body` 文字 ｜ 「おまかせ」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y419 x32: 「仕事・活動」 17/26 `body` 文字 ｜ 「企画職」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y473 カード（358×107、x16、角24、白）
    - y490 x32: 「文字起こしのあと、すぐ要約する」 17/26 `body` 文字
    - y544 x32: 「仕事・活動に合わせる」 17/26 `body` 文字
  - y600 x20: 「出す順番」 15/23 太 `secondary 太め` 文字
  - y629 カード（358×156、x16、角24、白）
    - y645 x32: 「決まったこと」 17/26 `body` 文字 ｜ アイコン `.line3Horizontal` 18×18
    - y697 x32: 「次にすること」 17/26 `body` 文字 ｜ アイコン `.line3Horizontal` 18×18
    - y749 x32: 「まだ決まっていないこと」 17/26 `body` 文字 ｜ アイコン `.line3Horizontal` 18×18
  - y805 x20: 「変えても、前の要約はそのままです。」 13/20 `metadata` 薄い文字

### `STmpl` テンプレートの一覧 済
- ファイル: `SummaryTemplateMarketplaceView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「テンプレート」 ／ アイコン `.plus`（テンプレートを作る）
  - y108 カード（350×44、x20、角22、白）: 「テンプレートを検索」 17/26 `body` 薄い文字 ｜ アイコン `.magnifyingglass` 19×19
  - y174 x20: 「仕事に合うもの」 20/30 太 `sectionHeading` 文字
  - y224 x30: 紙の絵 MemoraDrawnTemplateThumb 36×48 ｜ 「使用中」 13/20 `metadata` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y228 x88: 「定例会議」 17/26 太 `rowTitle` 文字
  - y253 x88: 「進み具合・課題・決定」 13/20 `metadata` 薄い文字
  - y317 x30: 紙の絵 MemoraDrawnTemplateThumb 36×48 ｜ アイコン `.chevronRight` 16×16
  - y321 x88: 「商談」 17/26 太 `rowTitle` 文字
  - y346 x88: 「要望・予算・次の一手」 13/20 `metadata` 薄い文字
  - y410 x30: 紙の絵 MemoraDrawnTemplateThumb 36×48 ｜ アイコン `.chevronRight` 16×16
  - y414 x88: 「1on1」 17/26 太 `rowTitle` 文字
  - y439 x88: 「最近のことと、次の一歩」 13/20 `metadata` 薄い文字
  - y502 x20: 「自分で作ったもの」 20/30 太 `sectionHeading` 文字 ｜ 「1件」 13/20 `metadata` 薄い文字
  - y552 x30: 紙の絵 MemoraDrawnTemplateThumb 36×48 ｜ アイコン `.chevronRight` 16×16
  - y556 x88: 「編集会議」 17/26 太 `rowTitle` 文字
  - y581 x88: 「企画の案と、担当」 13/20 `metadata` 薄い文字
  - y644 x20: 「すべて」 20/30 太 `sectionHeading` 文字 ｜ 「12件」 13/20 `metadata` 薄い文字
  - y694 x30: 紙の絵 MemoraDrawnTemplateThumb 36×48 ｜ アイコン `.chevronRight` 16×16
  - y698 x88: 「取材」 17/26 太 `rowTitle` 文字
  - y723 x88: 「話の順に、言葉どおり残す」 13/20 `metadata` 薄い文字
  - y787 x30: 紙の絵 MemoraDrawnTemplateThumb 36×48 ｜ アイコン `.chevronRight` 16×16
  - y791 x88: 「ブレスト」 17/26 太 `rowTitle` 文字
  - y816 x88: 「出たアイデアと、次に試すこと」 13/20 `metadata` 薄い文字

### `LTemp` テンプレートの詳細 済
- ファイル: `SummaryTemplateDetailView`
- 気をつけること: 紙は `MemoraDrawnTemplateThumb(choice:width: 82)`、面は116×140
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「テンプレート」 ／ アイコン `.squareAndArrowUp`（共有） ／ アイコン `.ellipsis`（その他）
  - y110 面（116×140、x20、角20、selection）: 紙の絵 MemoraDrawnTemplateThumb 82×109
  - y155 x156: 「定例会議」 24/34 太 `memoraDrawingTitle` 文字
  - y187 x156: 「提供: Memora」 13/20 `metadata` 薄い文字 中央
  - y273 x20: 「前回からの進捗・課題・決定を整理」 17/28 `body` 文字
  - y325 x20: 「まとめる項目」 20/30 太 `sectionHeading` 文字
  - y360 カード（350×156、x20、角24、白）
    - y373 x36: 「1」 17/26 `body` 薄い文字 ｜ 「前回からの進捗」 17/26 太 `rowTitle` 文字
    - y425 x36: 「2」 17/26 `body` 薄い文字 ｜ 「課題・リスク」 17/26 太 `rowTitle` 文字
    - y477 x36: 「3」 17/26 `body` 薄い文字 ｜ 「決まったこと」 17/26 太 `rowTitle` 文字
  - y538 カード（350×104、x20、角24、白）
    - y551 x36: 「カテゴリー」 17/26 `body` 文字 ｜ 「会議」 17/26 `body` 薄い文字
    - y603 x36: 「タスク抽出」 17/26 `body` 文字 ｜ 「あり」 17/26 `body` 薄い文字
  - y758 ボタン（350×52、x20、角26、文字）: 「自動生成に使用」 17 太 `rowTitle` 白 中央

### `KWork` 仕事・活動 済
- ファイル: `OccupationSelectionView`
- 気をつけること: 見出しの絵は `MemoraOccupationIcon`（24）
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「仕事・活動」 ／ アイコン `.magnifyingglass`（仕事を検索）
  - y120 x24: アイコン `.briefcase` 24×24 ｜ 「オフィス・ビジネス」 15/23 太 `secondary 太め` 文字
  - y152 カード（350×105、x20、角24、白）
    - y165 x36: 「企画職」 17/26 `body` 文字
    - y218 x36: 「営業職」 17/26 `body` 文字
  - y277 x24: 仕事の絵 MemoraOccupationIcon（it） 24×24 ｜ 「IT・エンジニアリング」 15/23 太 `secondary 太め` 文字
  - y309 カード（350×52、x20、角24、白）: 「プログラマー」 17/26 `body` 文字
  - y381 x24: 仕事の絵 MemoraOccupationIcon（beauty） 24×24 ｜ 「美容・理容」 15/23 太 `secondary 太め` 文字
  - y413 カード（350×105、x20、角24、白）
    - y426 x36: 「美容師」 17/26 `body` 文字
    - y479 x36: 「ネイリスト」 17/26 `body` 文字
  - y538 x24: 仕事の絵 MemoraOccupationIcon（medical） 24×24 ｜ 「医療」 15/23 太 `secondary 太め` 文字
  - y570 カード（350×105、x20、角24、白）
    - y583 x36: 「看護師」 17/26 `body` 文字
    - y636 x36: 「医師」 17/26 `body` 文字
  - y695 x24: 仕事の絵 MemoraOccupationIcon（care） 24×24 ｜ 「介護・福祉」 15/23 太 `secondary 太め` 文字
  - y727 カード（350×52、x20、角24、白）: 「介護士」 17/26 `body` 文字
  - y799 x24: 仕事の絵 MemoraOccupationIcon（construction） 24×24 ｜ 「建設・職人」 15/23 太 `secondary 太め` 文字
  - y831 カード（350×52、x20、角24、白） 中身は画面の下に続く

### `SMem` Ask AIの記憶とスキル 済
- ファイル: `AIMemoryView` `SkillsView`
- 気をつけること: `SkillsView` も設定担当の持ち物
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「Ask AIの記憶とスキル」
  - y112 カード（358×68、x16、角24、白）
    - y126 x32: 「記憶を使う」 17/26 `body` 文字
    - y151 x32: 「覚えたことを、回答に生かします」 13/20 `metadata` 薄い文字
  - y196 x20: 「覚えていること」 15/23 太 `secondary 太め` 文字 ｜ 「4件 すべて」 13/20 `metadata` 薄い文字
  - y225 カード（358×137、x16、角24、白）
    - y239 x32: 「佐藤さんは印刷の担当」 17/26 `body` 文字
    - y251 x342: アイコン `.chevronRight` 16×16
    - y264 x32: 「事実」 13/20 `metadata` 薄い文字
    - y308 x32: 「公開日は1月20日」 17/26 `body` 文字
    - y320 x281: 「見直し」 13/20 `metadata` 文字 ｜ アイコン `.chevronRight` 16×16
    - y333 x32: 「続いている仕事」 13/20 `metadata` 薄い文字
  - y378 x20: 「スキル」 15/23 太 `secondary 太め` 文字
  - y407 カード（358×160、x16、角24、白）
    - y423 x32: アイコン `.wandAndStars` 22×22 ｜ 「会議の準備」 17/26 `body` 文字
    - y477 x32: アイコン `.envelope` 22×22 ｜ 「お礼のメール」 17/26 `body` 文字
    - y530 x32: アイコン `.plus` 22×22 ｜ 「スキルを追加」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
  - y583 x20: 「決まった時間の依頼」 15/23 太 `secondary 太め` 文字
  - y612 カード（358×121、x16、角24、白）
    - y626 x66: 「朝の予定まとめ」 17/26 `body` 文字
    - y635 x32: アイコン `.clock` 22×22
    - y651 x66: 「平日 8:00」 13/20 `metadata` 薄い文字
    - y696 x32: アイコン `.plus` 22×22 ｜ 「依頼を追加」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
  - y749 x20: 「質問に合うものだけを、選んだAIに送ります。」 13/20 `metadata` 薄い文字

### `SConn` 連携サービス 済
- ファイル: `IntegrationsView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「連携サービス」 ／ アイコン `.plus`（連携を追加）
  - y114 x20: 「つながっているもの」 15/23 太 `secondary 太め` 文字
  - y143 カード（358×68、x16、角24、白）
    - y157 x88: 「カレンダー」 17/26 `body` 文字
    - y165 x42: アイコン `.calendar` 24×24 ｜ アイコン `.chevronRight` 16×16
    - y182 x88: 「予定を見る、確かめて追加する」 13/20 `metadata` 薄い文字
  - y231 x20: 「つなげるもの」 15/23 太 `secondary 太め` 文字
  - y260 カード（358×275、x16、角24、白）
    - y274 x88: 「Gmail」 17/26 `body` 文字
    - y282 x42: アイコン `.envelope` 24×24 ｜ 「つなぐ」 15/23 太 `secondary 太め` 文字
    - y299 x88: 「メールを探して読む。送りません」 13/20 `metadata` 薄い文字
    - y343 x88: 「Notion」 17/26 `body` 文字
    - y351 x42: アイコン `.journal` 24×24 ｜ 「つなぐ」 15/23 太 `secondary 太め` 文字
    - y368 x88: 「決めたページに文書を作る」 13/20 `metadata` 薄い文字
    - y412 x88: 「GitHub」 17/26 `body` 文字
    - y420 x42: アイコン `.chevronLeftForwardslashChevronRight` 24×24 ｜ 「つなぐ」 15/23 太 `secondary 太め` 文字
    - y437 x88: 「IssueとPull Requestを読む」 13/20 `metadata` 薄い文字
    - y481 x88: 「Linear」 17/26 `body` 文字
    - y489 x42: アイコン `.checklist` 24×24 ｜ 「つなぐ」 15/23 太 `secondary 太め` 文字
    - y506 x88: 「課題と進み具合を読む」 13/20 `metadata` 薄い文字
  - y555 x20: 「これから」 15/23 太 `secondary 太め` 文字
  - y584 カード（358×137、x16、角24、白）
    - y598 x88: 「Google Drive」 17/26 `body` 文字
    - y606 x42: アイコン `.externaldrive` 24×24 ｜ 「準備中」 13/20 `metadata` 薄い文字
    - y623 x88: 「ファイルを探して読む」 13/20 `metadata` 薄い文字
    - y667 x88: 「Googleカレンダー」 17/26 `body` 文字
    - y675 x42: アイコン `.calendar` 24×24 ｜ 「準備中」 13/20 `metadata` 薄い文字
    - y692 x88: 「Googleに直接つなぐ」 13/20 `metadata` 薄い文字
  - y739 カード（358×104、x16、角24、白）
    - y754 x32: アイコン `.iphone` 22×22 ｜ 「ショートカットとウィジェット」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
    - y806 x32: アイコン `.arrowUpRight` 22×22 ｜ 「ほかのサービスへ自動で送る」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16

### `SConD` 連携の詳細 済
- ファイル: `IntegrationDetailView` `GmailSettingsView` `NotionSettingsView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ アイコン `.ellipsis`（その他）
  - y108 面（80×80、x20、角22、selection）: アイコン `.envelope` 44×44
  - y123 x118: 「Gmail」 24/34 太 `memoraDrawingTitle` 文字
  - y157 x118: 「まだつながっていません」 13/20 `metadata` 薄い文字
  - y210 x24: 「できること」 15/23 太 `secondary 太め` 文字
  - y239 カード（350×104、x20、角24、白）
    - y254 x36: アイコン `.magnifyingglass` 22×22 ｜ 「必要なメールを探す」 17/26 `body` 文字
    - y306 x36: アイコン `.envelopeOpen` 22×22 ｜ 「本文を読んで、回答に使う」 17/26 `body` 文字
  - y365 x24: 「しないこと」 15/23 太 `secondary 太め` 文字
  - y394 カード（350×52、x20、角24、白）: アイコン `.xmark` 22×22 ｜ 「メールを送る、消す、書きかえる」 17/26 `body` 文字 中央
  - y466 カード（350×53、x20、角24、白）: 「Ask AIで使う」 17/26 `body` 文字
  - y541 x24: 「読んだメールの内容は、「使うAI」で選んだAIに渡ります。つなぐのをやめると、すぐに読めなくなります。」 13/20 `metadata` 薄い文字
  - y758 ボタン（350×52、x20、角26、文字）: 「Gmailにつなぐ」 17 太 `rowTitle` 白 中央

### `SWork` ワークスペースと共有 済
- ファイル: `WorkspaceSettingsView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「ワークスペースと共有」
  - y114 x20: 「使うワークスペース」 15/23 太 `secondary 太め` 文字
  - y143 カード（358×68、x16、角24、白）
    - y157 x88: 「個人」 17/26 `body` 文字
    - y165 x42: アイコン `.person` 24×24 ｜ アイコン `.checkmark` 20×20
    - y182 x88: 「記録はこのiPhoneに置きます」 13/20 `metadata` 薄い文字
  - y231 カード（358×267、x16、角24、白）
    - y253 x105: 絵 `people` 180×135
    - y401 x131: 「チーム」 20/30 太 `sectionHeading` 文字 ｜ 「準備中」 13/20 `metadata` 薄い文字
    - y434 x37: 「同じ議事録を、みんなで見て直せるようになります。個人の記録は、チームに入りません。」 15/23 `secondary` 薄い文字
  - y518 カード（358×104、x16、角24、白）
    - y534 x32: 「チームを作る」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y586 x32: 「招待コードで参加する」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y644 x20: 「共有」 15/23 太 `secondary 太め` 文字
  - y673 カード（358×104、x16、角24、白）
    - y689 x32: 「届いた共有」 17/26 `body` 文字 ｜ 「なし」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y741 x32: 「自分が共有したもの」 17/26 `body` 文字 ｜ 「なし」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16

### `STeam` チームを作る 済
- ファイル: `TeamCreateSheet` `TeamJoinSheet`
- 気をつけること: 今はまだ作れない。ボタンは押せない
- 見本:
  - 前の画面の上に出る面: y58から下（幅390、上の角38）。後ろの画面は変えない
  - 上（ガラス）: アイコン `.xmark`（閉じる） ／ 「チームを作る」
  - y138 x90: 絵 `people` 210×158
  - y318 x20: 「チームの名前」 15/23 太 `secondary 太め` 文字
  - y347 カード（358×52、x16、角24、白）: 「山の手スタジオ」 17/26 `body` 文字
  - y419 カード（358×173、x16、角24、白）
    - y432 x32: アイコン `.cloud` 22×22 ｜ 「チームのファイルはクラウドに置き、全員が見て直せます」 15/23 `secondary` 文字
    - y502 x32: アイコン `.iphone` 22×22 ｜ 「個人のファイルは、このiPhoneに残ります」 15/23 `secondary` 文字
    - y555 x32: アイコン `.creditcard` 22×22 ｜ 「チームプラン ¥3,480/人・月」 15/23 `secondary` 文字
  - y613 x93: 「今はまだ作れません」 15/23 `secondary` 薄い文字 中央 ｜ 「準備中」 13/20 `metadata` 薄い文字
  - y758 ボタン（350×52、x20、角26、selection）: 「チームを作る」 17 太 `rowTitle` 薄い文字 中央

### `SView` 表示と触覚 済
- ファイル: `SettingsCategoryView` `AppearancePreference`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「表示と触覚」
  - y114 x20: 「明るさ」 15/23 太 `secondary 太め` 文字
  - y143 カード（358×200、x16、角24、白）: 「自動」 15/23 太 `secondary 太め` 文字 ｜ 「ライト」 15/23 `secondary` 文字 中央 ｜ 「ダーク」 15/23 `secondary` 文字
  - y365 カード（358×68、x16、角24、白）
    - y379 x32: 「さわった時に震える」 17/26 `body` 文字
    - y404 x32: 「録音の開始、できあがり、保存」 13/20 `metadata` 薄い文字
  - y457 x20: 「お知らせ」 15/23 太 `secondary 太め` 文字
  - y486 カード（358×161、x16、角24、白）
    - y503 x32: 「文字起こしと要約ができた時」 17/26 `body` 文字
    - y557 x32: 「確認が必要な時」 17/26 `body` 文字
    - y611 x32: 「タスクの期限」 17/26 `body` 文字
  - y657 x20: 「ロック中のお知らせには、記録の名前を出しません。」 13/20 `metadata` 薄い文字
  - y699 x20: 「文字の大きさと、動きを減らす設定は、iPhoneの設定に合わせます。」 13/20 `metadata` 薄い文字

### `SLock` ロックと外部送信 済
- ファイル: `SettingsCategoryView` `PrivacyStorageView`
- 気をつけること: 送信の決まりは変えない
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「ロックと外部送信」
  - y112 カード（358×68、x16、角24、白）
    - y126 x68: 「Face IDでロック」 17/26 `body` 文字
    - y134 x32: アイコン `.faceid` 24×24
    - y151 x68: 「アプリを開く時に確かめます」 13/20 `metadata` 薄い文字
  - y190 x20: 「録音中はロックしません。」 13/20 `metadata` 薄い文字
  - y230 x20: 「記録の置き場所」 15/23 太 `secondary 太め` 文字
  - y259 カード（358×137、x16、角24、白）
    - y273 x66: 「このiPhone」 17/26 `body` 文字
    - y282 x32: アイコン `.iphone` 22×22 ｜ アイコン `.checkmark` 20×20
    - y298 x66: 「録音、文字起こし、議事録」 13/20 `metadata` 薄い文字
    - y342 x66: 「クラウドに保管」 17/26 `body` 文字
    - y351 x32: アイコン `.cloud` 22×22 ｜ 「準備中」 13/20 `metadata` 薄い文字
    - y367 x66: 「機種を変えても続けられます」 13/20 `metadata` 薄い文字
  - y418 x20: 「iPhoneの外へ送るもの」 15/23 太 `secondary 太め` 文字
  - y447 カード（358×206、x16、角24、白）
    - y461 x66: 「クラウドAI」 17/26 `body` 文字
    - y470 x32: アイコン `.appleLogo` 22×22 ｜ 「使っていません」 15/23 `secondary` 薄い文字
    - y486 x66: 「質問や要約に使う文字だけ」 13/20 `metadata` 薄い文字
    - y530 x66: 「クラウドの文字起こし」 17/26 `body` 文字
    - y539 x32: アイコン `.waveform` 22×22 ｜ 「使っていません」 15/23 `secondary` 薄い文字
    - y555 x66: 「録音した音声」 13/20 `metadata` 薄い文字
    - y599 x66: 「連携サービス」 17/26 `body` 文字
    - y608 x32: アイコン `.plugsConnected` 22×22 ｜ 「1件」 15/23 `secondary` 薄い文字 ｜ アイコン `.chevronRight` 16×16
    - y624 x66: 「つないだ先で使う内容」 13/20 `metadata` 薄い文字
  - y675 x20: 「はじめから送らないもの」 15/23 太 `secondary 太め` 文字
  - y704 カード（358×52、x16、角24、白）: 「声の特徴、場所の情報」 17/26 `body` 文字 ｜ アイコン `.lockShield` 22×22
  - y778 x20: 「記録ごとに送ってよいかを変える時は、議事録の右上の「…」から。」 13/20 `metadata` 薄い文字

### `SBak` 容量とバックアップ 済
- ファイル: `SettingsBackupView` `StorageUsageView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「容量とバックアップ」
  - y112 カード（358×177、x16、角24、白）
    - y130 x34: 「使っている容量」 17/26 太 `rowTitle` 文字 ｜ 「1.8 GB」 22 文字
    - y196 x52: 「音声」 15/23 `secondary` 文字 ｜ 「1.3 GB」 15/23 `secondary` 薄い文字
    - y224 x52: 「写真と資料」 15/23 `secondary` 文字 ｜ 「310 MB」 15/23 `secondary` 薄い文字
    - y252 x52: 「そのほか」 15/23 `secondary` 文字 ｜ 「160 MB」 15/23 `secondary` 薄い文字
  - y305 カード（358×68、x16、角24、白）
    - y319 x32: 「90日より前の音声を消す」 17/26 `body` 文字
    - y331 x342: アイコン `.chevronRight` 16×16
    - y344 x32: 「12件・420 MB。文字起こしと要約は残ります」 13/20 `metadata` 薄い文字
  - y391 x20: 「バックアップ」 15/23 太 `secondary 太め` 文字
  - y420 カード（358×158、x16、角24、白）
    - y436 x32: 「最後のバックアップ」 17/26 `body` 文字 ｜ 「3日前」 17/26 `body` 薄い文字
    - y489 x32: 「毎週、自動で書き出す」 17/26 `body` 文字
    - y542 x32: 「書き出す先」 17/26 `body` 文字 ｜ 「iCloud Drive」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16
  - y594 ボタン（358×52、x16、角26、白）: アイコン `.squareAndArrowDown` 20×20 ｜ 「今すぐ書き出す」 17 太 `rowTitle` 文字 中央
  - y662 カード（358×68、x16、角24、白）
    - y676 x66: 「バックアップから戻す」 17/26 `body` 文字
    - y685 x32: アイコン `.arrowCounterclockwise` 22×22 ｜ アイコン `.chevronRight` 16×16
    - y701 x66: 「記録が空の時だけできます」 13/20 `metadata` 薄い文字
  - y746 カード（358×52、x16、角24、白）: アイコン `.trash` 22×22 ｜ 「最近削除した項目」 17/26 `body` 文字 ｜ 「4件」 17/26 `body` 薄い文字 ｜ アイコン `.chevronRight` 16×16

### `LTrash` 最近削除した項目 済
- ファイル: `RecentlyDeletedView`
- 気をつけること: `MemoraDaysRing(remaining:total:)`。残り3日からは文字も輪も `danger`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「最近削除した項目」
  - y128 x20: 「テスト録音」 17/26 太 `rowTitle` 文字
  - y134 x277: 「残り28日」 13/20 `metadata` 薄い文字 ｜ 残り日数の輪 MemoraDaysRing 28×28
  - y151 x20: 「12/24(木) 9:12 に削除」 13/20 `metadata` 薄い文字
  - y201 x20: 「製品定例 12月第1週」 17/26 太 `rowTitle` 文字
  - y207 x277: 「残り22日」 13/20 `metadata` 薄い文字 ｜ 残り日数の輪 MemoraDaysRing 28×28
  - y224 x20: 「12/18(金) 18:03 に削除」 13/20 `metadata` 薄い文字
  - y274 x20: 「打ち合わせのメモ」 17/26 太 `rowTitle` 文字
  - y280 x277: 「残り13日」 13/20 `metadata` 薄い文字 ｜ 残り日数の輪 MemoraDaysRing 28×28
  - y297 x20: 「12/9(水) 11:40 に削除」 13/20 `metadata` 薄い文字
  - y347 x20: 「無題の録音」 17/26 太 `rowTitle` 文字
  - y353 x284: 「残り2日」 13/20 `metadata` 赤(danger) ｜ 残り日数の輪 MemoraDaysRing 28×28
  - y370 x20: 「11/28(土) 20:15 に削除」 13/20 `metadata` 薄い文字

### `SHelp` ヘルプと規約 済
- ファイル: `SettingsCategoryView` `LegalDocumentView` `OpenSourceLicensesView`
- 見本:
  - 上（ガラス）: アイコン `.chevronLeft`（戻る） ／ 「ヘルプと規約」
  - y116 x120: 絵 `letter` 150×113
  - y253 カード（358×104、x16、角24、白）
    - y267 x32: フォルダの図柄 `folder.book-open` 22×22 ｜ 「ヘルプ」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
    - y320 x32: アイコン `.chatBubble` 22×22 ｜ 「サポートに連絡する」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
  - y381 x20: 「規約」 15/23 太 `secondary 太め` 文字
  - y410 カード（358×156、x16、角24、白）
    - y425 x32: 「利用規約」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
    - y477 x32: 「プライバシーポリシー」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
    - y530 x32: 「使っている部品とライセンス」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
  - y588 カード（358×104、x16、角24、白）
    - y602 x32: アイコン `.play` 22×22 ｜ 「見本の議事録を見る」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
    - y655 x32: アイコン `.wandAndStars` 22×22 ｜ 「新しくなったこと」 17/26 `body` 文字 ｜ アイコン `.chevronRight` 16×16
  - y716 x158: 「Memora」 13/20 `metadata` 薄い文字 中央 ｜ 「1.0」 13/20 `metadata` 薄い文字

## さわった時の反応

| 済 | 名前 | 場所 | いつ | 動き | 震え |
|---|---|---|---|---|---|
| | サービスにつなぐ | `IntegrationDetailView`・`GmailSettingsView`・`NotionSettingsView` | つながった時に1回 | プラグの絵が右へ74pt（0.32秒、easeIn）で差し込まれ、相手の絵が7ptはねる。火花3本が0.38秒。0.3秒後に「つながりました」 | .success |
| 済 | 接続できました | `OmiPairingView`・`BridgeSettingsView` | つながった時 | `MemoraDoneFlower` | .success |
| | Face IDで開く | `LockScreenView` | 認証できた時 | 枠の絵が0.8倍に0.15秒で消え、笑った顔（`MemoraFaceView(face: .loops)`）が0.3秒のばねで出て、0.45秒で画面が明るくなる。全部で0.9秒まで。待たせない | なし（iPhoneが震えるため） |
| | 明るさを変える | `SettingsCategoryView` | 自動・ライト・ダークを選んだ時 | 変える前の画面の写しを上に置き、押した所から0.65秒で丸く開く。写しは残さない | .selection |
| 済 | 並べ替える | `SummaryStyleSettingsView` の出す順番 | 持って動かした時 | 標準の `.onMove` | 標準 |
| 済 | モデルの取得 | `SpeakerIdentificationSettingsView`・`LocalVoiceModelSetupView` | 進んだ分だけ | `MemoraJarProgress(value:)` | できた時に .success |
| | 紙を選ぶ | `MemoraTemplatePicker` がある所 | 開いた時・選んだ時 | `MemoraDrawnTemplateThumb(choice:delay: 順番 * 0.12)` | .selection |
| 済 | 仕事・活動の絵 | `OccupationSelectionView` | 開いた時 | `MemoraOccupationIcon(…).memoraDrawIn()` | スイッチは標準 |
| 済 | 顔が動く | `ProfileEditorView` | いつも（大きい顔1つだけ） | `isIdle: true` | なし |
| 済 | 新しくなりました | `WhatsNewSheet` | 更新のあと1回 | `MemoraLivingIllustration(illustration: .gift, width: 200)`。3行は `.memoraEnter()` | なし |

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

- [x] `OccupationSelectionView` の見出し16個 — 変えたあと: `Label` の絵を `MemoraOccupationIcon(categoryID: category.id, fallback: category.icon)`（24pt）にする
- [x] `SpeakerIdentificationSettingsView`・`LocalVoiceModelSetupView` のダウンロード中 — いつ: 進んだ分だけ — 使う部品: `MemoraProgressLine` を `MemoraJarProgress(value:)` に替える。件数や%の文は残す。同じ画面の上の `MemoraSetupHeader(.download)` は、ダウンロード中は消す
- [x] `SummaryTemplateDetailView` — 変えること: 上に `MemoraTemplateThumb`（幅82、116×140の面）と題名。まとめる項目は番号つきのカード。「注目すること」「アクションアイテム」の文と、「利用状況」「提供」は残す
- [x] `RecentlyDeletedView` — 変えること: 右に「残り○日」と `MemoraDaysRing`。残り3日からは両方 `danger`。`total:` は `Int(TrashedRecord.lifetime / 86400)`。左右のスワイプと長押しは残す
- [x] `ProfileEditorView` — 変えること: 絵は120。右下の丸は38・`action`。まとまりの順番と文は今のまま
- [ ] `DocumentsView`・`AllMeetingsView`・`ToolsView`・`FavoriteFoldersView`・`GlossaryView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 見出し、行
- [x] `SummaryTemplateDetailView` — 題名（1文字ずつ）: テンプレートの名前 — `.memoraEnter()` を付けるもの: 説明、項目のカード、設定
- [x] `RecentlyDeletedView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 行
- [x] `SettingsView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: プロフィール、見出し、行
- [x] `ProfileEditorView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 絵、まとまり
- [x] `OccupationSelectionView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: 見出し、カード
- [x] `AuthView` — 題名（1文字ずつ）: なし — `.memoraEnter()` を付けるもの: ロゴ、ボタン、規約の文。写真は動かさない
- [x] `OmiPairingView`・`BridgeSettingsView`・`VoiceProfileView`・`LockScreenView` — 題名（1文字ずつ）: 絵の下の題名 — `.memoraEnter()` を付けるもの: 説明、カード、ボタン
- [x] まとめ方の紙 — 場所: `SummaryTemplateDetailView` — 変えること: `MemoraDrawnTemplateThumb(choice:width:)`
- [x] 仕事・活動の絵16個 — 場所: `OccupationSelectionView` — 変えること: `MemoraOccupationIcon(…).memoraDrawIn()`
- [x] サインインのロゴ — 場所: `AuthView` — 変えること: 今あるロゴを `.memoraDrawIn()`。形と大きさは変えない

## 進め方
画面が多いので、2回に分けて手元に記録（commit）します。前半: サインイン〜AI（`VSign`〜`XMac`）。後半: 要約のしかた〜ヘルプ（`SSum`〜`SHelp`）。

## 終わりの印
- 上の全画面が見本どおりで、`check_owner.py` が合格。
- 自分の作業場所に記録（commit）が1つ以上ある。push はしない。
- `docs/renewal/requests/settings.md` に、共通への要望、直しが要るテスト、できなかった所、実機で見る所を書いた（なければ「なし」）。

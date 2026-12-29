# Memora ブランドとデザインの決まり

最終更新: 2026-12-26。実装の正本は `App/MemoraPalette.swift`、
`App/MemoraTypography.swift`、`App/MemoraBrandTokens.swift`、
`App/MemoraSymbol.swift`、`App/MemoraWordmark.swift` などの共有部品です。
色の値と画面ごとの決まりは `DESIGN.md` が優先です（フォルダの色の面は `DESIGN.md` の「色の面」）。
この文書は決まりを説明するもので、数値や文章をここから推測して複製しません。

## 考え方

手描きは Memora の声、文字とレイアウトは静かに。ロゴ・アイコン・挿絵・小さな動きだけが
手描きで、枠線・ボタンの形・区切り線・本文は標準のままにします。装飾を足すより、
余白・太さ・色の違いで階層を作ります。iPhone 標準の書体（SF とヒラギノ）と、
暖かい紙の色、ネイティブの Liquid Glass を使います。

## ロゴ

| 使うもの | 決まり |
|---|---|
| `MemoraSymbol(variant: .full)` | 幅 65pt 以上。認証は 184pt、Ask AI の始まりは 176pt |
| `MemoraSymbol(variant: .compact)` | 幅 64pt 以下。サイドバー 40pt、回答の横 34pt、カレンダー連携の丸 40pt |
| `MemoraWordmark` | 「Memora」の文字は必ずこの画像。`Text` で組み直さない |
| サイドバー上端 | compact の印 40pt と wordmark 88pt を並べる |
| Ask AI の始まり | full の印 176pt。吹き出しの挿絵に戻さない |
| 回答・共有カード | 回答の操作列の左に compact 34pt、共有カードは wordmark 87pt、要約ポスターは wordmark 90pt（どちらも色の面の上） |
| アプリアイコン・起動画面 | 承認済み素材をそのまま使う。形・比率・余白を変えない |

ロゴの座標は生成物です。描き直す・丸める・別の図形に置き換える・色を足すことはしません。
ロゴは単色（ライトは濃いインク、ダークは明るいインク）で、ブランドの赤・黄・緑は
状態のための色です。Dynamic Island の黒は端末の表示色なのでそのままにします。
サインイン画面の写真とレイアウトは承認まで触りません。

## 色（`MemoraPalette`）

| 役割 | ライト | ダーク |
|---|---|---|
| 背景 | `F9F5F0` | `2D2B29` |
| 一段沈んだ背景 | `F1ECE5` | `262422` |
| カード | `FFFDFA` | `383532` |
| 浮いた面 | `FFFDFA` | `413D3A` |
| 選択中の面 | `ECE5DC` | `4A4642` |
| 線 | `E2DBD1` | `4F4B47` |
| 文字 | `1C1A17` | `F7F4F0` |
| 薄い文字 | `69625A` | `BFB8B0` |
| 操作 | 文字と同じ | 文字と同じ |
| 操作のラベル | `FFFDFA` | `1C1A17` |
| フォーカス | `454139` | `D0CBC1` |
| 危険 | `A04335` | `F0A18E` |
| 警告 | `805900` | `EBC670` |
| 成功 | `466B48` | `9BC79A` |

- 画面に色の数値を直接書きません。`MemoraPalette` の役割名を使います。
- ダークは黒ではなく、暖かみのあるグレーです。
- 赤・黄・緑の意味は変えません。警告・危険・成功は文字だけに頼らず、
  記号・ラベル・読み上げも添えます。新しい役割の色を足しません。
- 赤い Home の日付タイルと `DEC`、ウィジェット・書き出し画像は承認済みの固定色を保ちます。
- 共有カード・要約ポスター・PDF は、アプリがダークでも明るい紙で書き出します。
  `MemoraPalette.exportPaper`（`FFFDFA`）、`exportInk`（`1C1A17`）、
  `exportMuted`（`69625A`）、`exportBorder`（`E2DBD1`）を使い、PDF の紙は白のままです。
- 他社のロゴとサービスロゴは元の色・比率のまま、確実にそのサービスだと分かる
  場所だけに使います。タイトルの文字から推測しません。
- 写真・カレンダーの分類色・人物アバターなど、コンテンツ由来の色はこの表の外です。
  承認済みの例外は `tools/checks/test_design_consistency.py` に理由付きで記録します。

## 書体（`MemoraTypography`）

すべて iPhone 標準の SF とヒラギノ。独自書体を同梱せず、`UIAppFonts` も足しません。
見本の大きさは標準の Dynamic Type に合わせて伸縮し、違いは太さ・色・余白で付けます。

| 大きさ | 太さ | 使う場所 |
|---|---|---|
| 28pt | 太め・行間せまめ | 記録の題名、画面の題名（`screenTitle`） |
| 22pt | 太め・行間せまめ | 本文の中の大見出し（`editorialTitle`） |
| 20pt | 太め | 見出し、空の画面・接続・ロックの題名（`sectionHeading`） |
| 17pt | 太め | 行の題名、上の題名、サイドバー（`rowTitle`） |
| 17pt | 普通 | 本文、設定の行、ボタン（`body` / `readingBody`） |
| 15pt | 普通 | 補足、検索の抜き出し、設定の値（`secondary`） |
| 15pt | 太め | 設定の区切りの題名だけ（`SettingsSectionTitle`） |
| 13pt | 普通 | 日時、件数、場所（`metadata`） |

- 見出しの余白は上 22pt・下 6pt（`headingSpaceAbove` / `headingSpaceBelow`）。
  題名とその補足は 4pt、設定のまとまりの間は 24pt を目安にします。
- 録音時間などの動く数字は `.monospacedDigit()`。録音画面の大きい時間、共有カード、
  ポスター、PDF、ウィジェット、Dynamic Island は見本の大きさに合わせます。
- 12pt 以下の `.caption` / `.caption2` / `MemoraTypography.caption` は使いません。
  13pt の `metadata` に置き換えます。例外は Home の日付タイル、ウィジェット、
  Dynamic Island、書き出し画像、小さな記号のバッジだけです（検査 R10）。
- 見出しの役割に `.weight(...)` を足しません。役割そのものが太さを持ちます。

## 余白と形

`MemoraSpacing`（4pt グリッド）と `MemoraRadius` を使います。カードは 16pt、
入力欄や小さな面は 12pt、アバターや操作ボタンは丸、シートは OS の角丸です。
画面の左右余白は 20pt、読み物の幅は 680pt、短い説明は 420pt を上限にします。
ボタン・行・ツールバー項目のタップ領域は 44pt 以上を確保し、背景はラベルの中に含めます。
文字サイズを最大にしても、見出し・値・ボタン・行が切れずに折り返します。

## 部品

| 用途 | 部品と決まり |
|---|---|
| アイコン | `Image(icon:)` の手描きグリフ。OS アイコン・キラキラ・脳の直接使用は禁止。保存 ID は変えない |
| 読み込み | 一覧は `MemoraSkeleton`（1画面に1つ）、待ちは `MemoraSpinner`、進み具合は `MemoraProgressLine`、ラベルは `MemoraLoadingLabel` |
| AI の待ち | `MemoraWritingMark` と動かない文字。画面の大きな待ちは `MemoraFramePlayer(drawing:label:)` |
| 録音 | 波形は `MemoraVoiceLine`、録音中の印は `MemoraRecordingDot`。赤は録音の印だけ |
| 空・失敗 | 画面全体は `MemoraEmptyState(illustration:)`（絵は 232pt）。画面の一部だけは `MemoraEmptyNote`。絵のない空画面を作らない |
| 設定・接続 | 未設定の時だけ `MemoraSetupHeader(illustration:title:message:)`。設定後は消す |
| 完了の一度きり | タスクの `MemoraCheckCircle` と `.memoraStruck`、旗の `MemoraFlagMark`、コピーの `MemoraDoneIcon`、処理終わりの `MemoraFinishingSpinner`、接続確認の `MemoraDoneFlower` |
| 検索 | `MemoraSearchHighlight` で該当語に `MemoraPalette.selection` の面を付ける |
| 書き出し | `MemoraSignatureLine` は共有カード・要約ポスター・PDF だけ。カードは左から線、右に wordmark、下に日時。ポスターは題名下に線、PDF は1ページ目の日付下に線とロゴ付きフッター |

`MemoraEmptyState` の絵は 13 の基本の絵と 13 の設定・接続の絵、
`tasks` のコーヒー（湯気だけ一度動く）を使います。`.gift` はまだ画面に置きません。

## フェードと動き

- 変えるのは透明度だけ、または 4pt 以下の小さな移動。ぼかし・拡大・影は動かしません。
- 一覧・設定・フォームは `MemoraList` / `MemoraForm` が開く時に一度だけフェードします。
  行ごとには付けません。
- 下のタブの切り替えは中身だけ 0.2 秒。要約・文字起こし・ノートの切り替えは
  `.memoraSwitchFade(on: 選んだ値)`。上の部品を使わない空画面・接続・Ask AI の始まりは
  `.memoraAppear(order: 0〜3)` を最大 4 か所まで。
- 1つの画面で2回フェードさせません。ガラスの部品はフェードさせず、中身だけ替えます。
- 小さな動き（チェック・消し線・旗・コピー・花丸・湯気）は起きたことを一度だけ伝え、
  静止した同じ絵に戻ります。Reduce Motion では最初から静止画です。
- Reduce Motion はすべての動きを止めて静かな結果にします。処理や画面の切り替えを
  待たせません。画面が裏にある間も止めます。

## Liquid Glass とナビゲーション

- ガラスは、上のボタン、質問欄、＋ボタン、下のタブの選択、浮いた操作、シートに使います。
  カード・一覧の行・本文・絵・書き出しには使いません。ガラスの上にガラスを重ねません。
- `UINavigationBarAppearance` / `UITabBarAppearance` / `UIToolbarAppearance` /
  `UIDesignRequiresCompatibility` は使いません。画面の中身はガラスの下まで流し、
  色の帯は、色の表紙が見えている間だけです。見本の白い丸や枠線で代用せず、OS のガラスに任せます。
- タブは Home / Library / Ask AI の3つで、アイコンだけを中央に並べます。
  選択のレンズは1つだけ動き、選択中の塗りアイコンを表示します。
- ルートのスクロールでタブ列と＋は質問欄へ向かって縮み、約 90pt で表示リンクが
  近い側へ落ち着きます。上端 8pt と短い一覧では元に戻ります。質問欄の幅と左右 20pt は
  変わらず、背景だけが旧＋の場所へ広がって四隅の角丸を揃えます。
- 空の画面・設定・シートの戻るはネイティブ。戻るジェスチャー、スワイプ、長押しメニューを
  隠しません。Figma の承認は `node.devStatus.type == READY_FOR_DEV` を読み取りで確認できた時だけ
  仕様として扱います。

## 画面の決まり

- **Home**: 題名 17pt、補足 13pt。記録行は題名・時刻と長さ・フォルダを同じ補足行にまとめ、
  行を増やしません。区切り線は行間に1本、最後の行には付けません。
- **Library**: フォルダは色の面に載せた図柄（`DESIGN.md` の「色の面」）。一覧は行間に1本ずつ区切り、
  最後の行には付けません。検索はヒットした語句に面を付けます。
- **フォルダ**: 概要を最初に開き、概要・ファイル・チャット・成果物の切り替えを
  ナビゲーション直下に固定します。概要は、次の会議、残っているタスク、まだ決まっていないこと、
  最近決まったこと、サブフォルダ、最近のファイルの順に、空の節を省いて表示します。
- **記録**: 題名 28pt。フォルダと参加者を1行に並べます。要約は決まったこと・次にすること・
  まだ決まっていないことの順。文字起こしは話者と時刻を1行にし、発言はその下。
  再生中の発言だけに面を付け、再生の棒は質問欄のすぐ上に置きます。
- **設定**: 区切りの題名は 15pt 太め、アイコンは 21pt、区切り線はアイコンの右から引きます。
  値を右に置き、最大文字では題名の下へ折り返します。
- **タスク**: 完了は手描きのチェックと線（`.memoraStruck`）。期限切れだけ赤、それ以外は
  薄い文字。完了を戻す時は動かしません。
- **検索**: 抜き出しと題名の該当語に `MemoraPalette.selection` の面を付けます。
  「Memora に聞く」の行にはロゴを置きます。
- **Ask AI**: 始まりは 176pt のロゴ、質問候補は下に寄せて質問欄の幅に揃えます。
  回答の根拠は1つの面にまとめ、最後に 34pt のロゴと右の操作アイコンを置きます。
  回答は吹き出しにせず、本文と同じ面に静かに置きます。
- **書き出し**: 共有カード・要約ポスター・PDF は明るい紙とインク、フォルダの色、ロゴ。
  Web の2ページ（サインイン完了・失敗）と Bridge のページは標準書体とライト/ダークの CSS 変数、
  同じ図の SVG を使います。PDF は検索可能な文字・リンク・表・ページ番号を保ちます。
- **ウィジェット・ロック画面・Dynamic Island**: `MemoraWidgetInk` の単色と
  ウィジェット用ロゴ。会話を記録は明るい時に濃い面、暗い時に明るい面。
  録音の入り口はマイクのアイコンに揃えます。

## 情報設計と変えてはいけないもの

- ルートは Home / Library / Ask AI の3タブ。Library はフォルダ一覧とフォルダ内の
  ファイル・資料・チャット・成果物。Journal はタブではなく、記録がある時だけ
  ライブラリ・`memora://journal`・設定から保管画面を開けます。
- 設定はサイドバー下端のアカウント行と歯車から開きます。設定の根はプロフィールを先頭に、
  録音・AI・つながり・このiPhone・サポートの5グループ。値は読み込み済みの端末内状態だけを使います。
- 保存 ID、enum の rawValue、バックアップ形式、共有形式、プロフィール・写真・音声の参照方式を
  変えません。削除は戻せるか明示確認。フォルダ削除で中のファイルを消しません。
- 声の登録・録音・文字起こし・要約・AI 応答は、失敗しても内容を失わず、再試行と
  元の音声・原文を残します。外部送信は許可された範囲だけ。サンプルを実データとして扱いません。
- 音声・文字起こし・要約が実際に進んでいないのに、動きや進捗を演出しません。
  記録の保存前に完了の部品を出しません。

## 検査と証拠

```sh
python3 -B tools/checks/test_brand_renewal.py --strict
python3 -B tools/checks/test_brand_addition.py --strict
python3 -B tools/checks/test_design_consistency.py
python3 -B tools/checks/test_design_tokens.py
python3 -B tools/checks/test_liquid_glass.py
python3 -B tools/checks/check-motion-policy.py
bash tools/checks/run-native-polish-checks.sh
python3 -B tools/checks/run-document-pdf-checks.py
```

視覚回帰は `tools/checks/fixtures/visual-baselines/manifest.json` と
`tools/checks/visual_regression.py`。基準画像は目で確認した時だけ更新し、自動更新しません。
シミュレーターの結果は実機のガラス・電池・発熱・触覚・マイク・Face ID を証明しません。
それらは実機で確認するまで `Device Pending` / 未実行と記録します。

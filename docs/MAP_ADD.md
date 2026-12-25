# 追加の割り当て表（段階E: 2026-12-26 完了）

`Memora_next_kit` の `MAP_ADD.md` をリポジトリに取り込み、全行を確認して「済」にした。
- 設定とつながりの絵・追加の空表示・小さな動き・アプリ外の書き出し（Web 2ページを含む）を反映。
- 検査: `python3 -B tools/checks/test_brand_addition.py --strict` 0件、`test_brand_renewal.py --strict` 0件。
- 実機のガラス・電池・触覚は `Device Pending`（この環境ではシミュレーターのみ）。
- `.gift` は指示どおり未使用のまま追加のみ。

済んだら「済」に印を付ける。

## 1. 設定とつながりの絵（13か所）

| 済 | 場所 | 今 | 変えたあと | 見本 |
|---|---|---|---|---|
| 済 | CalendarConnectionSheet.swift | 上のぼかし絵と3つの丸 | `.link` の絵（幅232pt、面は `MemoraPalette.card`）。`CalendarAmbientGradient` は消す。下の行のApple・Googleの印は今のまま | `XCal` |
| 済 | OmiPairingView.swift 探している時 | 4重の丸と印 | `.device` の絵（幅232pt） | `XFind` |
| 済 | OmiPairingView.swift 接続できた時 | 黒い丸とチェック | `MemoraDoneFlower` | `XConn` |
| 済 | BridgeSettingsView.swift 未接続の時 | 文字だけ | フォームの一番上に `MemoraSetupHeader(illustration: .mac, …)` | `XMac` |
| 済 | LockScreenView.swift | 盾のアイコンと四角 | `.lock` の絵。ボタンは下に置く | `XLock` |
| 済 | VoiceProfileView.swift 未登録の時 | 文字だけ | 一番上に `MemoraSetupHeader(illustration: .voice, …)` | `XVoice` |
| 済 | LocalVoiceModelSetupView.swift 未取得の時 | 文字だけ | `MemoraSetupHeader(illustration: .download, …)` |  |
| 済 | SpeakerIdentificationSettingsView.swift 未取得の時 | 文字だけ | `MemoraSetupHeader(illustration: .download, …)` |  |
| 済 | AICreditsView.swift | 文字だけ | 一番上に `MemoraSetupHeader(illustration: .ink, …)` |  |
| 済 | SettingsBackupView.swift 一度も書き出していない時 | 文字だけ | `MemoraSetupHeader(illustration: .jar, …)` |  |
| 済 | TeamJoinSheet.swift | 文字だけ | `MemoraSetupHeader(illustration: .letter, …)` |  |
| 済 | ExcludedPlacesView.swift 空の時 | `.tasks`（前の表の指定） | `MemoraEmptyState(illustration: .place, …)` に替える |  |
| 済 | CallVerifiedView.swift | 緑の丸 | `MemoraDoneFlower`（電話機能は今は非表示。部品だけ揃える） |  |

- `MemoraSetupHeader` は**未設定の時だけ**出す。設定が済んだら消し、いつもの項目から始める（AIクレジットだけは常に出す）。
- 絵だけを置く画面では、検査が見つけられるように `illustration: .device` の形（引数名つき）で渡す小さいビューにする。
- 題名と説明は今の画面にある文を使う。同じ文を2回出さない（上に移した文は元の場所から消す）。
- `.gift`（新しくなりました）は、まだ使う画面がない。画面を勝手に足さない。

## 2. 文字だけの空の表示（30か所）

`docs/BRAND_RENEWAL_MAP.md` に入っていなかった場所です。画面全体が空なら絵、一部だけなら `MemoraEmptyNote` にします。

| 済 | ファイル | 行 | 今の文言 | 変えたあと |
|---|---|---|---|---|
| 済 | AIInterfaceSourceList.swift | 27 | 参照できる資料がありません。必要な情報を改めて依頼してください。 | `MemoraEmptyNote` |
| 済 | AIMemoryView.swift | 28 | まだ何も覚えていません | `MemoraEmptyState(illustration: .notebook)` |
| 済 | AIPluginMenu.swift | 33 | 候補がありません | `MemoraEmptyNote` |
| 済 | AddPeopleSheet.swift | 52 | 連絡先が見つかりません。 | `MemoraEmptyNote` |
| 済 | BridgeSettingsView.swift | 367 | 利用できるAIがありません。MacでCLIのインストールとログインを済ませてください。 | `MemoraEmptyNote` |
| 済 | BridgeSettingsView.swift | 385 | 一致するモデルがありません | `MemoraEmptyNote` |
| 済 | CalendarSelectionView.swift | 23 | カレンダーが見つかりません。 | `MemoraEmptyState(illustration: .calendar)` |
| 済 | CompanyPresentationLayoutView.swift | 33 | プレースホルダーはありません。 | `MemoraEmptyNote` |
| 済 | CompanyPresentationProfileView.swift | 32 | 関連付けられたレイアウトはありません。 | `MemoraEmptyNote` |
| 済 | ComposerDraftRecoveryView.swift | 121 | 退避した下書きはありません。 | `MemoraEmptyNote` |
| 済 | ConversationAttachmentView.swift | 61 | 読み取れる本文がありません。元の資料を確認できます。 | `MemoraEmptyNote` |
| 済 | JobsStatusView.swift | 14 | 処理待ちのジョブはありません。 | `MemoraEmptyState(illustration: .tasks)` |
| 済 | JournalPeopleFields.swift | 27 | 登録された人物はまだいません。サイドメニューの「人物」から追加できます。 | `MemoraEmptyNote` |
| 済 | MCPServersView.swift | 12 | まだ接続先がありません | `MemoraEmptyState(illustration: .link)` |
| 済 | MeetingBriefSection.swift | 47 | 前回の記録に、残っているタスクや未決事項はありません。 | `MemoraEmptyNote` |
| 済 | MeetingTasksSection.swift | 13 | この会議からタスクは見つかりませんでした | `MemoraEmptyNote` |
| 済 | MeetingTranscriptContent.swift | 54 | 文字起こしはありません | `MemoraEmptyState(illustration: .minutes)` |
| 済 | PersonDetailView.swift | 40 | 関連する記録はありません。記録を開いて参加者に追加できます。 | `MemoraEmptyNote` |
| 済 | PresentationQualityView.swift | 45 | 機械検査の指摘はありません。 | `MemoraEmptyNote` |
| 済 | ProjectPhotoGrid.swift | 36 | 一致する写真はありません | `MemoraEmptyNote` |
| 済 | ProjectSourceMembershipSheet.swift | 46 | 資料が見つかりません。 | `MemoraEmptyState(illustration: .sources)` |
| 済 | ResearchWatchSettingsView.swift | 34 | 監視中のテーマはありません。 | `MemoraEmptyState(illustration: .search)` |
| 済 | ResearchWatchSettingsView.swift | 80 | 前回から変わった資料はありません。 | `MemoraEmptyNote` |
| 済 | ShareInboxView.swift | 18 | 未取り込みの共有はありません | `MemoraEmptyState(illustration: .letter)` |
| 済 | SharedProjectView.swift | 27 | 記録はありません | `MemoraEmptyNote` |
| 済 | SharedRecordView.swift | 19 | 要約はありません | `MemoraEmptyNote` |
| 済 | SharedRecordView.swift | 37 | タスクはありません | `MemoraEmptyNote` |
| 済 | TaskMeetingPicker.swift | 18 | 一致する会議はありません | `MemoraEmptyNote` |
| 済 | UpcomingEventsRow.swift | 28 | 今後のイベントはありません | `MemoraEmptyNote` |
| 済 | WebhookSettingsView.swift | 13 | まだ送り先がありません | `MemoraEmptyState(illustration: .link)` |

- 1文だけの時は、最後の「。」を付けない。次にすることが続く時だけ2文にして、今の「。」を残す。
- `AIMemoryView` は、何も覚えていない時が絵、検索に合わない時が `MemoraEmptyNote`。
- 選択用の小さい画面（`AIPluginMenu` など）は、絵を出さない。

## 3. 小さな動き（見本 `XMove`）

| 済 | 場所 | 今 | 変えたあと |
|---|---|---|---|
| 済 | TaskRow.swift | 丸のアイコン | `MemoraCheckCircle(isOn: task.isCompleted)` |
| 済 | TaskRow.swift・SharedRecordView.swift | `.strikethrough` | `.memoraStruck(task.isCompleted)` |
| 済 | CaptureSessionView.swift 重要マーク | 旗のアイコン | `MemoraFlagMark(count: model.recordingMarkers.count)`。今の触覚は残す |
| 済 | AIResponseActionBar・AIAnswerShareSheet・AIResponseCodeBlock | `didCopy ? .checkmark : .docOnDoc` | `MemoraDoneIcon(icon: .docOnDoc, isDone: didCopy)` |
| 済 | MemoraEmptyState.swift | `illustration.image` | `.tasks` の時だけ `MemoraCoffee()`。ほかは今のまま |
| 済 | 議事録の一覧の行（文字起こし中・要約中） | `MemoraSpinner` 16pt | `MemoraFinishingSpinner(isFinished:)`。画面を開いている間に終わった時だけチェックを出し、開き直した時は何も出さない |

- 選ぶための丸（資料を選ぶ、候補を選ぶなど）は今のアイコンのまま。`MemoraCheckCircle` は**タスクの完了だけ**に使う。
- 戻す時（未完了に戻す）は動かさず、すぐ消す。

## 4. アプリの外に出るもの（5か所）

| 済 | 場所 | 変えたあと | 見本 |
|---|---|---|---|
| 済 | AIAnswerShareCard.swift | 灰色のぼかしをやめ、紙の色の1枚にする（面は `FFFDFA`、枠線 `E2DBD1` 1pt、文字は `1C1A17`、角丸24。書き出す画像なので、ダークでも同じ色）。下に `MemoraSignatureLine(loopScale: 0.95)`（線2.6pt）を左の端から引き、右に `MemoraWordmark` 幅87pt。日時はその下、右揃え | `XCard` |
| 済 | MeetingSummaryPosterCanvas.swift | 「/ SUMMARY」と等幅の文字をやめる。上は左にロゴの文字、右に日付。題名の下の黒い線を `MemoraSignatureLine(loopScale: 1.7)`（線4.4pt）に替え、左の端から引く。題名と見出しはiPhone標準の太め（semibold）。面の色は共有カードと同じ | `XPoster` |
| 済 | DocumentPDFRenderer.swift・DocumentPDFLayout.swift | 1ページ目の日付の下に `MemoraSignatureLine.cgPath(width: 250, loopScale: 0.62)`（線2pt）を紙の左端から引く。PDFは上下が逆なので反転して描く。題名と見出しはiPhone標準の太め（semibold）。紙は白のまま。表と本文は今のまま。下の「Memora · 1 / 2」の左にロゴ幅18pt | `XPdf` |
| 済 | ChatGPTLoopbackCallbackServer.swift | `successPage`・`failurePage` を `web/sign-in-success.html`・`web/sign-in-failure.html` の中身に替える | `XWeb` |
| 済 | bridge/src/server.js `landingPage` | `web/bridge.html` の中身に替える。`__BASE_URL__` は今の `baseURL(config)`、`__FINGERPRINT__` は今の証明書の段落（ない時は空） | `XWeb` |

- 共有カード・ポスター・PDFは、アプリがダークの時も、いつも明るい紙で書き出す。
- 文章の省略の決まりと、読み上げの内容は変えない。

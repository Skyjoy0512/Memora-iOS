# 2F 設定とつながり からまとめへ

## 共通への要望
- `ContentView`（shared）: `WhatsNewSheet` を更新後はじめて開いた時に1回だけ出す。`WhatsNewSheet.shouldPresent` を判定し、閉じた時に `WhatsNewSheet.markSeen()` が呼ばれるようにする（シート側の `onDisappear` でも記録済み）。設定›ヘルプと規約›新しくなったこと からは `SettingsCategoryView` で接続済み。
- `MemoraForm`（shared）: 行の `.listRowBackground(Color.clear)` が外側の `MemoraForm` のカード色に上書きされるため、絵や大きいボタンをカードの外に出す目的では効かない。`SHelp` は Section header/footer、`SettingsBackupView` と `XMac` は独自 ScrollView で対応した。共通の「カードの外の行」の仕組みがあると他画面も揃えやすい。
- `SummaryTemplateMarketplaceView` / `SettingsCategoryView` などで使う共通の空状態行・カードなし行は、上記のとおり `MemoraForm` 側の対応が必要（各ファイルには指定の `.listRowBackground(Color.clear)` と `.listRowSeparator(.hidden)` を入れてある）。
- `MemoraModel+SystemNavigation.openBackupSettings()`（shared）: `settingsPath = [.category(.data), .backup]` のまま。`.data` を `SettingsBackupView` にしたため、同じ画面が2枚重なる。`[.category(.data)]` だけにするか、`.backup` ルートを別画面にするか決めてほしい。
- `TaskReminderScheduler` / `TaskCompletionNotifier`（library）: 「確認が必要な時」「タスクの期限」を別々に切り替える保存キーと参照が無い。`SView` では「準備中」と表示している。個別キーを追加する場合は `SettingsCategoryView` から渡せる。
- `MemoraTemplatePicker`（shared）: `MemoraDrawnTemplateThumb(choice:delay: 順番 * 0.12)` の順番遅延が無い。`SummaryStyleSettingsView` は独自ピッカーで対応済み、`SummaryGenerationSheet` など共有ピッカー側は未対応。

## 直しが要るテスト
- `tools/checks/test_experience_presentation.py`: `PaywallView` の見本の文言変更（「これから出るプラン」「今のプラン」等）で `Text("提供予定のプラン")` の固定文字列が無くなった。他の contract（`Text("いま利用できること")`・`plan.priceLabel`・`plan.monthlyCredits`・`Button("このiPhoneの設定に保存")` 等）は残している。
- `tools/checks/test_settings_presentation.py` / `test_brand_addition.py --strict` / `test_brand_moments.py` / `test_brand_motion.py` は通過確認済み（残りは他レーンのみ）。
- 今ラウンドの文言変更: 設定の `Web検索` は「自分から調べる」、`ロックと外部送信` は「アプリをロックしている時は…」と下の注記2つ・クラウドAIの利用内訳・Web検索キー時の行、`ワークスペースと共有` の「自分が共有したもの」は「準備中」、`録音デバイス` は「PLAUDの場合」行を追加、`要約のしかた` の詳細設定に「処理の状況」、`使うAI` は「Web・PDF・動画の要約」と「登録したモデルを指定」の行が復帰、`AIサービスとモデル` は `AIServiceModelSettingsView` に分離。関連する `tests/settings-polish.e2e.ts` / `tests/screen-polish.e2e.ts` / `tests/agent-entry.e2e.ts` の期待を更新する。
- `tests/settings-polish.e2e.ts`: 設定ルートの「プロフィール」値（名前は未設定）、`要約スタイル`→`要約のしかた`、`声のプロフィール/話者識別`→`自分の声/録音のあとに話者を分ける`、`要約テンプレート/処理の状況`→テンプレート/仕事・活動、`常駐エージェント`→スキル/決まった時間の依頼、連携詳細の `未接続/利用できません/接続`→`まだつながっていません/Gmailにつなぐ`、プランの `閉じる`→`戻る`・`法人ライセンスコードを入力`→`会社のライセンスを入れる`、容量画面の文言変更、ヘルプ画面のタイトル/行構成が変わる。
- `tests/screen-polish.e2e.ts`: プロフィールのサインインボタン名（`サインイン、このiPhoneのみ`）、プラン画面の `ライト/Pro` の選択状態と `戻る`、AIクレジットの行名が変わる。
- `tests/agent-entry.e2e.ts` / `tests/native-header.e2e.ts`: 録音デバイスの行名（`PLAUD`/`その他・ボイスメモ`→`ほかのアプリの音声`/`ICレコーダーの音声`）、`Omi` の見出し、Omi検索の文言（`Omiの電源を入れて、…`）が変わる。`recorder.omi`/`recorder.plaud`/`recorder.other` の識別子は残し、PLAUDの場合の行を `recorder.plaud` に、ほかのアプリの音声を `recorder.otherApps` にした。
- `tests/gmail-connection.e2e.ts` / `notion-connection.e2e.ts` / `connector-presets.e2e.ts` / `calendar-context.e2e.ts` / `uiux-simplification.e2e.ts` / `mcp-connection.e2e.ts`: 連携詳細のボタン名（`Gmailにつなぐ`/`Notionにつなぐ`/`接続`）、状態文言（`まだつながっていません`）が変わる。`connector.requirement` は残している。
- `tests/review-fixes.e2e.ts` / `journal-failure.e2e.ts` / `experience-polish.e2e.ts` / `screen-review-samples.e2e.ts` / `step5-accessibility.e2e.ts` / `meeting-archive-protection.e2e.ts`: `settings.category.data` の画面が `保存容量/バックアップ` の別画面から `容量とバックアップ` の統合画面に変わり、`保存容量`/`バックアップ` の行表示が変わる。`settings.journalArchive` は残している。
- `tests/settings-polish.e2e.ts` の外観テスト: `外観` ボタン→`自動/ライト/ダーク` の3択タイルに変わる（`AppearancePreference.shortLabel`）。
- `tests/design-refresh.e2e.ts`・`tests/mcp-connection.e2e.ts`: MCPサーバーは「連携サービス」一覧ではなく右上の「連携を追加」から開く。`MCPサーバーを追加・接続` 導線がマーケット側に残っているか確認する。

## できなかった所
- `SWeb` の「今月の無料分」「プランに入る」は指示どおり非表示。無料枠ができるまで `WebResearchSettingsView` に追加しない。「自分から調べる」・「質問の前に毎回聞く」・「見ないサイト」は保存先と実際の動作がまだ無いため「準備中」表示にした。
- `SModel` は既存の `AIServiceSettingsView.swift` が `owners.json` に無く、前回記録から変更すると `check_owner.py` で受け持ち外になるため、新しい `AIServiceModelSettingsView.swift` に実装して `AISettingsView` から開くようにした。元の `AIServiceSettingsView.swift` は未使用のまま残している（まとめで削除できる）。`LLMModelPickerView` / `RegisteredLLMsView` は既存の一覧画面のまま（遷移は「一覧から選ぶ」「登録済みモデルを管理」から）。
- `FeatureAIModelSettingsView` の項目名は「議事録の要約 / Ask AI / Web・PDF・動画の要約」で、`SAI` の行ラベル（要約 / Ask AIの回答 / Web・PDF・動画の要約）と完全には揃っていない。
- `SettingsBackupView` の容量カードは実データが0件の時 "0 KB"、バックアップ未実施時は「まだありません」と表示する（見本の数値は例）。90日より前の音声がある状態での「計算しています」と件数表示は実データが無く未確認。
- `SAI` の「モデルの上限」は `ModelCapabilitiesView` のまま、`SModel` の「モデルを追加」は登録済みモデル管理から行う。
- Face IDで開くの0.9秒の演出は実装したが、シミュレーターに生体認証を登録できず、実機での認証成功時の見た目は未確認（コードとビルドのみ）。`AppLockService` の既存チェックは認証成功を待つため通常より最大0.9秒遅れる（Reduce Motionでは即時）。
- 明るさを変える円形の開きは自動→ダークで実機シミュレーター確認済み（スナップショットの写しは消え、ダーク表示になった）。サービスにつなぐ反応は Notion 接続で「つながりました」表示まで確認、カレンダー接続は許可後に接続済み表示まで確認（反応の途中はシステム許可ダイアログのため画像未取得）。
- シミュレーターでの見た目確認は設定ルート・要約のしかた・使うAI・AIサービスとモデル・ロックと外部送信・ワークスペースと共有・表示と触覚・Web検索・録音デバイス・Macとつなぐ・連携サービス/詳細・Notion・声の登録・容量とバックアップ等の一部。全32画面のライト/ダーク/最大文字の通し確認は未完。

## 実機で見る所
- ライト/ダーク両方でのウィンドウ全体のガラス（戻る・その他・シート）、Dynamic Type最大での `SSum` の横スクロール、`SMem` のスイッチ行、`SAI`/`SModel` の長い値、`KWork` の16分類、`STeam`/`SWork` の折り返し。
- Reduce Motion / Reduce Transparency での画面切り替え・サインインの `.memoraDrawIn`・`SHelp`/`GLo` の書入れ。
- 実機のマイクでの `XVoice` 声の登録（同意・失敗・削除・モデル取得）、OmiのBluetooth探索/接続/電池表示、BridgeのQR読み取りと証明書固定、Gmail/Notionの実OAuth、Brave APIキーでのWeb検索、通知権限の許可・拒否時の `SView`。
- サインイン（Apple/Google/ChatGPT）の実機アカウント、および他社ロゴの表示。

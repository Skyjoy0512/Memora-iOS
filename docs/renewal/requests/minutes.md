# 2C 議事録 からまとめへ

## 共通への要望
- `RootTabView`（shared）: PTrans/PSummary/EError の待ち・失敗画面では、共通の質問欄「この記録に質問」が「ホームに戻る」「もう一度試す」に重なる。処理中（importing/transcribing/organizing）と文字起こし失敗（transcript が空の failed）の詳細では質問欄と下部ガラスを隠してほしい。現在はボタンを `bottomContentClearance` の分だけ上げて回避している。
- `MemoraTalkMap`（shared）: 指ドラッグで再生位置を動かし、話し始めの 8pt 以内で 0.18 秒のばねに吸いつき、指の上に黒い札（56×26、角13、時刻15太め）を出し、吸いついた時だけ `.selection` を鳴らす動きが未実装（今はタップのみ）。`MeetingPlaybackBar` 側のスクラバーには実装済み。
- `MemoraFormat.duration` / `MemoraTalkMap`（shared）: 見本の `0:00`・`8:12`・`48:12` に対し `MemoraFormat.duration` は分に先頭ゼロを付ける（`00:00`）。`MinutesDateFormat.clock` を議事録側の表示に使い、`MemoraTalkMap` は共有部品のまま残している。
- `ToolbarMenuGlyph` / `ToolbarMenuActionItem`（shared）: 記録画面右上が「共有（丸ガラス）＋その他（ガラス無し）」になる。見本では共有とその他が1つのガラスにまとまり、メニューにもガラスが効く。右上2つを1つのガラスにまとめてほしい。
- `AddTaskView`（library）: 接続表の「3つのまとまり、題名は太め、担当の行は右に顔と名前」を `TaskEditView` に適用したが、`AddTaskView` は library のため未変更。
- `AIReplyActionsRow`（ask）と人物の開閉の行（library）: `MemoraOpenArrow(isOpen:)` への置き換えが未実施（`CollapsibleInsightSection` は対応済み）。`PeopleView` の `.memoraEnter()` も未対応（`PeopleManagerSheet` は対応済み）。

## 直しが要るテスト
- `tools/checks/test_detail_presentation.py`: 文字起こしの顔・名前アニメーション・引用マーカー・`0:00` 表記に対応して、`test_transcript_time_and_speaker_share_one_slot_contract` と `test_transcript_controls_are_removed_and_speaker_label_is_larger` の期待文字列（`Text(segment.speaker)`、旧 `timeSlot` の形、`timeSlot` 内の `.tap`）を更新する。再生中の面は進捗に合わせて伸びる描画になったため、旧 `MinutesLayout.selectionCardRadius` 固定の期待も更新する。
- `tools/checks/test_brand_renewal.py --strict`: `docs/DESIGN_CONSISTENCY.md` の画面一覧に `SummaryTemplateChoicesView` と `TaskAssigneeEditorView` を追加する（未掲載の残り2件はこの2画面）。

## できなかった所
- `MeetingPlaybackBar` はサンプル記録に音声が無く、実際の再生・スクラブ・速度変更・スナップの見た目と触覚を確認できなかった（コードとビルドのみ）。
- `TranscriptSegmentText` の発言を押して再生した時の `selection` の面が再生位置に合わせて左から右へ伸びる描画は実装したが、シミュレーターのサンプル記録に音声が無く、実際の再生位置での伸び方は未確認（コードとビルドのみ）。引用の `.memoraMarked` は実装済み。
- `DocumentPDFExportProgressView` の準備中の「やめる」は追加したが、準備中の瞬間をシミュレーターで止めての見た目確認はしていない。
- `PeopleManagerSheet` はカード＋ScrollView にしたため、行のスワイプ操作を「その他」メニューと長押しメニューに移した（編集・写真・削除の機能は残している）。

## 実機で見る所
- 再生の棒・右上ガラス・シートのガラス（Liquid Glass）の見え方と、Reduce Motion / Reduce Transparency の切り替え。
- 音声付き記録での文字起こし再生、口が動くのが再生中の1人だけであること、話者名変更の縦回転と `MeetingPlaybackBar` のスナップ／速度。
- 写真の貼り付け（落ちる動きとテープ）、フォルダ移動成功の紙とフォルダの動き（96pt、0.72 秒、−11°のばね）と触覚。
- 保存直後の題名の下線（録音保存から開いた時）と、処理完了時の `MemoraFinishingSpinner` → 中身の入り方。
- 要約の履歴シート（半分の高さ）と復元、外部送信の許可で区分を変えた時の権限解除、iPad/最大文字での TaskEditView・SummaryGenerationSheet の折り返し。
- 音声付きの長い記録での発言タップ再生、再生位置に合わせた `selection` の面の伸び、文字起こしの各行の再生同期。

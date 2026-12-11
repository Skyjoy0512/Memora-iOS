# Memora — IA Redesign Validation

更新: 2026-12-09
ブランチ: `feat/ia-redesign`

このファイルには **実際に実行したコマンドと結果** だけを書く。
未実行のテストを成功として記載しない。

## 環境

- iOS 27.2 SDK / Bitrig 組み込み iPhone 18 Pro Max シミュレータ
- `bitrig build` / `bitrig preview` / `bitrig test`
- 基準コミット: `7958aff19ade2d0a5380807253dd2f326877f445`

## ビルド履歴

| 日時 | コマンド | 結果 |
| --- | --- | --- |
| 2026-12-09 | `bitrig build -destination 'generic/platform=iOS Simulator'`（基準） | **BUILD SUCCEEDED** |
| 2026-12-09 | 同上（タブ再編・Home・フォルダ・検索・自動分類） | **BUILD SUCCEEDED**（最終。警告 13 件は既存の deprecation 等） |

ログ: `/Users/ken/Library/Bitrig/Users/23515/Builds/a8e58691-1b31-4bb3-8c2f-f9dec163a2ea/logs/`

## SelfChecks（アプリ内）

Settings › 診断とプレビュー › 計測と自己チェック で実行し、画面で確認。

| チェック | 結果 |
| --- | --- |
| Main navigation（タブ順・旧 raw value・独立スタック・AI scope） | 成功 |
| Folder hierarchy（深さ・subtree・循環拒否・深さ上限） | 成功 |
| Destination icons（house / folder / chat） | 成功 |
| Library visibility | 成功 |
| Project filing | 成功 |
| 既存チェック一式（表示・要約・音声・保存・人物・ジャーナル等） | 成功 |

スクリーンショット: `docs/ia-redesign/self-checks.png`
（`Folder hierarchy` / `Main navigation` / `Destination icons` が緑で表示）

## Simulator で実行した手動シナリオ

1. **起動**: アプリを開くとホームが選択され、`最近の議事録` が表示される。
2. **フォルダ作成**: ライブラリ › 表示オプション › 新しいフォルダ → 作成。
   作成後にフォルダ詳細が開き、`ファイル` タブが選択されることを確認。
2. **サブフォルダ**: フォルダ › 追加 › サブフォルダを作成 → 「週次定例」。
   シートに「あと3階層まで」と表示されることを確認。
3. **複数所属**:
   - 「KWPreview1205」の PDF と Web を「開発定例会」に追加。
   - 「開発定例会」で Web を長押し › フォルダから外す。
   - 「KWPreview1205」に PDF と Web が残り、`すべてのファイル` が 6 件のまま
     （複製されていない）ことを確認。
4. **フォルダ削除の安全側**: ルートの「開発定例会」を削除。
   - サブフォルダ「週次定例」がルートへ移動。
   - 中の Web は未分類へ移動。
   - `すべてのファイル` の件数が変わらないことを確認。
5. **検索**:
   - 「Example」→ Web 2 件が `フォルダ名つき` で表示。
   - 「週次」→ フォルダ 1 件が表示。
6. **会議詳細**: サンプル議事録で、タイトル・日時・長さ（12分）・参加者・
   保存先フォルダの行を確認。保存先行からフォルダ変更シートを開ける。
7. **Home 検索**: サイドメニューの検索要求で Home の検索欄が開き、議事録を絞り込める。
8. **Home クイックアクション**: Home タブ長押しで 録音 / 音声取り込み / ノート が出る。
9. **フォルダ AI の参照範囲表示**: チャットタブに「このフォルダとサブフォルダの
   ファイルを参照します。」が出る。
10. **ライト / ダーク**: ライブラリ、フォルダ、議事録詳細を両方で確認。
11. **Dynamic Type**: `accessibility_extra_large` で Home / Library / フォルダを確認。
   Home の行に左右インセットを追加し、フォルダ行のメニューを AX サイズで隠した。
12. **AI 参照範囲**: 表示を確認（サブフォルダ参照トグルの実効は未検証）。
13. **表示密度**: ライブラリのフォルダを2列カードにし、Home・フォルダ・検索の
    行間を広げた。ライト / ダーク、AX サイズ（カード1列）を確認。
14. **ファイルカード**: Home・フォルダ・検索のファイルを、大きなタイトルと
    種別タイルを持つカードに変更。ダークモードも確認。
15. **Hero遷移**: Homeのカードから議事録詳細を開く様子をシミュレータで録画し、
    フレームを抽出して確認。0.75秒でカードが拡大を始め、0.90秒で詳細が
    カードの中に現れるズーム遷移になっている。
    証跡: `docs/ia-redesign/hero-transition.png`。
16. **カード・遷移後のE2E**: `root-tab-navigation` 10件、`design-accessibility` 3件、
    `ia-folders` 2件、`project-move-persistence` 1件、`project-chat-citation` 1件の
    計17件を再実行し、全て成功。
17. **フラット表示**: Granola を参考に、ファイルとフォルダのカード背景を廃止。
    ファイルは種別アイコン・大きなタイトル・シェブロンのフラット行、フォルダは
    カバーの小さなサムネイルを持つフラット行にした。ライト / ダーク / AX サイズを確認。
    フラット化後に `ia-folders` 2件と `project-move-persistence` 1件を再実行し成功。
    ファイルタイトルは `.headline` に調整（Dynamic Type で拡大）。
18. **サイドバー開閉**: 開く様子を録画し、0.80〜1.36秒で画面が右へ押し出され、
    角丸と影が付きながらサイドバーが現れる元の動きを確認。`compositingGroup`、
    フレームごとの影の不透明度、閉じるオーバーレイの幅計算を削って軽量化した。
    サイドバーの「タスク」から閉じた後にタスク画面へ遷移できることも確認。
19. **ソースの移動**: 「KWPreview1205」のWeb資料を「画面確認（サンプル）」へ
    「フォルダへ移動」で移動。件数が 4→3 / 10→11 に変わり、元のフォルダから
    消えて移動先に現れることを確認。
20. **検索の期間フィルター**: 「Example」で2件表示後、期間を「今日」にすると
    0件（12/5の資料は今日ではない）、「すべて」に戻すと再表示されることを確認。
21. **自動追加ルールの手動追加**: フォルダ › その他 › 自動追加ルール に
    プラスと「カレンダーから追加」が表示され、開くとカレンダー権限の案内が
    出ることを確認（実カレンダーの予定選択は未検証）。
22. **Hero遷移（フラット行）**: フラット行から議事録詳細を開く様子を再録画し、
    0.80〜1.10秒で白い面が行から拡大して詳細が現れることを確認。
    証跡: `docs/ia-redesign/hero-transition.png`。

スクリーンショット:

| 画面 | ファイル |
| --- | --- |
| Home（ライト） | `docs/ia-redesign/home-light.png` |
| Library（ライト） | `docs/ia-redesign/library-light.png` |
| フォルダ ファイルタブ（ライト） | `docs/ia-redesign/folder-files-light.png` |
| 議事録詳細（ライト） | `docs/ia-redesign/meeting-detail-light.png` |
| SelfChecks | `docs/ia-redesign/self-checks.png` |

## 自動テスト

### E2E

| ファイル | 状態 |
| --- | --- |
| `tests/root-tab-navigation.e2e.ts` | 新 IA へ更新・実行済み（10/10 成功） |
| `tests/design-accessibility.e2e.ts` | 実行済み（3/3 成功。サイドメニュー検索が Home でも動くことを含む） |
| `tests/ia-folders.e2e.ts` | 新規追加・実行済み（2/2 成功） |
| `tests/ui-helpers.ts` | `tapTab` にホーム追加、旧 `プロジェクト` はライブラリへ解決 |

実行:

```
MEMORA_E2E_APP_PATH=<bitrig build の Memora.app> \
  npx e2e run tests/root-tab-navigation.e2e.ts tests/ia-folders.e2e.ts --reporter list
```

結果:

```
✓ |ios| tests/ia-folders.e2e.ts (2 tests) 116.02s
✓ |ios| tests/root-tab-navigation.e2e.ts (10 tests) 240.21s

Test Files  2 passed (2)
Tests       12 passed (12)
```

追加の回帰:

```
MEMORA_E2E_APP_PATH=<...> npx e2e run tests/design-accessibility.e2e.ts --reporter list
✓ |ios| tests/design-accessibility.e2e.ts (3 tests) 72.40s
Tests  3 passed (3)
```

Home 検索のタブ / composer 非表示を入れた後、同ファイルの検索テストを再実行し成功:

```
✓ design: toolbar search clears without dismissing input and cancels back to tabs 29.25s
Tests  1 passed (1)
```

フォルダチャットの出典（複数ソース + 写真 OCR + 欠落の再確認）:

```
✓ |ios| tests/project-chat-citation.e2e.ts (1 test) 88.47s
Tests  1 passed (1)
```

複数選択の一括移動と再起動後の維持（フォルダ詳細へ移行して実行）:

```
✓ |ios| tests/project-move-persistence.e2e.ts (1 test) 85.91s
Tests  1 passed (1)
```

階層検索（新規）:

```
✓ |ios| test: folder search includes descendant folders and stays inside the folder it was opened in
```

合計: 18 件成功（root-tab 10、ia-folders 3、design-accessibility 3、
project-chat-citation 1、project-move-persistence 1）。最新ビルドでは
root-tab 10 と ia-folders 3 を再実行して成功。

### 新 IA と前提が合わず未移行の既存テスト

`tests/library-selection-layout.e2e.ts` は、シードした議事録が
**ライブラリのルート一覧にプレビュー付きで並ぶ**ことを前提にしている。
新 IA では議事録は Home と各フォルダにあり、ルートはフォルダ一覧なので、
このテストは移行が必要。アプリ側の不具合ではない。
同様に、旧「プロジェクト」タブ前提のテストは `tapTab` の互換だけでは
画面遷移が合わないものがある。

`ia-folders.e2e.ts` が確認したこと:

- ルートフォルダ作成 → サブフォルダ作成 → アプリ再起動 → 階層が残る。
- 親フォルダ削除後、サブフォルダがルートへ移動し、議事録が未分類に残る。
- 1 つの議事録をフォルダ A から フォルダ B へ「追加」しても A に残る。
- B から「フォルダから外す」と A に残り、SQLite 上の議事録は 1 件のまま。
- フォルダ A を削除しても議事録は消えず、未分類から開ける。

`root-tab-navigation.e2e.ts` が確認したこと:

- 3 タブの等間隔・44pt タップ領域・ライト/ダーク・選択状態。
- フォルダ作成後の `ファイル / チャット / 成果物`、フォルダ単位の AI 入力欄。
- タブごとの下書き保持、検索がタブバーと composer を隠すこと。
- タブのドラッグ、長押しクイックアクション（Home の録音 / 音声 / ノート）、
  連打の収束、`memora://projects` / `memora://journal` / `memora://ask-ai`。

### Unit / Integration

専用のテストターゲットはない。`App/SelfChecks.swift` がビルド内で実行され、
上記の結果を残す。

## 未検証

- 録音 → 文字起こし → 要約 → Home 表示 → 議事録閲覧の実時間 E2E。
- 実カレンダーの定期イベントでの自動分類（EventKit の外部識別子）。
- バックアップ書き出し → 復元の往復。
- VoiceOver の読み上げ順、Reduce Motion の見た目。
- Bluetooth レコーダー、Live Activity、Widget の実機確認。
- 1,000 件規模でのフォルダ件数・検索の性能計測。
- 旧 `プロジェクト` 前提 E2E 19 ファイルの移行（`tapTab` の互換のみ。
  `root-tab-navigation` と `ia-folders` 以外は未実行）。

# Memora 同期契約（iOS 保存形式 v1）

この文書は、Memora iOS の記録を別プロジェクトの Mac 版・Watch 版から読める・書けるようにするための保存形式と境界を定める。iOS 側で実装済みなのはローカル保存・変更台帳・1 件ごとのアーカイブ・旧形式からの移行までで、CloudKit などの同期エンジン自体はまだ実装していない。同期クライアントはこの文書の形式を正本として扱う。

## 1. 保存先と基本単位

- iOS の記録は `Application Support/Memora/memora.sqlite` の SQLite に保存する。
- 文書は `documents(key TEXT PRIMARY KEY, data BLOB NOT NULL, updated_at REAL NOT NULL)` に入る。
- 変更台帳は同じ SQLite の `record_ledger` テーブルに入る。記録の書き込みと台帳の更新は同じ SQLite トランザクションで行う。
- 記録の種類は `kind` の raw value で表す。`meeting`（会議・ノート）、`task`（タスク）、`folder`（フォルダ）、`person`（人物）、`journal`（ジャーナル）、`source`（資料）、`document`（文書・スライド）、`folderChat`（フォルダ内チャット）。
- 記録の ID は UUID。台帳と行キーでは小文字の UUID 文字列を使う。JSON 内の UUID は Foundation の UUID 表現（通常は大文字）で入ることがあるため、比較時は UUID として正規化する。
- 表示順は各コレクションの manifest が持つ。行キーの辞書順やファイル順を表示順として扱わない。

### 1.1 1 件ごとの行文書

会議は以前から、その他の記録は 2027-01-01 の変更から、1 件を 1 文書として保存する。全種類で次の同じ形式を使う。

- 行キー: `rowPrefix + 小文字UUID`。
- 行文書の `data`: 先頭 32 バイトが payload の SHA-256、その後に payload の JSON バイト列。payload は UTF-8 の JSON オブジェクトで、`id` にその記録の UUID を持つ。
- 読み手は行キーの UUID と payload の `id`、digest が一致することを確認する。一致しない行・余分な行・manifest にない行は読まない。
- payload は各記録の既存 Codable 形式。Mac/Watch が知らないフィールドは保持し、書き戻しで消さないことを推奨する。iOS の旧形式移行では、未変更レコードの元バイト列をそのまま行に移す。
- 保存時の変更判定は生の JSON バイト列ではなく、各記録のモデルとしてデコードした内容で行う。旧データに後から追加された項目（タスクの進捗・関係・詳細、人物のプライバシーなど）が既定値で補われるだけの記録は未変更として扱い、行のバイト列と台帳の `updated_at` を変えない。
- 行文書と manifest、台帳、付随する下書き削除などは 1 トランザクションで確定する。片方だけが残る状態を許さない。

### 1.2 manifest

`manifestKey` の JSON は次の形。

```json
{ "schemaVersion": 1, "ids": ["<uuid>", "<uuid>"] }
```

`ids` が表示順そのもの。編集で内容だけが変わったときは manifest を書き直さない。追加・削除・並べ替え・ID の置き換えで manifest を更新する。`schemaVersion` は 1。

### 1.3 旧データの退避

各コレクションには旧形式の全件 JSON 配列キーがある。初回のアーカイブ作成時、旧データは削除せず `legacyKey` にそのまま退避し、旧キーを削除する。旧データは読み手の正本にはしない。移行が途中で失敗・終了した場合は旧キーが残り、次の起動で再試行する。読めない旧データを空のアーカイブで上書きせず、移行の失敗は既存の保存失敗通知で報告する。

旧データに同じ ID の記録が重複している場合、内容が同一の重複は 1 件にまとめる。内容が異なる重複は両方を残し、先の記録は元の ID のまま、後の記録には新しい UUID を割り当てて payload の `id` もその UUID に書き換える。`legacyKey` に退避する旧データのバイト列は重複を含む元のまま変更しない。

| kind | 旧コレクションキー | 行キー接頭辞 | manifestKey | legacyKey |
| --- | --- | --- | --- | --- |
| `meeting` | `memoraMeetings` | `memora.meeting.` | `memora.meetings.archive.v1` | `memoraMeetings.legacy` |
| `task` | `memoraTasks` | `memora.record.task.` | `memora.records.tasks.archive.v1` | `memoraTasks.legacy` |
| `folder` | `memoraSpaces` | `memora.record.folder.` | `memora.records.folders.archive.v1` | `memoraSpaces.legacy` |
| `person` | `memoraPeople` | `memora.record.person.` | `memora.records.people.archive.v1` | `memoraPeople.legacy` |
| `journal` | `memoraLifeLogEntries` | `memora.record.journal.` | `memora.records.journal.archive.v1` | `memoraLifeLogEntries.legacy` |
| `source` | `memoraProjectSources.v2` | `memora.record.source.` | `memora.records.sources.archive.v1` | `memoraProjectSources.v2.legacy` |
| `document` | `memoraDocuments` | `memora.record.document.` | `memora.records.documents.archive.v1` | `memoraDocuments.legacy` |
| `folderChat` | `memoraProjectChats.v2` | `memora.record.folderChat.` | `memora.records.folderChats.archive.v1` | `memoraProjectChats.v2.legacy` |

会議の保存形式はこの変更で変えていない。行キー範囲は接頭辞以上、接頭辞の最後の `.` を `/` に置き換えた値未満（例: `memora.meeting.` 以上 `memora.meeting/` 未満）。

## 2. 変更台帳と削除

`record_ledger` の列は次のとおり。

```sql
CREATE TABLE record_ledger (
  kind TEXT NOT NULL,
  record_id TEXT NOT NULL,      -- 小文字 UUID
  updated_at REAL NOT NULL,     -- Unix epoch 秒
  deleted_at REAL,              -- Unix epoch 秒。NULL は生存
  PRIMARY KEY (kind, record_id)
);
```

- `updated_at` は記録の内容が最後に変わった時刻。画面や操作が直接書くのではなく、`RecordStore` の保存処理が前回の内容との差分を見て、1 か所で更新する。
- 追加・内容の変更があった記録だけ `updated_at` を進める。内容が同じ保存、並び順だけの変更、ゴミ箱への移動では進めない。
- 既存データの移行時は、記録が持つ `updatedAt` を優先し、なければ `createdAt` などの既存日時を使う。移行した時刻は「変更した時刻」に使わない。人物のように日時を一切持たない旧記録は Unix epoch 0 を使う。
- 記録の JSON 内の `Date` は既存どおり Foundation の既定 Codable 形式（2001-01-01 基準の秒を Double）で保存される。台帳の `updated_at` / `deleted_at` は Unix epoch 秒なので混同しないこと。
- `deleted_at` は完全削除のときだけ設定する。ゴミ箱（`memoraTrash` / `memoraLifeLogTrash`）への移動は完全削除ではない。ゴミ箱の記録は台帳上 `deleted_at = NULL` のまま残り、復元すると表示順の manifest に戻る。ゴミ箱の内容そのものは端末内の復元用状態であり、この契約の同期対象に含めない。
- 同期クライアントは、ある記録が有効な manifest から消えただけでは削除と判断しない。`deleted_at` が入った台帳行だけを削除の確定として扱う。ゴミ箱移動のように manifest から消えても台帳が生存している記録は、他端末で勝手に削除しない。
- 完全削除された記録は、その行をアーカイブから消し、台帳に `deleted_at` と `updated_at`（削除時刻）を残す。会議をゴミ箱から完全削除したときは、その会議に付いていたタスク・ジャーナル記録も同じ台帳で完全削除になる。
- 完全削除のあと同じ ID の記録が戻った場合は、`deleted_at` を NULL に戻す。ゴミ箱からの復元・取り消しでは、これまでどおり `updated_at` をその操作時点に進める。
- バックアップからの復元と旧 `UserDefaults` データの取り込みでは、`updated_at` に復元・取り込み時刻を使わず、記録自身の既存日時（旧データ移行と同じ規則。会議は `updatedAt` → `createdAt` → `recordedAt`、人物のように日時を持たない記録は Unix epoch 0）を使う。会議も同じ規則で、復元前の保存済み一覧が空だった場合も含む。同じ ID の台帳行がすでにある場合は `deleted_at` を NULL に戻す。
- このバージョンでは台帳の墓標を自動的に消さない。同期側の保持期間が決まるまでは行を残す。

## 3. 記録の種類と同期対象

各記録は payload の JSON オブジェクト全体を同期する。主な内容は次のとおり。

| kind | 主な内容 | 備考 |
| --- | --- | --- |
| `meeting` | 会議・ノート、要約、文字起こし、タグ、フォルダ参照、音声・写真の相対ファイル名、プライバシー | `spaceID` / `additionalSpaceIDs` は `folder` の ID |
| `task` | タイトル、詳細、完了、期限、親子・担当者の関係、会議・文書への参照 | 人物参照は `person` の ID |
| `folder` | 名前、記号、色、親フォルダ、並び順、ピン・アーカイブ、作成・更新日時 | 削除しても中の記録は消さない |
| `person` | 名前、メモ、話題、プライバシー、インラインの顔写真 | 連絡先 ID は同期しない（§4） |
| `journal` | タイトル、本文、種類、日時、人物・会議参照、写真ファイル名 | 位置情報は同期しない（§4） |
| `source` | 資料の種類、題名、URL、相対ファイル参照、抽出結果、要約、プライバシー | ファイル本体は別転送 |
| `document` | 文書・スライド、本文、フォルダ参照、成果物の相対ファイル参照、履歴 | ファイル本体は別転送 |
| `folderChat` | フォルダ ID、題名、発言・回答、引用、更新日時 | フォルダ削除時は `projectID` が親または未所属へ移る |

この 8 種類以外の SQLite 文書（Ask AI の履歴・記憶、検索索引、知識レイヤー、下書き、録音復旧ドラフト、ゴミ箱、バックアップ設定など）と `UserDefaults` の設定は、この v1 同期契約の対象外とする。必要になった時点で別の契約を追加する。

## 4. 端末の外へ出さない項目・端末ごとに値が違う項目

次の項目は端末固有、または端末外へ出さない。同期 payload から除外するか、受信側で無視してローカルの値を保つ。送信側も空または未設定として扱う。

| 記録 | 項目 | 扱い |
| --- | --- | --- |
| `meeting` | `calendarEventID` | EventKit の予定 ID。端末ごとに違うため同期しない。受信側の既存値を上書きしない |
| `meeting` | `calendarSeriesID` | EventKit の繰り返しシリーズ ID。端末ごとに違うため同期しない |
| `meeting` | `audioURL`（内部の `rawAudioReference`）が絶対パス・旧形式のパスの場合 | 端末固有の場所なので同期しない。管理フォルダ内の単純な相対ファイル名だけを §5 に従って同期する |
| `meeting` | `photoData`（旧レコードのインライン写真） | 移行用の旧形式。同期前にファイル名へ移行し、同期 payload には旧インラインバイトを入れない |
| `person` | `contactIdentifier` | Contacts の連絡先 ID。端末ごとに違うため同期しない。人物の同一性は UUID（または利用者が確認した統合）で判断する |
| `journal` | `latitude` / `longitude` | 位置情報。端末の外へ出さない。同期 payload に含めない |
| `journal` | `locationName` | 位置情報の地名・滞在場所。端末の外へ出さない。同期 payload に含めない |
| `journal` | 旧 `photoData`（インライン写真） | 移行用の旧形式。同期 payload に含めない |
| 全記録 | 健康データ | HealthKit の読取は画面の一時表示だけで、記録・SQLite・台帳・アーカイブ・バックアップ・同期のどこにも保存しない。同期対象外 |
| 全記録・Keychain | API キー、トークン、OAuth 認証情報、Bridge の端末トークン、MCP 認証情報 | Keychain にのみ保存し、記録・台帳・アーカイブ・バックアップ・同期に含めない。同期対象外 |

補足: `Person.memo` は本人だけの記録内容として人物レコードに含まれるが、AI や外部共有へは送らない。`Person.photoData` はファイル名ではなく人物レコード内のインライン JPEG で、表示できない端末は消さずに保持する。健康データと API キーは「同期しない」だけでなく、記録ストアにも入れない。

## 5. 音声・写真・ファイル名の扱い

- 音声・写真・資料・成果物の本体は SQLite の行 JSON に埋め込まない。ファイル名（相対名）だけを記録に持ち、ファイル本体は別に転送する。
- 音声・写真の管理フォルダは iOS の `Documents/Recordings` とその配下の写真フォルダ。記録が持つのは、この管理フォルダ内の単純なファイル名（パス区切りや `..` を含まない名前）だけ。同期クライアントはファイル名を絶対パスに変換して保存・同期しない。
- 主なフィールド:
  - `meeting.audioURL`: 管理フォルダ内の相対音声ファイル名（Codable 上はこのキー名だが、値はファイル名）。
  - `meeting.originalAudioFileNames`: 分割前・元音声の相対ファイル名の配列。
  - `meeting.recordingAudioManifest.parts[].fileName`: 録音パーツの相対ファイル名。
  - `meeting.photoFileNames`: 管理写真フォルダ内の相対ファイル名の配列。
  - `journal.photoFileName`: 管理写真フォルダ内の相対ファイル名。
  - `source` の `localFileReference` / `thumbnailReference` / `extractedTextReference` / `captionFileReference` / `revisions[]` のファイル参照、`document` の `artifactFileReference` / `artifactHistory[].fileReference` も同じく管理フォルダ内の相対ファイル名。
- 同期時は記録のファイル名をそのまま保ち、同じ相対名でファイル本体を送る。受信側は名前を勝手にリネームしない。名前が同じでも内容が違う場合の解決は同期エンジンの責務とし、記録の名前を上書きしない。
- ファイルがまだ届いていない・削除された場合も、記録のファイル名参照は消さない。画面では未取得として扱い、別のファイル名や空データで置き換えない。
- 旧形式の絶対パスや `photoData` のインラインバイトは端末内の移行処理で相対名に直してから同期する。Mac/Watch も絶対パスを保存・送信しない。

## 6. 読み書きの規則（同期クライアント向け）

1. 読むときは manifest の `ids` 順に行を読み、行キー・digest・payload の `id` を確認する。manifest がない・行が欠ける・digest が合わないアーカイブは空として扱わず、読み込み失敗として保護する。
2. 書くときは変更した記録の行だけを書き、表示順が変わった時だけ manifest を書く。全件を 1 つの JSON 配列に戻して保存しない。
3. 複数の種類を同時に変える操作（フォルダ削除、ゴミ箱、復元など）は、行・manifest・台帳を同じトランザクションで確定し、全部成功か全部取り消しにする。
4. 旧形式のコレクションキーは移行元としてのみ読み、移行後は `legacyKey` を参照用に残す。旧キーを正本として書き続けない。
5. 削除は台帳の `deleted_at` で判断し、manifest から消えただけの記録（ゴミ箱移動など）を完全削除として扱わない。
6. バックアップ形式はこの契約と別に維持する。既存のバックアップパッケージは全件配列を持ち、復元時に iOS 側で 1 件ごとのアーカイブへ展開する。バックアップの互換性を壊す変更はこの契約の変更とは別に扱う。

## 7. iCloud 同期の暗号化方針（未実装の決定）

この節は今後の iCloud 同期実装に対する決定であり、現時点では同期エンジン自体を実装していない。文書だけの記録として残す。

- **決定**: iCloud 同期は Apple の暗号化を使う。Memora 独自の暗号鍵を重ねない。Memora のサーバーに記録を置かない。
- **記録の内容は最初の版から暗号化する**: 題名、本文、要約、文字起こし、人名、タスクなど記録の内容は、最初の版から `CKRecord` の `encryptedValues` に入れる。既存の暗号化していない項目は、後から暗号化に変えることができないため、平文の項目として作り始めない。音声を同期する時は `CKAsset` を使う。
- **暗号化されない部分に内容を入れない**: 暗号化した項目は索引や検索条件に使えず、`CKRecord.Reference` も暗号化できない。レコード ID、種類、参照など暗号化されない部分に記録の内容（題名、本文、人名など）を入れない。
- **Apple の鍵の扱い**: 通常の設定では Apple も鍵を持つ。Apple にも読めなくなるのは、利用者が「高度なデータ保護」をオンにした時だけである。画面や説明で「常に Apple にも読めない」と書かない。
- **iCloud キーチェーンのリセット**: 利用者の iCloud キーチェーンがリセットされると、暗号化したデータを読めなくなる。その時は端末に残る記録から送り直す必要がある。
- **未対応（今回直さない）**: 現在の `CloudSharingService` は通常の項目 `payload` に本文を入れている。iCloud の権限を有効にする前に、この項目を暗号化された項目へ移す必要がある。今回は変更しない。
- **根拠**: [Encrypting user data](https://developer.apple.com/documentation/cloudkit/encrypting-user-data)、[Advanced Data Protection](https://support.apple.com/en-us/102651)

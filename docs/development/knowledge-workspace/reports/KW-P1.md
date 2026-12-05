# URLカード（KW-P1）

- Status: PASS（専用E2E）
- Summary: ページ／ノートのMarkdownで、段落全体が1つのhttp(s) URL、自動リンク、または1つのMarkdownリンクだけのとき、既存の `WebSourceFetcher` から公開ページのタイトルと最初の本文行を取得してリンクカードを表示する。http・ローカル・取得不能なURLはドメインとURLの簡易行に戻す。保存するMarkdownは変更しない。
- Changed Files: `App/MarkdownURLCard.swift`（新規）、`App/MarkdownBlockView.swift`、`App/EditableMarkdownDocument.swift`
- Tests: 統合iOSビルド成功。専用E2E `tests/knowledge-page-url-card.e2e.ts` で、URLだけのページを新規作成し、保存ボタンなしの自動保存、完了、成果物一覧への反映、開き直し後の取得済みカード表示を確認。URL判定、2件の同時取得、100件のメモリキャッシュ、表示消滅時のキャンセルをコードレビューで確認。
- Risks: 表示中のページを自動取得するため、オフラインや遅いページでは簡易行またはプレースホルダーになる。要約・AI回答ではカードを出さないよう `rendersURLCards` で限定した。取得失敗時の簡易行、Dynamic Type、ダークモードは未検証。
- Next Action: シミュレーターまたは実機で、公開URLのカード、取得失敗時の簡易行、通常文にURLを含む段落が変わらないことを確認する。
- Report Path: `docs/development/knowledge-workspace/reports/KW-P1.md`

# 要約の絵 35枚の下側（目視確認用）

`tests/share-person-baseline-captures.e2e.ts` の `picture captures` で、4つの一覧ページ（changes / numbers / people / lists）を下へスクロールしながら撮った確認画像です。基準画像（`tools/checks/fixtures/visual-baselines/`）ではなく、35枚の絵の下側に切れ・重なり・読めない文字がないかを見るための記録です。

- `review-summary-views-changes-{2,3,4}.png` — 変わったこと8枚
- `review-summary-views-numbers-{2,3,4}.png` — 数と日8枚
- `review-summary-views-people-2`〜`4.png` — 人の役割・分担など5枚
- `review-summary-views-lists-2`〜`4.png` — 比べる・並べるなど14枚

各ページは白いページの上とフォルダ色の面の上で同じ絵を描き、35枚すべてを両方の下側まで確認した。最終確認では切れ・重なりは見つからず、修正はなかった（文字は端末の文字サイズに従い、最大文字では絵の代わりに文を折り返す既存の分岐を使う）。

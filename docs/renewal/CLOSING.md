# まとめの手順

前の番号が合格してから次へ。結果は各行の末尾に短く書く。

0. **土台の直し**: zip の `shared_fix.patch` を `git apply --index` で `main` に入れ、Debug で組み立てる。録音中に空の画面の絵が止まること、記録からホームへ戻っても上のアイコンが勝手に動かないこと、起動直後に下のメニューが引っかからないことを確かめる。
1. **取り込む**: 取り込む前に各ブランチの先頭が次の番号か確かめ、違えば止めて知らせる。`renewal/minutes-settings`（`4fb9c4f1`）→ `renewal/ask-library`（`b47a290e`）→ `renewal/journal-home`（`3280add6`）の順で、1つずつ `check_owner.py --lane <名前> --base <土台の記録>`、Debug の組み立て、持ち受けの画面を1つ開いて確かめ、記録する。まとめて取り込まない。受け持ちの外の変更があれば、その部分だけ取り込まず要望として扱う。
2. **見直しの残り**: 3つとも取り込んだら zip の `after_merge_fix.patch` を `git apply --index` で入れ、Debug で組み立てて記録する。組み立てで止まったら、書いてある動きのまま、その行だけ直す。
3. **要望を直す**: `requests/*.md` の「共通への要望」と共通で直すと決めたことを、同じものは1つにして `shared` で直す。`WhatsNewSheet` を `ContentView` から1回だけ出す所もここ。
4. **つなぎ目**: ホームの夜のカード → ふりかえり、記録 → ジャーナル、チャット → ワーク、検索 → 記録、設定 › ヘルプ → 新しくなったこと。行きと戻りを確かめる。
5. **テストを合わせる**: `requests` の「直しが要るテスト」を直す。画面が変わったための直しだけ。合格させるために、確かめる中身を減らさない。
6. **仕上げの検査**: `python3 -B tools/checks/test_brand_renewal.py --strict`、`test_brand_addition.py --strict`、`test_brand_moments.py --strict`、`test_brand_motion.py --strict`、`test_brand_screens.py --strict`、`test_words.py`、`test_liquid_glass.py`、`run-native-polish-checks.sh`。
7. **全部の検査は1回だけ**: `python3 tools/checks/run-qa-mode.py --mode full`。落ちた所だけ直し、その所だけもう一度。見た目の見本（baseline）の更新は、画像を見て正しいと確かめたあとに1回。
8. **重さ**: 起動、ホームのスクロール、1時間の文字起こし、録音中の電池。動く絵は1画面に1つ、録音中と低電力モードで止まること。
9. **実機で見る**: ガラス、震え、声の線、Face ID、マイク。できない時は `Device Pending` と書く。
10. **片付け**: `docs/renewal/` を消し、`AGENTS.md` の「Parallel lanes」の段落を消す。`docs/DESIGN_CONSISTENCY.md` の「一新で足す画面」の行に結果を書く。`main` を push する。3つの作業場所は push が終わるまで消さない。

# まとめの手順

前の番号が合格してから次へ。結果は各行の末尾に短く書く。

1. **取り込む**: 受け持ちごとに、`check_owner.py --lane <名前> --base <土台の記録>` を確かめてから `main` に取り込む。順番は `minutes` → `ask` → `journal` → `home` → `library` → `settings`。1つ取り込むごとに `bitrig build`（Debug）と、その受け持ちの画面を1つ開いて確かめ、記録する。受け持ちの外の変更があれば、その部分だけ取り込まず、要望として扱う。
2. **要望を直す**: `requests/*.md` の「共通への要望」を集め、同じものは1つにして `shared` を直す。`WhatsNewSheet` を `ContentView` から1回だけ出す所もここ。
3. **つなぎ目**: ホームの夜のカード → ふりかえり、記録 → ジャーナル、チャット → ワーク、検索 → 記録、設定 › ヘルプ → 新しくなったこと。行きと戻りを確かめる。
4. **テストを合わせる**: `requests` の「直しが要るテスト」を直す。画面が変わったための直しだけ。合格させるために、確かめる中身を減らさない。
5. **仕上げの検査**: `python3 -B tools/checks/test_brand_renewal.py --strict`、`test_brand_addition.py --strict`、`test_brand_moments.py --strict`、`test_brand_motion.py --strict`、`test_brand_screens.py --strict`、`test_words.py`、`test_liquid_glass.py`、`run-native-polish-checks.sh`。
6. **全部の検査は1回だけ**: `python3 tools/checks/run-qa-mode.py --mode full`。落ちた所だけ直し、その所だけもう一度。見た目の見本（baseline）の更新は、画像を見て正しいと確かめたあとに1回。
7. **重さ**: 起動、ホームのスクロール、1時間の文字起こし、録音中の電池。動く絵は1画面に1つ、録音中と低電力モードで止まること。
8. **実機で見る**: ガラス、震え、声の線、Face ID、マイク。できない時は `Device Pending` と書く。
9. **片付け**: `docs/renewal/` を消し、`AGENTS.md` の「Parallel lanes」の段落を消す。`docs/DESIGN_CONSISTENCY.md` の「一新で足す画面」の行に結果を書く。`main` を push する。

#!/usr/bin/env python3
"""受け持ちの外のファイルをさわっていないかを見る。

  python3 -B docs/renewal/check_owner.py --lane ask             作業中と、手元の記録（main から分かれた所から）を見る
  python3 -B docs/renewal/check_owner.py --lane ask --base <commit>
"""
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)


def main(argv):
    owners = json.loads((pathlib.Path(__file__).with_name("owners.json")).read_text())["owns"]
    lanes = [name for name in owners if name != "shared"]
    if "--lane" not in argv or argv[argv.index("--lane") + 1] not in lanes:
        print("受け持ち名を付けてください: " + " / ".join(lanes))
        return 2
    lane = argv[argv.index("--lane") + 1]
    if "--base" in argv:
        base = argv[argv.index("--base") + 1]
    else:
        found = next((r for r in ("main", "origin/main", "github/main") if git("rev-parse", "--verify", "-q", r).returncode == 0), None)
        base = git("merge-base", "HEAD", found).stdout.strip() if found else ""
    if not base:
        print("main が見つかりません。--base に土台の記録を渡してください")
        return 2
    changed = set(git("diff", "--name-only", base).stdout.splitlines())
    changed |= set(git("ls-files", "--others", "--exclude-standard").stdout.splitlines())
    owner = {path: name for name, paths in owners.items() for path in paths}
    allowed = {f"docs/renewal/requests/{lane}.md", f"docs/renewal/lanes/{lane}.md"}
    outside = []
    for path in sorted(changed):
        if path in allowed or owner.get(path) == lane:
            continue
        is_new = git("cat-file", "-e", f"{base}:{path}").returncode != 0
        if is_new and path.startswith("App/") and path.endswith(".swift") and path not in owner:
            continue
        outside.append((path, owner.get(path, "受け持ちなし")))
    for path, name in outside:
        print(f"NG {path}（{name}）")
    print(f"{'NG' if outside else 'OK'} 変えたファイル {len(changed)}件、受け持ちの外 {len(outside)}件")
    return 1 if outside else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

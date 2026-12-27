#!/usr/bin/env python3
"""Liquid Glass を減らさないための検査。

操作の層（上のボタン、下のタブ、入力欄、浮いているボタン、再生の棒、取り消しの表示など）は
ガラスのまま残す。読む面（一覧、本文、カード）はガラスにしない。

  python3 -B tools/checks/test_liquid_glass.py            ガラスの場所が減っていないか
  python3 -B tools/checks/test_liquid_glass.py --update   増えた分を基準に足す（減らすことはできない）
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASE = Path(__file__).with_name("liquid_glass_baseline.json")
SKIP = re.compile(r"(BrandLab|DesignGallery|StateGallery|Example|Reference/|MotionLab)")
GLASS = re.compile(r"\.memoraGlass\(|\.glassEffect\(|GlassEffectContainer|MemoraGlassContainer|ToolbarActionItem\(|ToolbarMenuActionItem|ToolbarMenuGlyph\(")
# ガラスを消してしまう書き方
BLOCKERS = {
    "UINavigationBarAppearance": "ナビゲーションの背景を上書きすると、上のガラスが効かなくなる",
    "UITabBarAppearance": "タブの背景を上書きすると、下のガラスが効かなくなる",
    "UIToolbarAppearance": "ツールバーの背景を上書きすると、ガラスが効かなくなる",
    "UIDesignRequiresCompatibility": "アプリ全体のLiquid Glassが切れる",
}


def sources():
    for path in sorted((ROOT / "App").rglob("*.swift")):
        rel = path.relative_to(ROOT).as_posix()
        if not SKIP.search(rel):
            yield rel, path.read_text(encoding="utf-8")


def main(argv):
    now, problems = {}, []
    for rel, source in sources():
        code = "\n".join("" if line.lstrip().startswith("//") else line for line in source.split("\n"))
        count = len(GLASS.findall(code))
        if count:
            now[rel] = count
        problems += [f"{rel}: {name}（{why}）" for name, why in BLOCKERS.items() if name in code]
    if "UIDesignRequiresCompatibility" in (ROOT / "Project.json").read_text():
        problems.append("Project.json: UIDesignRequiresCompatibility（アプリ全体のLiquid Glassが切れる）")
    base = json.loads(BASE.read_text()) if BASE.exists() else {}
    if not base or "--update" in argv:
        base = {rel: max(base.get(rel, 0), now.get(rel, 0)) for rel in sorted({*base, *now})}
        BASE.write_text(json.dumps(base, indent=2, ensure_ascii=False) + "\n")
    problems += [f"{rel}: ガラスが {count} → {now.get(rel, 0)} に減っている"
                 for rel, count in base.items() if now.get(rel, 0) < count]
    for line in problems:
        print("NG", line)
    print(f"{'NG' if problems else 'OK'} Liquid Glass {sum(now.values())}か所（基準 {sum(base.values())}か所）")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

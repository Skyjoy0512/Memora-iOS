"""残りの12画面の部品が、決めた場所で使われているかを見る。

  python3 -B tools/checks/test_brand_screens.py            残りを表示（途中でも通る）
  python3 -B tools/checks/test_brand_screens.py --strict   全部つながっていること
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
APP = ROOT / "App"
WIRED = [
    ("まとめ方の紙", r"MemoraTemplatePicker\(", "SummaryGenerationSheet.swift"),
    ("詳しさの切り替え", r"showsTrack: true", "SummaryGenerationSheet.swift"),
    ("テンプレートの紙", r"Memora(Drawn)?TemplateThumb\(", "SummaryTemplateDetailView.swift"),
    ("残りの日数", r"MemoraDaysRing\(", "RecentlyDeletedView.swift"),
    ("保存先の切り替え", r"showsTrack: true", "FolderPickerSheet.swift"),
]


def main() -> int:
    problems, waiting = [], []
    for name in ("MemoraTemplateThumb.swift", "MemoraDaysRing.swift"):
        if not (APP / name).exists():
            problems.append(f"部品がない: App/{name}")
    for name in ("auto", "detailedOverview", "meetingMinutes", "detailedMinutes", "actionPlan", "market"):
        for mode in ("light", "dark"):
            if not (APP / f"Assets.xcassets/TemplateThumbs/{name}.imageset/{name}-{mode}.svg").exists():
                problems.append(f"紙の絵がない: {name}-{mode}")
    template = APP / "SummaryTemplate.swift"
    if template.exists():
        for name in re.findall(r"^  case (\w+)$", template.read_text(), re.M):
            if not (APP / f"Assets.xcassets/TemplateThumbs/{name}.imageset").exists():
                problems.append(f"絵のないまとめ方: {name}")
    for label, pattern, home in WIRED:
        file = APP / home
        if not file.exists() or not re.search(pattern, file.read_text()):
            waiting.append(f"{label}: {home} でまだ使っていない")
    for line in problems:
        print("NG", line)
    for line in waiting:
        print("残", line)
    print(f"問題 {len(problems)}件、残り {len(waiting)}件")
    return 1 if problems or ("--strict" in sys.argv and waiting) else 0


if __name__ == "__main__":
    sys.exit(main())

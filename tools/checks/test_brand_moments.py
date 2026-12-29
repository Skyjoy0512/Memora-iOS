"""体験を足した部品が、決めた場所で決めた回数だけ動くかを見る。

  python3 -B tools/checks/test_brand_moments.py            残りを表示（途中でも通る）
  python3 -B tools/checks/test_brand_moments.py --strict   全部つながっていること（完了の条件）
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
APP = ROOT / "App"
OWN = {"MemoraFace.swift", "MemoraFacePaths.swift", "MemoraFirstRunGuide.swift", "MemoraGatheringPoints.swift",
       "MemoraLivingIllustration.swift", "MemoraPenMoments.swift", "MemoraJarPaths.swift", "MemoraWorkMoments.swift", "MemoraTalkMap.swift",
       "MemoraOccupationIcon.swift"}
WIRED = [
    ("人物の顔", r"MemoraFaceView\(", "PersonAvatar.swift"),
    ("文字起こしの顔", r"MemoraFaceView\(", "TranscriptSegmentText.swift"),
    ("はじめてのホーム", r"MemoraFirstRunGuide\s*[({]", "HomeView.swift"),
    ("動く空の画面", r"MemoraLivingIllustration\(", "MemoraEmptyState.swift"),
    ("録音の始まり", r"\.memoraLineIn\(\)", None),
    ("録音の終わり", r"MemoraGatheringLine\(\)", None),
    ("題名の線", r"\.memoraSavedLine\(", "MeetingDetailView.swift"),
    ("引っぱるロゴ", r"MemoraPullMark\(", "ConversationPullToNewChat.swift"),
    ("取り消しの輪", r"MemoraUndoRing\(", "UndoToast.swift"),
    ("書き終わり", r"MemoraClosingMark\(", "AIResponseActionBar.swift"),
    ("動く設定の絵", r"MemoraLivingIllustration\(", "MemoraTonePanel.swift"),
    ("話した人の帯", r"MemoraTalkMap\(", "MeetingTranscriptContent.swift"),
    ("仕事の絵", r"MemoraOccupationIcon\(", "OccupationSelectionView.swift"),
    ("引用のマーカー", r"\.memoraMarked\(", "TranscriptSegmentText.swift"),
    ("話者を分ける", r"MemoraVoicesApart\(\)", "MeetingTranscriptContent.swift"),
    ("取り込み", r"MemoraPlaneProgress\(", "ImportProgressOverlay.swift"),
    ("PDFの書き出し", r"MemoraPageStack\(", "DocumentPDFExportProgressView.swift"),
    ("モデルの取得", r"MemoraJarProgress\(", "SpeakerIdentificationSettingsView.swift"),
    ("会話モデルの取得", r"MemoraJarProgress\(", "LocalVoiceModelSetupView.swift"),
    ("調べもの", r"MemoraDoneIcon\(", "AgentActivityView.swift"),
]

# 動かしっぱなしにしてよい絵。中身は App/Resources/Motion/memora-live.json にある。
LIVE = {"mark", "first-run", "done", "tab-house", "tab-folder", "tab-notebook", "tab-message-circle"}
WORK = {"office", "it", "beauty", "medical", "care", "construction", "manufacturing", "retail", "hospitality",
        "logistics", "education", "primary", "creative", "professional", "study", "life"}


def main() -> int:
    strict = "--strict" in sys.argv
    problems, waiting = [], []
    source = {p.name: p.read_text() for p in APP.glob("*.swift")}
    for name in sorted(OWN - source.keys()):
        problems.append(f"部品がない: App/{name}")
    for label, pattern, home in WIRED:
        used = [n for n, text in source.items() if n not in OWN and re.search(pattern, text)]
        if not used or (home and home not in used):
            waiting.append(f"{label}: {home or '使う画面'} でまだ使っていない")
    for name in OWN & source.keys():
        if "repeatForever" in source[name]:
            problems.append(f"{name}: くり返す動きは使わない")
    speaking = [n for n, text in source.items() if n not in OWN and "isSpeaking:" in text and "MemoraFaceView(" in text]
    if set(speaking) - {"TranscriptSegmentText.swift", "PersonFacePickerSheet.swift"}:
        problems.append(f"口が動くのは文字起こしの再生中と顔選択の反応だけ: {sorted(speaking)}")
    drawings = {}
    for part in ("memora-live", "memora-live-states", "memora-live-glyphs"):
        drawings.update(json.loads((APP / f"Resources/Motion/{part}.json").read_text()))
    stills = {p.name.removesuffix(".imageset") for p in (APP / "Assets.xcassets/Illustrations").glob("*.imageset")} - {"tasks-cup"}
    for name in sorted((LIVE | stills) - drawings.keys()):
        problems.append(f"動く絵のデータがない: {name}")
    folders = set(re.findall(r'= "(folder\.[a-z-]+)"', (APP / "FolderIcon.swift").read_text()))
    for name in sorted(folders - drawings.keys()):
        problems.append(f"図柄の動きがない: {name}")
    icons = APP / "Assets.xcassets/OccupationIcons"
    for name in sorted(WORK):
        if not (icons / f"{name}.imageset/{name}.svg").exists():
            problems.append(f"仕事の絵がない: {name}")
    catalog = next(iter(ROOT.glob("**/OccupationCatalog.json")), None)
    if catalog:
        kinds = {c["id"].split(".")[-1] for c in json.loads(catalog.read_text())["categories"]}
        for name in sorted(kinds - WORK):
            problems.append(f"絵のない分類: {name}")
    for line in problems:
        print("NG", line)
    for line in waiting:
        print("残", line)
    print(f"問題 {len(problems)}件、残り {len(waiting)}件")
    return 1 if problems or (strict and waiting) else 0


if __name__ == "__main__":
    sys.exit(main())

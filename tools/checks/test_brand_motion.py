"""画面を開いた時の動きと、さわった時の反応がつながっているかを見る。

  python3 -B tools/checks/test_brand_motion.py            残りを表示（途中でも通る）
  python3 -B tools/checks/test_brand_motion.py --strict   全部つながっていること
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
APP = ROOT / "App"
PARTS = ("MemoraEntrance", "MemoraTitleReveal", "MemoraDrawnTemplateThumb", "MemoraTouch", "MemoraFileIcon")
THUMBS = ("auto", "detailedOverview", "meetingMinutes", "detailedMinutes", "actionPlan", "market")
ENTRANCE, ENTER = r"\.memoraScreenEntrance\(\)", r"\.memoraEnter\(\)"
TITLE, DRAW, NOD = r"\.memoraTitleReveal\(\)", r"\.memoraDrawIn\(", r"\.memoraNod\(\)"
SCREENS = {
    "HomeView": (ENTRANCE, ENTER), "LibraryView": (ENTRANCE, ENTER), "SpaceDetailView": (ENTRANCE, ENTER),
    "MeetingDetailView": (ENTRANCE, ENTER, TITLE), "DocumentDetailView": (ENTRANCE, ENTER, TITLE),
    "ProjectSourceDetailView": (ENTRANCE, ENTER, TITLE), "SearchView": (ENTRANCE, ENTER),
    "TasksView": (ENTRANCE, ENTER), "AddTaskView": (ENTRANCE, ENTER), "FileSidebarView": (ENTRANCE, ENTER),
    "DocumentsView": (ENTRANCE, ENTER), "AllMeetingsView": (ENTRANCE, ENTER), "ToolsView": (ENTRANCE, ENTER),
    "CaptureMenuSheet": (ENTRANCE, ENTER), "CaptureSessionView": (ENTRANCE, ENTER),
    "RecordingMethodSheet": (ENTRANCE, ENTER, TITLE), "CalendarEventSheet": (ENTRANCE, ENTER, TITLE),
    "SummaryGenerationSheet": (ENTRANCE, ENTER), "SummaryTemplateDetailView": (ENTRANCE, ENTER, TITLE),
    "FolderCreationSheet": (ENTRANCE, ENTER), "FolderTonePicker": (DRAW,), "FolderPickerSheet": (ENTRANCE, ENTER),
    "PeopleManagerSheet": (ENTRANCE, ENTER, NOD), "PersonDetailView": (ENTRANCE, ENTER, TITLE, NOD),
    "AIHistoryView": (ENTRANCE, ENTER), "RecentlyDeletedView": (ENTRANCE, ENTER),
    "SettingsView": (ENTRANCE, ENTER), "ProfileEditorView": (ENTRANCE, ENTER, NOD),
    "OccupationSelectionView": (ENTRANCE, ENTER, DRAW), "AuthView": (ENTRANCE, ENTER),
    "CalendarConnectionSheet": (ENTRANCE, ENTER, TITLE), "OmiPairingView": (ENTRANCE, ENTER, TITLE),
    "BridgeSettingsView": (ENTRANCE, ENTER), "VoiceProfileView": (ENTRANCE, ENTER),
    "LockScreenView": (ENTRANCE, ENTER, TITLE), "MemoraEmptyState": (ENTER,), "MemoraTonePanel": (TITLE,),
}
USES = {
    "まとめ方の紙": r"MemoraDrawnTemplateThumb\(", "行の反応": r"MemoraRowButtonStyle\(\)", "送信": r"MemoraSendGlyph\(",
    "お気に入り": r"MemoraFavoriteMoment\(", "開く矢印": r"MemoraOpenArrow\(", "再生": r"MemoraPlayPauseIcon\(",
    "入力がたりない": r"\.memoraShake\(on:", "しぼり込み": r"\.memoraChipPop\(isOn:", "件数": r"\.memoraCount\(",
    "送った質問": r"\.memoraSentBubble\(isNew:", "ファイルの種類のアイコン": r"MemoraFileIcon\(",
}


def main() -> int:
    problems, waiting = [], []
    for name in PARTS:
        file = APP / f"{name}.swift"
        if not file.exists():
            problems.append(f"部品がない: App/{name}.swift")
        elif re.search(r"repeatForever|Task\.sleep", file.read_text()):
            problems.append(f"くり返しか待ち時間がある: App/{name}.swift")
    for name in THUMBS:
        for part in ("paper", "lines"):
            for mode in ("light", "dark"):
                if not (APP / f"Assets.xcassets/TemplateThumbs/Layers/{name}-{part}.imageset/{name}-{part}-{mode}.svg").exists():
                    problems.append(f"紙の絵がない: {name}-{part}-{mode}")
    for name, patterns in SCREENS.items():
        file = APP / f"{name}.swift"
        source = file.read_text() if file.exists() else ""
        missing = [re.sub(r"\\|\(.*", "", p) for p in patterns if not re.search(p, source)]
        if missing:
            waiting.append(f"{name}: {'、'.join(missing)}")
    others = "\n".join(f.read_text() for f in APP.glob("*.swift") if f.stem not in PARTS)
    waiting += [f"{label}: まだ使っていない" for label, pattern in USES.items() if not re.search(pattern, others)]
    if re.search(r"\.memoraScreenEntrance\(\)", others) and len(re.findall(TITLE, others)) > 40:
        problems.append("題名の動きが多すぎる。1画面に1つまで")
    for line in problems:
        print("NG", line)
    for line in waiting:
        print("残り", line)
    print(f"問題 {len(problems)}件、残り {len(waiting)}件")
    return 1 if problems or ("--strict" in sys.argv and waiting) else 0


if __name__ == "__main__":
    sys.exit(main())

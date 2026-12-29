#!/usr/bin/env python3
"""Memora の世界観・追加分の検査。test_brand_renewal.py が見ていない場所だけを見る。

  python3 -B tools/checks/test_brand_addition.py            残りの一覧（失敗にはしない）
  python3 -B tools/checks/test_brand_addition.py --strict   残り0件（完了の条件）
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "App/Assets.xcassets/Illustrations"
SKIP = re.compile(r"(BrandLab|DesignGallery|StateGallery|MotionLoadingGallery|Example|DebugUIPreview|"
                  r"OperationCheck|EvidenceCheck|SelfChecks|/Reference/|Diagnostics|PerformanceLog|MotionLab)")

# 文字だけの「ありません」。直前8行に isEmpty があるものを、空の表示とみなす
EMPTY = re.compile(r'\bText\(\s*(?:[\w.$]+\s*\?\s*)?"[^"\\]{0,60}?'
                   r"(?:(?<!で)はありません|がありません|がまだありません|いません|"
                   r'見つかりません(?:でした)?|覚えていません)[^"\\]{0,30}"')
# 空の表示ではないもの（ボタンが押せない理由の説明・接続結果の報告）
NOT_EMPTY = {"FolderPickerSheet.swift", "PersonEditSheet.swift", "MCPServerEditor.swift", "StorageUsageView.swift"}
# isEmpty が離れた場所にあるもの
ALSO_EMPTY = {"MeetingTranscriptContent.swift", "ProjectSourceMembershipSheet.swift"}

OLD = {
    "以前の飾り・部品が残っている": [
        ("App/CalendarConnectionSheet.swift", r"CalendarAmbientGradient"),
        ("App/AIAnswerShareCard.swift", r"LinearGradient"),
        ("App/MeetingSummaryPosterCanvas.swift", r"/ SUMMARY|\.monospaced\b"),
        ("App/TaskRow.swift", r"\.strikethrough\("),
        ("App/SharedRecordView.swift", r"\.strikethrough\("),
        ("App/AIResponseActionBar.swift", r"didCopy \? \.checkmark"),
        ("App/AIAnswerShareSheet.swift", r"didCopy \? \.checkmark"),
        ("App/AIResponseCodeBlock.swift", r"didCopy \? \.checkmark"),
        ("App/LockScreenView.swift", r"\.lockShieldFill"),
        ("App/CallVerifiedView.swift", r"\.checkmarkSealFill|\.green"),
    ],
}

NEEDED = [
    ("App/CalendarConnectionSheet.swift", r"illustration: \.link\b", "カレンダー連携の絵"),
    ("App/OmiPairingView.swift", r"illustration: \.device\b", "デバイスを探す絵"),
    ("App/OmiPairingView.swift", r"MemoraDoneFlower", "接続できた時の花丸"),
    ("App/BridgeSettingsView.swift", r"illustration: \.mac\b", "Macとつなぐ絵"),
    ("App/LockScreenView.swift", r"illustration: \.lock\b", "ロック画面の絵"),
    ("App/VoiceProfileView.swift", r"illustration: \.voice\b", "声の登録の絵"),
    ("App/LocalVoiceModelSetupView.swift", r"illustration: \.download\b", "モデル取得の絵（音声会話）"),
    ("App/SpeakerIdentificationSettingsView.swift", r"illustration: \.download\b", "モデル取得の絵（話者）"),
    ("App/AICreditsView.swift", r"illustration: \.ink\b", "AIクレジットの絵"),
    ("App/SettingsBackupView.swift", r"illustration: \.jar\b", "バックアップの絵"),
    ("App/TeamJoinSheet.swift", r"illustration: \.letter\b", "招待の絵"),
    ("App/ShareInboxView.swift", r"illustration: \.letter\b", "取り込みが空の絵"),
    ("App/AIMemoryView.swift", r"illustration: \.notebook\b", "AIの記憶の絵"),
    ("App/ExcludedPlacesView.swift", r"illustration: \.place\b", "場所の絵"),
    ("App/CallVerifiedView.swift", r"MemoraDoneFlower", "番号を確認できた時の花丸"),
    ("App/TaskRow.swift", r"MemoraCheckCircle", "タスクのチェック"),
    ("App/TaskRow.swift", r"\.memoraStruck\(", "タスクの消し線"),
    ("App/CaptureSessionView.swift", r"MemoraFlagMark", "重要マークの旗"),
    ("App/AIResponseActionBar.swift", r"MemoraDoneIcon", "コピーのチェック（回答）"),
    ("App/AIAnswerShareSheet.swift", r"MemoraDoneIcon", "コピーのチェック（共有カード）"),
    ("App/AIResponseCodeBlock.swift", r"MemoraDoneIcon", "コピーのチェック（コード）"),
    ("App/OmiPairingView.swift", r"illustration: \.omi\b", "Omiの絵"),
    ("App/OmiPairingView.swift", r"illustration: \.nearby\b", "近くの録音機の絵"),
    ("App/MeetingTranscriptContent.swift", r"illustration: \.tape\b", "文字起こしがない絵"),
    ("App/DocumentsView.swift", r"illustration: \.easel\b", "成果物がない絵"),
    ("App/MailDraftsView.swift", r"illustration: \.draft\b", "下書きがない絵"),
    ("App/FavoriteFoldersView.swift", r"illustration: \.star\b", "お気に入りがない絵"),
    ("App/AskAIWorkView.swift", r"illustration: \.shelf\b", "終わったワークがない絵"),
    ("App/ResearchWatchSettingsView.swift", r"illustration: \.telescope\b", "監視中のテーマがない絵"),
    ("App/CaptureSessionDetails.swift", r"illustration: \.flag\b", "重要マークがない絵"),
    ("App/ProjectPhotoViewer.swift", r"illustration: \.camera\b", "写真を出せない絵"),
    ("App/DialerView.swift", r"\.phone\b", "連絡先がない絵"),
    ("App/KnowledgeLedgerView.swift", r"\.stamp : \.signpost", "決まったこと・決まっていないことの絵"),
    ("App/GlossaryView.swift", r"illustration: \.glossary\b", "用語がない絵"),
    ("App/MemoraEmptyState.swift", r"MemoraLivingIllustration", "動く空の画面"),
    ("App/AIAnswerShareCard.swift", r"MemoraWordmark\(.*color: band\.text", "共有カードの色の面"),
    ("App/MeetingSummaryPosterCanvas.swift", r"\.background\(band\.surface\)", "ポスターの色の面"),
    ("App/DocumentPDFRenderer.swift", r"MemoraSignatureLine", "PDFの線"),
    ("App/ChatGPTLoopbackCallbackServer.swift", r"<svg", "サインイン後のページの絵"),
    ("bridge/src/server.js", r"<svg", "Bridgeのページの絵"),
]

DRAWINGS = ("link", "device", "mac", "lock", "voice", "download", "done", "ink", "jar",
            "letter", "notebook", "place", "gift", "tasks-cup",
            "gone", "easel", "draft", "star", "shelf", "telescope", "tape", "flag", "camera", "phone",
            "stamp", "signpost", "glossary", "omi", "nearby")

# 開いた先がなかった画面。検索の「見つからない」とは別の絵にする
GONE = ("MeetingDetailView", "DocumentDetailView", "SpaceDetailView", "TranscriptView", "PersonDetailView",
        "ProjectChatView", "ProjectPDFView", "ProjectSourceDetailView", "SourceMediaPlayerView", "SharedRecordView",
        "SharedProjectView", "SkillDetailView", "SummaryTemplateDetailView", "SummaryExtractionView",
        "KnowledgeItemDetailView", "LifeLogEntryDetailView", "WebResearchDetailView", "ResearchProgressView")


def text_of(rel):
    path = ROOT / rel
    return path.read_text(encoding="utf-8") if path.exists() else ""


def empties():
    out = []
    for path in sorted((ROOT / "App").rglob("*.swift")):
        rel = path.relative_to(ROOT).as_posix()
        if SKIP.search(rel) or path.name in NOT_EMPTY:
            continue
        source = path.read_text(encoding="utf-8")
        lines = source.split("\n")
        for match in EMPTY.finditer(source):
            line = source.count("\n", 0, match.start()) + 1
            near = "\n".join(lines[max(0, line - 9):line])
            if "isEmpty" in near or path.name in ALSO_EMPTY:
                out.append(f"{rel}:{line} {match.group()[:60]}")
    return out


def main(argv):
    strict = "--strict" in argv
    groups = {"文字だけの空の表示 → MemoraEmptyNote か MemoraEmptyState": empties()}
    for label, rows in OLD.items():
        groups[label] = [f"{rel}  {pattern}" for rel, pattern in rows if re.search(pattern, text_of(rel))]
    groups["まだ置いていない絵・動き・線"] = [f"{rel}  {label}" for rel, pattern, label in NEEDED
                                 if not re.search(pattern, text_of(rel))]
    groups["素材の欠け"] = [f"{name}-{mode}.svg" for name in DRAWINGS for mode in ("light", "dark")
                       if not (ASSETS / f"{name}.imageset/{name}-{mode}.svg").exists()]
    groups["開いた先がない画面の絵 → .gone"] = [f"App/{name}.swift" for name in GONE
                                    if not re.search(r"illustration: \.gone\b", text_of(f"App/{name}.swift"))]
    total = 0
    for label, items in groups.items():
        total += len(items)
        print(f"{'OK' if not items else ('NG' if strict else '残')} {len(items):3}件 {label}")
        for item in items:
            print(f"       {item}")
    print(f"合計 {total}件")
    return 1 if strict and total else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

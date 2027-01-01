#!/usr/bin/env python3
"""Memora の新しい世界観の検査。古い見た目が1つでも残っていれば、場所を出して落ちる。

色・余白・角丸・禁止語は test_design_consistency.py が見る。ここでは今回の一新に固有のものだけを見る。

  python3 -B tools/checks/test_brand_renewal.py            件数が基準より増えていないか
  python3 -B tools/checks/test_brand_renewal.py --update   減った分だけ基準を下げる（上げることはできない）
  python3 -B tools/checks/test_brand_renewal.py --strict   残り0件・素材の欠けなし（完了の条件）
  python3 -B tools/checks/test_brand_renewal.py --list R2  決まりごとの残りの場所
  python3 -B tools/checks/test_brand_renewal.py --screens  ファイルごとの残り（CSV）
"""
import csv
import hashlib
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASE = Path(__file__).with_name("brand_renewal_baseline.json")
SOURCES = ["App", "Shared", "Widget Extension", "Share Extension"]
ASSETS = ROOT / "App/Assets.xcassets"
# 開発時だけの見本・検証画面。利用者は開けない
SKIP = re.compile(r"(BrandLab|DesignGallery|StateGallery|MotionLoadingGallery|Example|DebugUIPreview|OperationCheck|EvidenceCheck|SelfChecks|/Reference/)")

RULES = {
    "R1": ("OSのアイコンを直接使っている → Image(icon:)",
           r"Image\(systemName:|systemImage:", ("AuthProviderButton.swift",)),  # Appleのサインイン用マークだけは規定どおり
    "R2": ("OSのスピナー・進捗 → MemoraSpinner / MemoraProgressLine / MemoraVoiceLine",
           r"\bProgressView\s*(?:\(|\{)", ()),
    "R3": ("絵のない空の画面 → MemoraEmptyState(illustration:)",
           r"\bContentUnavailableView\b|\bMemoraEmptyState\(\s*icon:", ()),
    "R4": ("見出しの文字を直接指定 → MemoraTypography",
           r"\.font\(\s*\.(?:largeTitle|title[23]?|headline)\b", ()),
    "R5": ("セリフ体が残っている", r"design:\s*\.serif|\.fontDesign\(\.serif\)", ()),
    "R6": ("以前の線のアイコン（LucideSwift）", r"import LucideSwift|\blucideName\b", ()),
    "R7": ("以前のロゴの形・寸法", r"rect\(0, 0, 50, 120\)|264\s*/\s*120|120\s*/\s*264|MemoraMonoIcon|MemoraMonoCover", ()),
    "R8": ("文字の上を光が流れる表示 → 文字は動かさず MemoraWritingMark を添える",
           r"\bShimmerText\(", ()),
    "R9": ("キラキラの絵文字・記号", r"[✨🪄🧠]", ()),
    "R10": ("12pt以下の文字 → metadata（13）",
            r"\.font\(\s*(?:\.caption2?\b|MemoraTypography\.caption\b)",
            ("HomeCalendarCards.swift", "AIAnswerShareCard.swift", "MeetingSummaryPosterCanvas.swift",
             "MeetingSummaryPosterGroupView.swift", "MeetingSummaryPosterSectionView.swift",
             "MeetingInfographicCanvas.swift", "MeetingInfographicPanelView.swift", "SlideView.swift",
             "SharedOwnerBadge.swift", "AutomaticLogTag.swift", "MemoraTypography.swift",
             "MemoraTodayWidget.swift", "MemoraProjectWidget.swift", "MemoraAskAIWidget.swift",
             "MemoraCaptureWidget.swift", "MemoraRecordingLiveActivity.swift", "MemoraRecordControl.swift",
             "MemoraWidgetInk.swift", "MemoraWidgetBrand.swift", "MemoraWidgetBundle.swift",
             # Journal: the time axis under a day's line and weekday names in the week band.
             "JournalRecapView.swift", "JournalDayStrip.swift", "JournalWeekView.swift",
             "JournalMonthView.swift",
             # Live transcript: the settled-line time stamp above each phrase.
             "RealtimeTranscriptView.swift")),
}

ILLUSTRATIONS = ("minutes", "search", "folder", "tasks", "people", "calendar", "sources",
                 "chat", "trash", "mic", "offline", "error", "tools")

# 一新前の素材。同じ中身が残っていたら差し替え漏れ
OLD = {
  "App/Assets.xcassets/AppIcon.appiconset/memora-appicon-light.png": "59dcb41c98676a12",
  "App/Assets.xcassets/AppIcon.appiconset/memora-appicon-dark.png": "56f4b132ad438ae6",
  "App/Assets.xcassets/MemoraWordmark.imageset/memora-wordmark.svg": "60fffae584840027",
  "Widget Extension/Assets.xcassets/MemoraWidgetSymbol.imageset/memora-widget-symbol.svg": "fc2b202f9caf6646",
  "App/Assets.xcassets/MemoraSymbol.imageset/memora-symbol-light.png": "9d652035aabd8669",
  "App/Assets.xcassets/MemoraSymbol.imageset/memora-symbol-dark.png": "50f542400969232b",
  "App/Assets.xcassets/MemoraCurrentAppIcon.imageset/memora-appicon-light.png": "59dcb41c98676a12",
  "App/Assets.xcassets/FolderIcons/folder.book-open.imageset/folder.book-open@3x.png": "1277ed947a1b09ea",
  "App/Assets.xcassets/FolderIcons/folder.briefcase.imageset/folder.briefcase@3x.png": "60b2cdfdb1384943",
  "App/Assets.xcassets/FolderIcons/folder.chart-column.imageset/folder.chart-column@3x.png": "c6a05d51365c02a1",
  "App/Assets.xcassets/FolderIcons/folder.coffee.imageset/folder.coffee@3x.png": "c71017f4295460cc",
  "App/Assets.xcassets/FolderIcons/folder.flask-conical.imageset/folder.flask-conical@3x.png": "23a163030b44e998",
  "App/Assets.xcassets/FolderIcons/folder.folder.imageset/folder.folder@3x.png": "045f1d160d27e87f",
  "App/Assets.xcassets/FolderIcons/folder.globe.imageset/folder.globe@3x.png": "44d38f68e7e65f08",
  "App/Assets.xcassets/FolderIcons/folder.graduation-cap.imageset/folder.graduation-cap@3x.png": "fb0f9b0ad7f3c5db",
  "App/Assets.xcassets/FolderIcons/folder.handshake.imageset/folder.handshake@3x.png": "e77177053578f47f",
  "App/Assets.xcassets/FolderIcons/folder.heart.imageset/folder.heart@3x.png": "b65b9b765df6ebab",
  "App/Assets.xcassets/FolderIcons/folder.lightbulb.imageset/folder.lightbulb@3x.png": "73d72aca52271168",
  "App/Assets.xcassets/FolderIcons/folder.map-pin.imageset/folder.map-pin@3x.png": "888d880e605fde01",
  "App/Assets.xcassets/FolderIcons/folder.megaphone.imageset/folder.megaphone@3x.png": "8eb04d4614b390be",
  "App/Assets.xcassets/FolderIcons/folder.palette.imageset/folder.palette@3x.png": "e553b22204ade135",
  "App/Assets.xcassets/FolderIcons/folder.rocket.imageset/folder.rocket@3x.png": "7a8f3b5040328ba4",
  "App/Assets.xcassets/FolderIcons/folder.scale.imageset/folder.scale@3x.png": "3b271f117a692da2",
  "App/Assets.xcassets/FolderIcons/folder.smartphone.imageset/folder.smartphone@3x.png": "c9c42ea58b31a09d",
  "App/Assets.xcassets/FolderIcons/folder.wrench.imageset/folder.wrench@3x.png": "86e8e5e59bdc8fa4"
}


def files():
    for folder in SOURCES:
        for path in sorted((ROOT / folder).rglob("*.swift")):
            if not SKIP.search(path.relative_to(ROOT).as_posix()):
                yield path


def scan():
    hits = {key: [] for key in RULES}
    for path in files():
        rel = path.relative_to(ROOT).as_posix()
        text = re.sub(r"/\*.*?\*/", lambda m: "\n" * m.group().count("\n"),
                      path.read_text(encoding="utf-8"), flags=re.S)
        code = "\n".join("" if line.lstrip().startswith("//") else line for line in text.split("\n"))
        for key, (_, pattern, allowed) in RULES.items():
            if path.name in allowed:
                continue
            for match in re.finditer(pattern, code):
                hits[key].append((rel, code.count("\n", 0, match.start()) + 1))
    return hits


def missing():
    """素材とつなぎ込みの欠け。"""
    out = []
    icon = (ROOT / "Shared/MemoraIcon.swift").read_text()
    cases = re.findall(r"^\s*case (\w+) = ", icon, flags=re.M)
    glyph_map = ROOT / "Shared/MemoraIcon+Glyph.swift"
    table = ROOT / "Shared/MemoraHandGlyphs.swift"
    if glyph_map.exists() and table.exists():
        mapped = dict(re.findall(r'case \.(\w+): "([^"]+)"', glyph_map.read_text()))
        drawn = set(re.findall(r"^([a-z0-9-]+)\|M", table.read_text(), flags=re.M))
        out += [f"アイコン {c} に絵がない" for c in cases if mapped.get(c) not in drawn]
    else:
        out.append("Shared/MemoraIcon+Glyph.swift と MemoraHandGlyphs.swift が入っていない")
    if (ROOT / "Shared/MemoraIcon+Lucide.swift").exists():
        out.append("Shared/MemoraIcon+Lucide.swift を消していない")
    for name in ILLUSTRATIONS:
        for mode in ("light", "dark"):
            if not (ASSETS / f"Illustrations/{name}.imageset/{name}-{mode}.svg").exists():
                out.append(f"絵 {name}（{mode}）がない")
    for name in ("transcribing", "summarizing"):
        path = ROOT / f"App/Resources/Motion/motion-{name}.json"
        try:
            clip = json.loads(path.read_text())
            top = max(int(layer[0]) for frame in clip["frames"] for layer in frame)
            if top >= len(clip["paths"]):
                out.append(f"動き {name} のデータが壊れている")
        except (OSError, ValueError, KeyError):
            out.append(f"動き {name} が読めない")
    project = json.loads((ROOT / "Project.json").read_text())
    for target in ("Memora", "Memora Widget Extension"):
        if "UIAppFonts" in project["targets"][target].get("info", {}).get("properties", {}):
            out.append(f"Project.json の {target} に UIAppFonts が残っている（書体は iPhone標準だけ）")
    for target, spec in project["targets"].items():
        for source in spec.get("sources", []):
            path = source["path"] if isinstance(source, dict) else source
            if not (ROOT / path).exists():
                out.append(f"Project.json の {target} が無い場所を参照している: {path}")
    if "LucideSwift" in project.get("packages", {}):
        out.append("Project.json に LucideSwift が残っている")
    for path in files():
        source = path.read_text(encoding="utf-8")
        if re.search(r"\.custom\(\s*\"|KiwiMaru|ZenKaku", source):
            out.append(f"iPhone標準でない書体: {path.relative_to(ROOT)}")
    for path in ROOT.rglob("*.[to]tf"):
        if ".git" not in path.parts and "node_modules" not in path.parts and path.is_relative_to(ROOT / "Shared"):
            out.append(f"書体ファイルが残っている: {path.relative_to(ROOT)}")
    for rel, digest in OLD.items():
        path = ROOT / rel
        if path.exists() and hashlib.sha256(path.read_bytes()).hexdigest()[:16] == digest:
            out.append(f"以前の素材のまま: {rel}")
    for scale in (1, 2, 3):
        suffix = "" if scale == 1 else f"@{scale}x"
        for mode in ("light", "dark"):
            path = ASSETS / f"MemoraSymbol.imageset/memora-symbol-{mode}{suffix}.png"
            if not path.exists() or struct.unpack(">II", path.read_bytes()[16:24]) != (184 * scale, 89 * scale):
                out.append(f"起動画面のロゴの大きさが違う: {path.name}")
    return out


def unlisted():
    """画面一覧（docs/DESIGN_CONSISTENCY.md）に載っていない画面。"""
    listing = (ROOT / "docs/DESIGN_CONSISTENCY.md").read_text()
    out = []
    for path in files():
        source = path.read_text(encoding="utf-8")
        opens = re.search(r"\.navigationTitle\(|\.memoraSheet\(|\.fullScreenCover\(", source)
        logical = path.stem.split("+", 1)[0] + ".swift" if "+" in path.stem else path.name
        if opens and logical not in listing and path.name not in listing:
            titles = re.findall(r'\.navigationTitle\(\s*"([^"\\]+)"', source)
            if not titles or any(title not in listing for title in titles):
                out.append(path.relative_to(ROOT).as_posix())
    return out


def main(argv):
    hits = scan()
    now = {key: len(value) for key, value in hits.items()}
    if "--list" in argv:
        for rel, line in hits[argv[argv.index("--list") + 1]]:
            print(f"{rel}:{line}")
        return 0
    if "--screens" in argv:
        writer = csv.writer(sys.stdout)
        writer.writerow(["file", *RULES, "total"])
        per = {}
        for key, value in hits.items():
            for rel, _ in value:
                per.setdefault(rel, dict.fromkeys(RULES, 0))[key] += 1
        for rel, counts in sorted(per.items(), key=lambda item: (-sum(item[1].values()), item[0])):
            writer.writerow([rel, *counts.values(), sum(counts.values())])
        return 0
    strict = "--strict" in argv
    base = json.loads(BASE.read_text()) if BASE.exists() else None
    if base is None or "--update" in argv:
        base = {key: min(now[key], (base or now).get(key, now[key])) for key in RULES}
        BASE.write_text(json.dumps(base, indent=2) + "\n")
    failed = False
    for key, (label, _, _) in RULES.items():
        limit = 0 if strict else base.get(key, 0)
        good = now[key] <= limit
        failed |= not good
        print(f"{'OK' if good else 'NG'} {key} {now[key]:4}件（上限{limit}） {label}")
        if not good:
            for rel, line in hits[key][:10]:
                print(f"       {rel}:{line}")
    for label, items in (("素材・つなぎ込みの欠け", missing()), ("画面一覧に載っていない画面", unlisted())):
        good = not items
        failed |= strict and not good
        print(f"{'OK' if good else ('NG' if strict else '残')} {len(items):4}件 {label}")
        for item in items[:40 if strict else 6]:
            print(f"       {item}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

#!/usr/bin/env python3
"""Deterministic checks for the native-polish gate.

The checks are deliberately conservative: a clear violation is a blocker, a
judgment call is a warning, and an approved artwork/debug exception is named
in the source of truth rather than silently skipped.
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"
DETECTOR = ROOT / ".agents/skills/unslop-anything/scripts/detect.js"
DESLOP = ROOT / ".agents/skills/deslop-ja/scripts/check.py"
FIXTURE = ROOT / "tools/checks/fixtures/japanese-generation-evaluation.json"

ARTWORK = {
    "AIAnswerShareCard.swift",
    "AttachmentSelfChecks.swift",
    "BrandLabTypeSection.swift",
    "MeetingInfographicCanvas.swift",
    "MeetingInfographicPanelView.swift",
    "MeetingSummaryPosterCanvas.swift",
    "MeetingSummaryPosterGroupView.swift",
    "MeetingSummaryPosterSectionView.swift",
    "PersonAvatar.swift",
    "RecordingElapsedLabel.swift",
    "SlideView.swift",
    "StickerInputField.swift",
    "Reference/TabsBar.swift",
    "MemoraTypography.swift",
    "DocumentPDF.swift",
    # Share PDF/PNG exports keep the paper's fixed type size; the app around
    # them still follows Dynamic Type.
    "NoteShareRenderer.swift",
}

FULL_BLEED = {
    "AuthView.swift",
    "BridgeSettingsView.swift",
    "CameraCaptureView.swift",
    "MailDraftSheet.swift",
    "RecordDiscardAlert.swift",
    "Reference/Tabs.swift",
}

MODAL_BACK = {"LegalDocumentView.swift", "OmiPairingView.swift"}

COPY_SKIP = (
    "ExampleView.swift",
    "SelfChecks.swift",
    "BrandLab",
    "CheckView.swift",
    "LegalDocumentView.swift",
)

COPY_UI = [
    re.compile(r'Text\("((?:[^"\\]|\\.)*)"\)'),
    re.compile(r'Button\("((?:[^"\\]|\\.)*)"'),
    re.compile(r'Label\("((?:[^"\\]|\\.)*)"'),
    re.compile(r'\.navigationTitle\("((?:[^"\\]|\\.)*)"\)'),
    re.compile(r'LabeledContent\("((?:[^"\\]|\\.)*)"'),
    re.compile(r'Toggle\("((?:[^"\\]|\\.)*)"'),
    re.compile(r'Picker\("((?:[^"\\]|\\.)*)"'),
    re.compile(r'\.alert\("((?:[^"\\]|\\.)*)"'),
    re.compile(r'\.confirmationDialog\("((?:[^"\\]|\\.)*)"'),
    re.compile(r'SettingsLabel\("((?:[^"\\]|\\.)*)"'),
    re.compile(r'SettingsValue\(title: "((?:[^"\\]|\\.)*)"'),
    re.compile(r'ToolbarIconButton\("((?:[^"\\]|\\.)*)"'),
]

HARD_COPY = {
    "多角的": "定型の議論文句",
    "包括的": "意味の広い定型句",
    "シームレス": "意味のない接続表現",
    "本質的": "根拠のない強調",
    "不可欠": "根拠のない強調",
    "円滑": "中身のない進行表現",
    "関係者間の連携": "中身のない進行表現",
    "総合的に判断": "判断を曖昧にする表現",
    "今後の展望": "定型の結び",
    "以上を踏まえ": "定型の前置き",
    "浮き彫り": "AI 特有の比喩",
    "と言えるでしょう": "断定を避ける定型句",
    "圧倒的": "根拠のないマーケティング表現",
    "革新的": "根拠のないマーケティング表現",
    "次世代": "根拠のないマーケティング表現",
    "たった一つ": "根拠のないマーケティング表現",
    "完了するとここに表示されます": "汎用の進捗説明",
    "この候補を却下する": "冗長なボタン",
    "内容を修正する": "冗長なボタン",
}

SOFT_COPY = {
    "知識": "抽象的な見出し。内容を名指しできるか確認する",
    "することができます": "外枠の冗長表現",
    "を行う": "冗長な動作表現",
    "を実行します": "冗長な動作表現",
    "押下": "開発者向けの操作語",
}

ARTWORK_HINT = re.compile(
    r"(Canvas|Poster|Infographic|ShareCard|Slide|Sticker|BrandLab|Avatar|Elapsed)"
)


def rel(path: Path) -> str:
    return str(path.relative_to(ROOT))


def app_swift_files() -> list[Path]:
    return sorted(APP.rglob("*.swift"))


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace")


def detector_findings() -> list[dict]:
    if not DETECTOR.exists() or shutil.which("node") is None:
        raise SystemExit("unslop detector or node is unavailable")
    result = subprocess.run(
        ["node", str(DETECTOR), "App", "--json", "--platform", "mobile"],
        cwd=ROOT, text=True, capture_output=True, check=False,
    )
    if result.returncode not in (0, 2):
        raise SystemExit(result.stderr or "unslop detector failed")
    try:
        return json.loads(result.stdout)["findings"]
    except (json.JSONDecodeError, KeyError) as error:
        raise SystemExit(f"unslop detector returned invalid JSON: {error}")


def scaled_variables(source: str) -> set[str]:
    return set(re.findall(r"@ScaledMetric[^\n]*?var\s+(\w+)", source))


def classify_finding(item: dict) -> tuple[str, str]:
    rule = item["rule"]
    file = item["file"]
    name = Path(file).name
    snippet = item.get("snippet", "")
    source = read(ROOT / file) if (ROOT / file).exists() else ""

    if rule == "fixed-text-size":
        if name in ARTWORK:
            return "allowed", "approved artwork/export surface"
        if "MemoraIconMetrics" in snippet or "UIFont" in snippet:
            return "allowed", "icon metric or UIKit attribute"
        if "size: size" in snippet and name == "MemoraTypography.swift":
            return "allowed", "the scaled-font helper itself"
        size = re.search(r"size:\s*([^,)]+)", snippet)
        if size:
            expression = size.group(1).strip()
            variables = scaled_variables(source)
            if any(re.search(rf"\b{re.escape(v)}\b", expression) for v in variables):
                return "allowed", "size comes from @ScaledMetric"
            if not re.fullmatch(r"[0-9.]+", expression):
                return "warning", "size is a parameter; confirm the caller scales it"
        return "blocker", "fixed UI text size ignores Dynamic Type"

    if rule == "back-gesture":
        if name in MODAL_BACK:
            return "allowed", "full-screen modal with its own close control"
        if name == "BackButton.swift" and all(token in source for token in (
            "navigationBarBackButtonHidden(true)",
            "interactivePopGestureRecognizer",
            "isEnabled = true",
            "gesture.delegate = self",
            "gesture.delegate === self",
            "navigation.topViewController === host",
            "navigation.transitionCoordinator == nil",
        )):
            return "allowed", "shared back chrome reconnects the system edge-pop gesture and gates it to the settled top screen"
        return "blocker", "hidden system back disables the edge-swipe gesture"

    if rule == "glass-everywhere":
        if name == "MemoraGlass.swift":
            return "allowed", "the one shared glass primitive"
        return "blocker", "glass outside the shared primitive"

    if rule == "safe-area-off":
        if name in FULL_BLEED:
            return "allowed", "full-bleed camera or system composer"
        return "warning", "confirm the full-bleed surface is intentional"

    if rule == "unvirtualized-list":
        return "warning", "bounded form/menu list; confirm it is not a record list"

    if rule == "status-dot":
        return "allowed", "live state indicator, not decoration"

    if rule == "tracked-caps-label":
        if name in ARTWORK:
            return "allowed", "approved infographic artwork"
        return "warning", "tracked caps outside the artwork"

    return "warning", "review the detector hit in context"


def audit_ui() -> int:
    findings = detector_findings()
    buckets: dict[str, list[tuple[dict, str]]] = {"blocker": [], "warning": [], "allowed": []}
    for item in findings:
        level, reason = classify_finding(item)
        buckets[level].append((item, reason))

    print("Native polish UI audit")
    print(f"  detector findings: {len(findings)}")
    for level in ("blocker", "warning"):
        print(f"  {level}s: {len(buckets[level])}")
    print(f"  accepted exceptions: {len(buckets['allowed'])}")

    for level in ("blocker", "warning"):
        if not buckets[level]:
            continue
        print(f"\n{level.upper()}")
        for item, reason in buckets[level]:
            print(f"  {item['file']}:{item['line']} [{item['rule']}] {reason}")
            print(f"    {item.get('snippet', '')[:140]}")

    symbols = []
    for path in app_swift_files():
        text = read(path)
        for number, line in enumerate(text.splitlines(), 1):
            if "Image(systemName:" in line or "UIImage(systemName:" in line:
                if path.name == "AuthProviderButton.swift" or "Reference/Tabs.swift" in rel(path):
                    continue
                symbols.append((rel(path), number, line.strip()))
    if symbols:
        print("\nBLOCKER")
        for path, number, line in symbols:
            print(f"  {path}:{number} SF Symbol outside the Lucide renderer")
            print(f"    {line[:140]}")
        buckets["blocker"].extend(({}, "") for _ in symbols)

    if buckets["blocker"]:
        print("\nUI audit failed: fix the blockers or record an approved exception.")
        return 1
    print("\nUI audit passed (warnings need a recorded decision).")
    return 0


def ui_strings() -> list[tuple[Path, int, str]]:
    rows: list[tuple[Path, int, str]] = []
    for path in app_swift_files():
        if any(token in path.name for token in COPY_SKIP):
            continue
        text = read(path)
        for number, line in enumerate(text.splitlines(), 1):
            for pattern in COPY_UI:
                for match in pattern.finditer(line):
                    value = match.group(1)
                    if re.search(r"[ぁ-んァ-ヶ一-龠]", value):
                        rows.append((path, number, value))
    return rows


def audit_copy() -> int:
    rows = ui_strings()
    blockers: list[tuple[Path, int, str, str]] = []
    warnings: list[tuple[Path, int, str, str]] = []

    for path, number, value in rows:
        for phrase, reason in HARD_COPY.items():
            if phrase in value:
                blockers.append((path, number, value, reason))
        for phrase, reason in SOFT_COPY.items():
            if phrase in value:
                warnings.append((path, number, value, reason))
        safety = ("中止", "削除", "上書き", "置き換え", "共有", "送信", "課金", "プライバシー", "取り消せません")
        if len(value) > 30 and value.startswith(("この画面", "ここでは", "以下では", "上記では")) \
                and not any(term in value for term in safety):
            warnings.append((path, number, value, "画面説明の定型文。見出しと重複していないか確認する"))
        if value.endswith("してください") and len(value) > 22:
            warnings.append((path, number, value, "長い依頼文。ボタンなら動作名に短縮する"))

    print("Japanese UI copy audit")
    print(f"  UI strings read: {len(rows)}")
    print(f"  blockers: {len(blockers)}")
    print(f"  warnings: {len(warnings)}")
    for label, values in (("BLOCKER", blockers), ("WARNING", warnings)):
        if not values:
            continue
        print(f"\n{label}")
        for path, number, value, reason in values[:40]:
            print(f"  {rel(path)}:{number} {value}")
            print(f"    {reason}")

    if DESLOP.exists() and rows:
        corpus = "\n\n".join(value for _, _, value in rows)
        result = subprocess.run(
            [sys.executable, str(DESLOP), "--json"],
            input=corpus, text=True, capture_output=True, check=False,
        )
        try:
            report = json.loads(result.stdout)
            if isinstance(report, list):
                count = sum(len(item.get("findings", [])) for item in report if isinstance(item, dict))
            elif isinstance(report, dict):
                count = len(report.get("findings", []))
            else:
                count = 0
        except (json.JSONDecodeError, TypeError):
            count = 0
        print(f"\n  deslop-ja findings on the extracted copy: {count} (advisory)")

    if blockers:
        print("\nCopy audit failed: fix the blockers.")
        return 1
    print("\nCopy audit passed (warnings need a recorded decision).")
    return 0


def audit_layout() -> int:
    blockers: list[tuple[str, int, str, str]] = []
    warnings: list[tuple[str, int, str, str]] = []
    width_pattern = re.compile(r"\.frame\(width:\s*([3-9][0-9][0-9])(?:\.0)?\b")
    height_pattern = re.compile(r"\.frame\(height:\s*([4-9][0-9][0-9])(?:\.0)?\b")

    for path in app_swift_files():
        name = path.name
        text = read(path)
        for number, line in enumerate(text.splitlines(), 1):
            if "UIScreen.main" in line:
                blockers.append((rel(path), number, line.strip(), "device screen bounds"))
            if "scaleEffect" in line and "preview" not in line.lower():
                warnings.append((rel(path), number, line.strip(), "confirm the scale is not a layout fix"))
            match = width_pattern.search(line)
            if match and name not in ARTWORK and not ARTWORK_HINT.search(name):
                blockers.append((rel(path), number, line.strip(), "fixed screen-width column"))
            match = height_pattern.search(line)
            if match and name not in ARTWORK and not ARTWORK_HINT.search(name):
                warnings.append((rel(path), number, line.strip(), "fixed tall container; confirm it measures or scrolls"))

    print("Responsive layout audit")
    print(f"  blockers: {len(blockers)}")
    print(f"  warnings: {len(warnings)}")
    for label, values in (("BLOCKER", blockers), ("WARNING", warnings)):
        if not values:
            continue
        print(f"\n{label}")
        for path, number, line, reason in values:
            print(f"  {path}:{number} {reason}")
            print(f"    {line[:140]}")

    if blockers:
        print("\nLayout audit failed: replace the fixed screen dimension.")
        return 1
    print("\nLayout audit passed (warnings need a recorded decision).")
    return 0


def audit_generation() -> int:
    failures: list[str] = []
    guide = read(APP / "ReadabilityGuide.swift")
    for phrase in ("空虚な定型句", "空のセクション", "関係者間の連携"):
        if phrase not in guide:
            failures.append(f"ReadabilityGuide is missing the policy phrase: {phrase}")

    if not FIXTURE.exists():
        failures.append("generation evaluation fixture is missing")
        cases = []
    else:
        try:
            data = json.loads(FIXTURE.read_text(encoding="utf-8"))
            cases = data.get("cases", [])
        except json.JSONDecodeError as error:
            failures.append(f"generation fixture is invalid JSON: {error}")
            cases = []

    required = {
        "定例会議", "意思決定会議", "商談", "1on1", "インタビュー",
        "ブレインストーミング", "雑談", "講義", "Web記事", "PDF",
        "YouTube文字起こし", "短い会議", "長時間会議",
        "雑談多会議", "結論なし会議", "60分超会議", "複数人会議",
        "方針・担当・金額・期限変更", "否定・禁止事項", "未確定提案混在",
        "話者分離誤り", "専門用語", "前回矛盾",
    }
    kinds = {case.get("kind") for case in cases}
    missing = required - kinds
    if missing:
        failures.append("generation fixture is missing kinds: " + ", ".join(sorted(missing)))

    empty_heading = re.compile(r"(?m)^#{1,6}[^\n]*\n(?=\s*(?:#{1,6}\s|$))")
    required_coverage = 0
    covered_total = 0
    hallucination_traps = 0
    for case in cases:
        case_id = case.get("id", "?")
        good = case.get("goodOutput", "")
        bad = case.get("badOutput", "")
        for phrase in HARD_COPY:
            if phrase in good:
                failures.append(f"{case_id}: good output contains the banned phrase {phrase}")
        if bad and not any(phrase in bad for phrase in HARD_COPY):
            failures.append(f"{case_id}: bad output has no demonstrable slop phrase")
        if not good.strip() or not bad.strip():
            failures.append(f"{case_id}: good/bad output is empty")
        for phrase in case.get("mustInclude", []):
            covered_total += 1
            if phrase in good:
                required_coverage += 1
            else:
                failures.append(f"{case_id}: good output is missing required fact {phrase}")
        hallucination_traps += len(case.get("mustNotContain", []))
        # Negated good outputs may legitimately mention a trap word ("決定や依頼は
        # なかった"); the bad output must still contain neither required facts nor
        # be accepted without the trap list.
        if not case.get("mustInclude") and not case.get("mustNotContain"):
            failures.append(f"{case_id}: fixture has no fact or hallucination check")
        if empty_heading.search(good):
            failures.append(f"{case_id}: good output contains an empty section")
        if len(good) > max(400, len(case.get("source", "")) * 3):
            failures.append(f"{case_id}: good fixture output is unexpectedly verbose")

    print("Generation quality audit")
    print(f"  fixture cases: {len(cases)}")
    if covered_total:
        print(f"  required-fact coverage in good baselines: {required_coverage}/{covered_total}")
    print(f"  hallucination traps: {hallucination_traps}")
    print(f"  failures: {len(failures)}")
    for failure in failures:
        print(f"  - {failure}")
    if failures:
        print("\nGeneration audit failed.")
        return 1
    print("\nGeneration audit passed (model comparison is a separate run).")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=["ui", "copy", "layout", "generation", "all"])
    args = parser.parse_args()
    if args.command == "ui":
        return audit_ui()
    if args.command == "copy":
        return audit_copy()
    if args.command == "layout":
        return audit_layout()
    if args.command == "generation":
        return audit_generation()
    results = [audit_ui(), audit_copy(), audit_layout(), audit_generation()]
    return 0 if all(value == 0 for value in results) else 1


if __name__ == "__main__":
    sys.exit(main())

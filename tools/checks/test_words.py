"""画面・通知・エラーの言葉がそろっているかを見る。

  python3 -B tools/checks/test_words.py           直す必要がある文を表示（あれば失敗）

決めた言葉と、そのまま残す文は words.json にある。
AIへの指示文・規約・開発用の画面は見ない（words.json の skip_files）。
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
RULES = json.loads(pathlib.Path(__file__).with_name("words.json").read_text())
FOLDERS = ("App", "Shared", "Widget Extension", "Share Extension")
LITERAL = re.compile(r'"((?:[^"\\]|\\.)*[ぁ-んァ-ン一-龥](?:[^"\\]|\\.)*)"')
SKIP = re.compile(RULES["skip_files"])
INCLUDE = re.compile(RULES["include_files"])
COMPARE = re.compile(r"(==\s*|!=\s*|contains\(|hasPrefix\(|hasSuffix\(|of: ?)$")


def shown_text(root=ROOT):
    """(ファイル, 行番号, 行, 文字列の開始, 文) を返す。画面に出る文だけ。"""
    for folder in FOLDERS:
        for file in sorted((root / folder).rglob("*.swift")):
            if SKIP.search(file.name) and not INCLUDE.search(file.name):
                continue
            for number, line in enumerate(file.read_text().split("\n"), 1):
                head = line.strip()
                if head.startswith("//") or re.match(r'case \w+ = "', head):
                    continue
                if any(mark in line for mark in ("AgentToolOutcome", "systemPrompt", "contains(where", "Reference は")):
                    continue
                if "log(" in line.lower():
                    continue
                for match in LITERAL.finditer(line):
                    if COMPARE.search(line[:match.start()]):
                        continue
                    yield file, number, match.start(), match[1]


def main() -> int:
    problems = []
    for file, number, _, text in shown_text():
        if text in RULES["keep"]:
            continue
        for word, better in RULES["words"]:
            if re.search(word, text):
                problems.append(f"{file.relative_to(ROOT)}:{number} 「{re.search(word, text)[0]}」→ {better}\n    {text[:110]}")
                break
    for line in problems:
        print("NG", line)
    print(f"直す文 {len(problems)}件")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())

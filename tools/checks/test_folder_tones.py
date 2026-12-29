#!/usr/bin/env python3
"""色の面の検査。

フォルダの色の数値は Shared/MemoraTone.swift だけに置く。面の上の文字は、
ライトでもダークでも読める濃さ（4.5以上）を保つ。

  python3 -B tools/checks/test_folder_tones.py
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TONE = (ROOT / "Shared/MemoraTone.swift").read_text(encoding="utf-8")
ROWS = re.findall(r"case \(\.(\w+), (true|false)\): \((0x\w+), (0x\w+), (0x\w+), (0x\w+)\)", TONE)
PAGES = {"false": ("F2F2F2", "FFFFFF"), "true": ("2B2B2B", "353535")}


def luminance(value: str) -> float:
    number = int(value, 16)
    parts = [((number >> shift) & 0xFF) / 255 for shift in (16, 8, 0)]
    parts = [p / 12.92 if p <= 0.04045 else ((p + 0.055) / 1.055) ** 2.4 for p in parts]
    return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]


def contrast(a: str, b: str) -> float:
    high, low = sorted((luminance(a), luminance(b)), reverse=True)
    return (high + 0.05) / (low + 0.05)


class FolderToneChecks(unittest.TestCase):
    def test_every_tone_has_light_and_dark_values(self):
        names = re.search(r"case ([a-z, ]+)\n", TONE).group(1).split(", ")
        self.assertEqual(len(names), 8)
        self.assertEqual({(n, d) for n, d, *_ in ROWS},
                         {(n, d) for n in names for d in ("true", "false")})

    def test_text_on_every_surface_is_readable(self):
        for name, dark, surface, text, sub, _ in ROWS:
            with self.subTest(tone=name, dark=dark):
                self.assertGreaterEqual(contrast(surface, text), 4.5)
                self.assertGreaterEqual(contrast(surface, sub), 4.5)

    def test_numbers_live_in_one_file(self):
        values = {v[2:].upper() for row in ROWS for v in row[2:3]}
        for folder in ("App", "Shared", "Widget Extension"):
            for path in (ROOT / folder).rglob("*.swift"):
                if path.name == "MemoraTone.swift":
                    continue
                found = {m.upper() for m in re.findall(r"0x([0-9A-Fa-f]{6})\b", path.read_text(encoding="utf-8"))}
                self.assertFalse(found & values, path.name)

    def test_sand_is_never_offered_for_a_folder(self):
        for name in ("folderCases", "assignmentOrder"):
            line = re.search(rf"static let {name}: \[MemoraTone\] = \[(.*?)\]", TONE).group(1)
            self.assertNotIn("suna", line)
            self.assertEqual(len(line.split(",")), 7)


if __name__ == "__main__":
    unittest.main()

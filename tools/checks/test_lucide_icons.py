"""Keep the hand-drawn interface glyphs consistent across SwiftUI, UIKit and widgets.

The render check compiles the shared renderer and draws every stored icon at
12, 20 and 48 points. The source checks guard the mapping and drawing
boundaries that compilation alone cannot enforce.
"""
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]

RENDER_MAIN = """
import CoreGraphics
import Foundation

var failures: [String] = []
var checked = 0
for icon in MemoraIcon.allCases {
  for size: CGFloat in [12, 20, 48] {
    guard let image = MemoraIconRendering.image(icon, size: size),
          let data = image.dataProvider?.data as Data? else {
      failures.append("\\(icon.rawValue) \\(Int(size))pt: no image")
      continue
    }
    let opaque = data.withUnsafeBytes { bytes -> Bool in
      let pixels = bytes.bindMemory(to: UInt8.self)
      var index = 3
      while index < pixels.count {
        if pixels[index] != 0 { return true }
        index += 4
      }
      return false
    }
    if !opaque { failures.append("\\(icon.rawValue) \\(Int(size))pt: empty") }
    checked += 1
  }
}
if !failures.isEmpty {
  FileHandle.standardError.write(Data((failures.prefix(20).joined(separator: "\\n") + "\\n").utf8))
  exit(1)
}
print("rendered \\(checked) icon images non-empty")
"""


class HandGlyphChecks(unittest.TestCase):
    def test_every_saved_identifier_has_a_documented_hand_glyph(self):
        identifiers = re.findall(r'^  case (\w+) = "([^"]+)"',
                                 (ROOT / "Shared/MemoraIcon.swift").read_text(), re.M)
        mapping_source = (ROOT / "Shared/MemoraIcon+Glyph.swift").read_text()
        mappings = re.findall(r'^\s*case \.(\w+): "([^"]+)"', mapping_source, re.M)
        self.assertEqual(len(identifiers), 239)
        self.assertEqual(len(identifiers), len(set(raw for _, raw in identifiers)))
        self.assertEqual(len(mappings), len(set(name for name, _ in mappings)))
        self.assertEqual({name for name, _ in identifiers}, {name for name, _ in mappings})
        self.assertNotRegex(mapping_source, r'\bdefault\s*:')

        glyph_source = (ROOT / "Shared/MemoraHandGlyphs.swift").read_text()
        drawn = set(re.findall(r'^([a-z0-9-]+)\|M', glyph_source, re.M))
        catalog = dict(mappings)
        missing = sorted({key for key in catalog.values() if key not in drawn})
        self.assertEqual(missing, [], "stored icons map to undrawn glyphs")

        documented = re.findall(r'^\| `([^`]+)` \| `([^`]+)` \|$',
                                (ROOT / "docs/LUCIDE_ICONS.md").read_text(), re.M)
        self.assertEqual(dict(documented), {raw: catalog[name] for name, raw in identifiers})

    def test_legacy_unmapped_identifiers_remain_readable(self):
        source = (ROOT / "Shared/MemoraIcon.swift").read_text()
        for name, raw in {
            "appleLogo": "apple.logo", "gCircle": "g.circle",
            "gobackward15": "gobackward.15", "goforward15": "goforward.15",
            "notionLogo": "notion.logo", "starBubble": "star.bubble",
            "textBadgePlus": "text.badge.plus", "trashSlash": "trash.slash",
        }.items():
            self.assertIn(f'case {name} = "{raw}"', source)

    def test_every_icon_renders_non_empty_at_12_20_and_48_points(self):
        with tempfile.TemporaryDirectory(prefix="memora-glyph-render-") as directory:
            folder = Path(directory)
            main = folder / "main.swift"
            main.write_text(RENDER_MAIN)
            binary = folder / "glyph-render"
            sources = [
                ROOT / "Shared/MemoraIcon.swift",
                ROOT / "Shared/MemoraHandPath.swift",
                ROOT / "Shared/MemoraHandGlyphs.swift",
                ROOT / "Shared/MemoraIcon+Glyph.swift",
                ROOT / "Shared/MemoraIconRendering.swift",
                main,
            ]
            build = subprocess.run(["swiftc", *map(str, sources), "-o", str(binary)],
                                   cwd=ROOT, capture_output=True, text=True)
            self.assertEqual(build.returncode, 0,
                             f"glyph render helper failed to compile:\n{build.stderr}")
            run = subprocess.run([str(binary)], cwd=ROOT, capture_output=True, text=True)
            self.assertEqual(run.returncode, 0,
                             f"glyph render check failed:\n{run.stderr}")
            self.assertIn("rendered 717 icon images non-empty", run.stdout)

    def test_app_owned_images_do_not_bypass_hand_glyphs_or_use_symbol_only_effects(self):
        for folder in ("App", "Shared", "Widget Extension", "Share Extension"):
            for path in (ROOT / folder).rglob("*.swift"):
                source = re.sub(r'//[^\n]*', '', path.read_text())
                relative = path.relative_to(ROOT).as_posix()
                if relative.startswith("App/Reference/"):
                    # Debug-only reference reproduction of the upstream tab bar;
                    # it is never shipped or used by the app's interface.
                    continue
                with self.subTest(path=path.relative_to(ROOT)):
                    if relative == "App/AuthProviderButton.swift":
                        # The user's explicit brand request uses Apple's sign-in mark only.
                        self.assertIn('Image(systemName: "apple.logo")', source)
                        source = source.replace('Image(systemName: "apple.logo")', 'AppleSignInBrand()')
                    self.assertNotRegex(source, r'\b(?:Image|UIImage)\s*\(\s*systemName\s*:')
                    self.assertNotRegex(source, r'\bsystemImage\s*:')
                    self.assertNotRegex(source, r'\.symbolEffect\s*\(')
                    for match in re.finditer(r'Image\(icon:([^\n]+)\)\s*\n\s*\.font\(', source):
                        self.assertIn('size:', match.group(1),
                                      f'{path}: .font cannot resize a hand-drawn glyph')

    def test_editor_distinguishes_bullets_from_numbered_lists(self):
        editor = (ROOT / "App/MarkdownEditorField.swift").read_text()
        self.assertRegex(editor, r'icon: \.listBulletRectangle')
        self.assertRegex(editor, r'icon: \.listOrdered')
        self.assertIn('UIImage(icon:', editor)
        self.assertNotIn('preferredSymbolConfigurationForImage', editor)


if __name__ == "__main__":
    unittest.main()

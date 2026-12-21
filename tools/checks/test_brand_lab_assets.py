"""Guard the DEBUG monochrome Design Lab and its comparison assets.

Run: python3 -B tools/checks/test_brand_lab_assets.py

The lab must never become production wiring. These checks prove that the
monochrome comparison code stays inside `#if DEBUG`, that its geometric assets
are present, and that the production palette and symbol tokens follow the
monochrome identity.
"""
import json
import struct
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "App/Assets.xcassets"
LAB_SOURCES = sorted((ROOT / "App").glob("BrandLab*.swift"))
SVG = "{http://www.w3.org/2000/svg}"
MONO_FILLS = {"#F4F4F4", "#111111", "#FFFFFF", "#000000"}


def read(path):
    return (ROOT / path).read_text()


def png_header(path):
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise AssertionError(path)
    width, height, depth, color = struct.unpack(">IIBB", data[16:26])
    return data, width, height, depth, color


class BrandLabAssetChecks(unittest.TestCase):
    def test_lab_code_is_debug_only_and_not_wired_into_production(self):
        self.assertTrue(LAB_SOURCES, "brand lab sources are missing")
        for source in LAB_SOURCES:
            text = source.read_text()
            with self.subTest(file=source.name):
                self.assertTrue(text.startswith("#if DEBUG"), f"{source.name} must be DEBUG-only")
                self.assertIn("#endif", text)

        gallery = read("App/StateGalleryView.swift")
        self.assertTrue(gallery.startswith("#if DEBUG"))
        self.assertIn("BrandLabView()", gallery)

        for folder in (ROOT / "App", ROOT / "Shared",
                       ROOT / "Widget Extension", ROOT / "Share Extension"):
            for source in folder.rglob("*.swift"):
                if source.name.startswith("BrandLab"):
                    continue
                text = source.read_text()
                if text.lstrip().startswith("#if DEBUG"):
                    continue
                for token in ("BrandLabView", "BrandLabCatalog", "BrandLabColor",
                              "MemoraBrandMonochromeMotion"):
                    self.assertNotIn(token, text, f"{source}: {token}")

    def test_lab_sections_use_the_monochrome_components(self):
        symbol = read("App/BrandLabSymbolSection.swift")
        for token in ("MemoraSymbol(width: 148, style: .black)",
                      "MemoraSymbol(width: 148, style: .white)",
                      "BrandLabCatalog.symbolSizes"):
            self.assertIn(token, symbol)

        icon = read("App/BrandLabIconSection.swift")
        for token in ("MemoraCurrentAppIcon", "MemoraMonoIcon76Light",
                      "BrandLabCatalog.iconCandidates"):
            self.assertIn(token, icon)

        artwork = read("App/BrandLabArtworkSection.swift")
        self.assertIn('String(format: "MemoraMonoCover%02d", $0)', artwork)

        motion = read("App/BrandLabMotionSection.swift")
        self.assertIn("MemoraBrandMonochromeMotion(scene: selectedScene", motion)
        self.assertIn("BrandLabCatalog.brandMotion", motion)

        palette = read("App/BrandLabPaletteSection.swift")
        self.assertIn("BrandLabCatalog.paperPalette", palette)
        self.assertIn("BrandLabCatalog.monochromePalette", palette)

        view = read("App/BrandLabView.swift")
        for section in ("BrandLabSymbolSection()", "BrandLabIconSection()",
                        "BrandLabPaletteSection()", "BrandLabMotionSection()",
                        "BrandLabArtworkSection()"):
            self.assertIn(section, view)

    def test_monochrome_motion_is_debug_only_and_respects_reduce_motion(self):
        motion = read("App/MemoraBrandMonochromeMotion.swift")
        self.assertTrue(motion.startswith("#if DEBUG"))
        for contract in ("TimelineView(.animation", "accessibilityReduceMotion",
                         "minimumJerk", "case origin", "case accumulation",
                         "case retrieval", "case synthesis", "duration"):
            self.assertIn(contract, motion)

        catalog = read("App/BrandLabCatalog.swift")
        for candidate in ("Origin", "Accumulation", "Retrieval", "Synthesis", "Completion"):
            self.assertIn(f'name: "{candidate}"', catalog)

    def test_monochrome_artwork_is_eight_geometric_svgs(self):
        for index in range(1, 9):
            folder = ASSETS / f"MemoraMonoCover{index:02d}.imageset"
            contents = json.loads((folder / "Contents.json").read_text())
            svg = ET.parse(folder / contents["images"][0]["filename"]).getroot()
            with self.subTest(index=index):
                self.assertEqual(svg.attrib["viewBox"], "0 0 320 180")
                self.assertTrue(list(svg.iter(f"{SVG}circle")) or list(svg.iter(f"{SVG}rect")))
                fills = {element.attrib["fill"] for element in svg.iter()
                         if "fill" in element.attrib}
                self.assertTrue(fills)
                self.assertTrue(fills <= MONO_FILLS, fills)

        # The eight brand artwork SVGs remain for the DEBUG brand lab; the
        # project-list cover view is retired and folder UI is text-only.
        self.assertFalse((ROOT / "App/MemoraProjectCover.swift").exists())
        self.assertNotIn("MemoraProjectCover", read("App/LibraryFolderCard.swift"))
        self.assertNotIn("MemoraProjectCover", read("App/LibraryFolderRow.swift"))
        self.assertNotIn("MemoraProjectCover", read("App/FolderWorkspaceSummaryRow.swift"))

    def test_icon_candidates_are_opaque_monochrome_rasters(self):
        for name in ("MemoraMonoIcon70", "MemoraMonoIcon76",
                     "MemoraMonoIcon82", "MemoraMonoIcon76Light"):
            folder = ASSETS / f"{name}.imageset"
            contents = json.loads((folder / "Contents.json").read_text())
            path = folder / contents["images"][0]["filename"]
            data, width, height, depth, color = png_header(path)
            with self.subTest(name=name):
                self.assertEqual((width, height, depth), (1024, 1024, 8))
                self.assertEqual(color, 2, "icon studies are opaque RGB")
                self.assertNotIn(b"tRNS", data)

        catalog = read("App/BrandLabCatalog.swift")
        for occupancy in (70, 76, 82):
            self.assertIn(f'IconCandidate(occupancy: {occupancy}, assetName: "MemoraMonoIcon{occupancy}"', catalog)
        self.assertIn('isPreferredComparison: true', catalog)

    def test_production_tokens_follow_the_monochrome_identity(self):
        palette = read("App/MemoraPalette.swift")
        for value in ("background = adaptive(light: 0xF8F8F8, dark: 0x212121)",
                      "textPrimary = adaptive(light: 0x141414, dark: 0xFFFFFF)",
                      "danger = adaptive(light: 0xA04335, dark: 0xF0A18E)",
                      "warning = adaptive(light: 0x805900, dark: 0xEBC670)",
                      "success = adaptive(light: 0x466B48, dark: 0x9BC79A)"):
            self.assertIn(value, palette)

        brand_tokens = read("App/MemoraBrandTokens.swift")
        for value in ("symbolWidth: CGFloat = 552", "symbolHeight: CGFloat = 120",
                      "compactSymbolWidth: CGFloat = 264",
                      "compactSymbolHeight: CGFloat = 120",
                      "askAIEmptyStateSymbolWidth: CGFloat = 176",
                      "inlineSymbolWidth: CGFloat = 28",
                      "appIconSymbolOccupancy: CGFloat = 0.60"):
            self.assertIn(value, brand_tokens)

        project = json.loads((ROOT / "Project.json").read_text())
        properties = project["targets"]["Memora"]["info"]["properties"]
        self.assertEqual(properties["UILaunchScreen"]["UIImageName"], "MemoraSymbol")
        self.assertEqual(properties["UILaunchScreen"]["UIColorName"], "MemoraLaunchBackground")

    def test_register_counts_and_holds_are_visible(self):
        catalog = read("App/BrandLabCatalog.swift")
        self.assertEqual(catalog.count("Decision(id:"), 30)
        self.assertEqual(catalog.count("ReviewGate(id:"), 8)
        self.assertIn("基準12・選択済み2・候補11・実験2・保留3", catalog)
        self.assertNotIn("Playful Assembly", catalog)
        self.assertNotIn("66%", catalog)
        self.assertNotIn("26pt", catalog)

        lab = "\n".join(source.read_text() for source in LAB_SOURCES)
        for text in ("未確認", "比較候補", "本番", "公開"):
            self.assertIn(text, lab)

    def test_old_pack_is_history_only(self):
        for name in ("MemoraArtwork01.imageset", "MemoraAssemblyBlock.imageset",
                     "MemoraPlayfulSymbol.imageset", "MemoraLegacySymbol.imageset",
                     "MemoraIconCandidate60.imageset"):
            self.assertFalse((ASSETS / name).exists(), name)
        for name in ("MemoraBrandAssemblyMark.swift", "MemoraBrandMotionData.swift",
                     "MemoraBrandMotionPlayer.swift", "MemoraLegacyBrandTokens.swift"):
            self.assertFalse((ROOT / "App" / name).exists(), name)


if __name__ == "__main__":
    unittest.main()

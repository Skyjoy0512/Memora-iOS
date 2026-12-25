"""Guard the DEBUG brand review lab after the hand-drawn renewal.

Run: python3 -B tools/checks/test_brand_lab_assets.py

The lab must never become production wiring. The old logo/icon comparison
sections and their assets are gone; these checks prove the remaining lab stays
inside `#if DEBUG`, references only current brand material, and production
tokens follow the hand-drawn identity.
"""
import json
import struct
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "App/Assets.xcassets"
LAB_SOURCES = sorted((ROOT / "App").glob("BrandLab*.swift"))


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

    def test_lab_keeps_current_brand_sections_without_old_comparisons(self):
        symbol = read("App/BrandLabSymbolSection.swift")
        for token in ("MemoraSymbol(width: 148, style: .black)",
                      "MemoraSymbol(width: 148, style: .white)",
                      "BrandLabCatalog.symbolSizes"):
            self.assertIn(token, symbol)

        icon = read("App/BrandLabIconSection.swift")
        self.assertIn("MemoraCurrentAppIcon", icon)
        for removed in ("MemoraMonoIcon70", "MemoraMonoIcon76",
                        "MemoraMonoIcon82", "MemoraMonoIcon76Light",
                        "iconCandidates"):
            self.assertNotIn(removed, icon)

        palette = read("App/BrandLabPaletteSection.swift")
        self.assertIn("BrandLabCatalog.paperPalette", palette)
        self.assertIn("BrandLabCatalog.monochromePalette", palette)

        view = read("App/BrandLabView.swift")
        for section in ("BrandLabSymbolSection()", "BrandLabIconSection()",
                        "BrandLabPaletteSection()", "BrandLabTypeSection()",
                        "BrandLabReviewSection()"):
            self.assertIn(section, view)
        for removed in ("BrandLabArtworkSection", "BrandLabMotionSection"):
            self.assertNotIn(removed, view)
            self.assertFalse((ROOT / "App" / f"{removed}.swift").exists(), removed)
        self.assertFalse((ROOT / "App/MemoraBrandMonochromeMotion.swift").exists())

        catalog = read("App/BrandLabCatalog.swift")
        for removed in ("MemoraMonoCover", "MemoraMonoIcon", "IconCandidate",
                        "brandMotion", "motionNote"):
            self.assertNotIn(removed, catalog)
        self.assertIn("一筆の線が三つの輪", catalog)

    def test_old_comparison_assets_are_gone(self):
        removed = [
            *(f"MemoraMonoCover{index:02d}.imageset" for index in range(1, 9)),
            "MemoraMonoIcon70.imageset",
            "MemoraMonoIcon76.imageset",
            "MemoraMonoIcon76Light.imageset",
            "MemoraMonoIcon82.imageset",
            "MemoraArtwork01.imageset",
            "MemoraAssemblyBlock.imageset",
            "MemoraPlayfulSymbol.imageset",
            "MemoraLegacySymbol.imageset",
            "MemoraIconCandidate60.imageset",
            "journal-tab.imageset",
            "journal-tab-solid.imageset",
        ]
        for name in removed:
            self.assertFalse((ASSETS / name).exists(), name)
        for name in ("MemoraBrandAssemblyMark.swift", "MemoraBrandMotionData.swift",
                     "MemoraBrandMotionPlayer.swift", "MemoraLegacyBrandTokens.swift",
                     "MemoraProjectCover.swift"):
            self.assertFalse((ROOT / "App" / name).exists(), name)
        for name in ("LibraryFolderCard.swift", "LibraryFolderRow.swift",
                     "FolderWorkspaceSummaryRow.swift"):
            self.assertNotIn("MemoraProjectCover", read(f"App/{name}"))

        for source in LAB_SOURCES:
            text = source.read_text()
            for token in ("MemoraMonoCover", "MemoraMonoIcon", "MemoraArtwork0",
                          "MemoraPlayfulSymbol", "MemoraAssembly"):
                self.assertNotIn(token, text, f"{source.name}: {token}")

    def test_current_app_icon_rasters_are_opaque_monochrome(self):
        folder = ASSETS / "AppIcon.appiconset"
        contents = json.loads((folder / "Contents.json").read_text())
        live = {image["filename"] for image in contents["images"]}
        self.assertEqual(live, {"memora-appicon-light.png", "memora-appicon-dark.png"})
        for name in live:
            data, width, height, depth, color = png_header(folder / name)
            with self.subTest(name=name):
                self.assertEqual((width, height, depth), (1024, 1024, 8))
                self.assertEqual(color, 2, "app icon is opaque RGB")
                self.assertNotIn(b"tRNS", data)

        current = ASSETS / "MemoraCurrentAppIcon.imageset"
        for name in live:
            self.assertEqual((current / name).read_bytes(), (folder / name).read_bytes())

        symbol_folder = ASSETS / "MemoraSymbol.imageset"
        symbol_contents = json.loads((symbol_folder / "Contents.json").read_text())
        self.assertEqual(len(symbol_contents["images"]), 6)

    def test_production_tokens_follow_the_hand_drawn_identity(self):
        palette = read("App/MemoraPalette.swift")
        for value in ("background = adaptive(light: 0xF8F8F8, dark: 0x212121)",
                      "textPrimary = adaptive(light: 0x141414, dark: 0xFFFFFF)",
                      "danger = adaptive(light: 0xA04335, dark: 0xF0A18E)",
                      "warning = adaptive(light: 0x805900, dark: 0xEBC670)",
                      "success = adaptive(light: 0x466B48, dark: 0x9BC79A)"):
            self.assertIn(value, palette)

        brand_tokens = read("App/MemoraBrandTokens.swift")
        for value in ("symbolWidth: CGFloat = MemoraMarkPath.fullSize.width",
                      "symbolHeight: CGFloat = MemoraMarkPath.fullSize.height",
                      "compactSymbolWidth: CGFloat = MemoraMarkPath.compactSize.width",
                      "compactSymbolHeight: CGFloat = MemoraMarkPath.compactSize.height",
                      "askAIEmptyStateSymbolWidth: CGFloat = 176",
                      "inlineSymbolWidth: CGFloat = 28",
                      "appIconSymbolOccupancy: CGFloat = 0.68",
                      "wordmarkAspectRatio: CGFloat = 82.440 / 438.120"):
            self.assertIn(value, brand_tokens)

        project = json.loads((ROOT / "Project.json").read_text())
        properties = project["targets"]["Memora"]["info"]["properties"]
        self.assertEqual(properties["UILaunchScreen"]["UIImageName"], "MemoraSymbol")
        self.assertEqual(properties["UILaunchScreen"]["UIColorName"], "MemoraLaunchBackground")
        self.assertIn("KiwiMaru-Medium.ttf", properties["UIAppFonts"])
        widget = project["targets"]["Memora Widget Extension"]["info"]["properties"]
        self.assertIn("KiwiMaru-Medium.ttf", widget["UIAppFonts"])
        self.assertNotIn("LucideSwift", project["packages"])
        self.assertTrue((ROOT / "Shared/Fonts/KiwiMaru-Medium.ttf").exists())
        self.assertTrue((ROOT / "Shared/Fonts/KiwiMaru-OFL.txt").exists())

        notice = read("App/OpenSourceNotice.swift")
        self.assertIn('name: "Kiwi Maru"', notice)
        self.assertIn('license: "SIL OFL 1.1"', notice)
        self.assertIn('files: ["KiwiMaru-OFL.txt"]', notice)
        self.assertIn('name: "LucideSwift"', notice)
        self.assertIn('license: "ISC"', notice)
        third_party = read("docs/THIRD_PARTY.md")
        self.assertIn("Kiwi Maru Medium", third_party)
        self.assertIn("SIL OFL 1.1", third_party)
        self.assertIn("LucideSwift 0.9.11", third_party)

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


if __name__ == "__main__":
    unittest.main()

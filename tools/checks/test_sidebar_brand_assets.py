"""Guard the approved v1 brand artwork and the AppIcon inputs.

Run: python3 -B tools/checks/test_sidebar_brand_assets.py
"""
import hashlib
import json
import struct
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "App/Assets.xcassets"
BRAND = ROOT / "docs/brand/memora-brand-v1"
PACK = ROOT / "docs/brand/memora-brand-v22"
APP_SOURCES = [ROOT / "App", ROOT / "Shared"]

# SHA-256 of the supplied v1 SVG and icon set, independent of our rendering.
ORIGINALS = {
    "svg/memora-symbol-black.svg": "b9bf660a954ae4e975a0104d58fddb86535853a41d1961d295300e549aa657bd",
    "svg/memora-symbol-white.svg": "efdd3a59113a2b87d2431978b38142a03a8d7caf1620ec2f5bbaf837bb7fa249",
    "svg/memora-wordmark-black.svg": "60fffae5848400272b6bd0c8b0dd1403782fff41c6ab2d967829ca938200422c",
    "AppIcon-light-1024.png": "21ee58b4b8045181664eb59838a6cf703f9833879a351a04727cad1bb789f198",
    "AppIcon-dark-1024.png": "48088cb4ced4f1900f1837eaad30b9724be179d8fa2227cd8784156a21131ece",
}
BUNDLED = {
    # The previous v1 symbol is kept beside the adopted artwork so the DEBUG
    # comparison can still show the baseline.
    "App/Assets.xcassets/MemoraLegacySymbol.imageset/memora-legacy-symbol.svg":
        "b9bf660a954ae4e975a0104d58fddb86535853a41d1961d295300e549aa657bd",
    "App/Assets.xcassets/MemoraWordmark.imageset/memora-wordmark.svg":
        "60fffae5848400272b6bd0c8b0dd1403782fff41c6ab2d967829ca938200422c",
    # Production adopted the supplied 66% icon studies on 2026-12-06.
    "App/Assets.xcassets/AppIcon.appiconset/memora-appicon-light.png":
        "aa94a8490e3185accbc259716afc1f7e81bff7e4c46a8f869445ddde068410c6",
    "App/Assets.xcassets/AppIcon.appiconset/memora-appicon-dark.png":
        "9a0be5024f4793fc061f61c44c833ebdbd3c6adc21a024a1471ab4194555723f",
    "App/Assets.xcassets/MemoraSymbol.imageset/memora-symbol.svg":
        "e440eb322868f4b3c6c96f763f2774bc75e53b7c4be0af97d4b01c3900c0506d",
}


class BrandAssetChecks(unittest.TestCase):
    def test_supplied_artwork_is_byte_identical(self):
        for name, digest in ORIGINALS.items():
            with self.subTest(name=name):
                self.assertEqual(hashlib.sha256((BRAND / name).read_bytes()).hexdigest(), digest)

        for path, digest in BUNDLED.items():
            with self.subTest(path=path):
                self.assertEqual(hashlib.sha256((ROOT / path).read_bytes()).hexdigest(), digest)

    def test_symbol_asset_keeps_its_appearance_and_proportion(self):
        folder = ASSETS / "MemoraSymbol.imageset"
        contents = json.loads((folder / "Contents.json").read_text())
        self.assertTrue(contents["properties"]["preserves-vector-representation"])
        self.assertEqual(contents["properties"]["template-rendering-intent"], "original")
        self.assertEqual(len(contents["images"]), 1)
        self.assertNotIn("appearances", contents["images"][0])
        svg = ET.parse(folder / contents["images"][0]["filename"]).getroot()
        self.assertEqual(svg.attrib["viewBox"], "38 20 100 96")
        self.assertEqual(svg.attrib["width"], "100")
        self.assertEqual(svg.attrib["height"], "96")

        source = ET.parse(PACK / "assets/symbol/color.svg").getroot()
        clean = lambda root: [(p.attrib.get("id"), p.attrib.get("fill"), p.attrib.get("d"))
                              for p in root.iter("{http://www.w3.org/2000/svg}path")]
        self.assertEqual(clean(svg), clean(source))
        self.assertEqual(len(clean(svg)), 4)

        # The DEBUG lab uses a second copy of the same reviewed artwork.
        lab = (ASSETS / "MemoraPlayfulSymbol.imageset/memora-playful-symbol.svg").read_bytes()
        self.assertEqual((folder / contents["images"][0]["filename"]).read_bytes(), lab)

    def test_wordmark_asset_is_the_supplied_outline(self):
        folder = ASSETS / "MemoraWordmark.imageset"
        contents = json.loads((folder / "Contents.json").read_text())
        self.assertTrue(contents["properties"]["preserves-vector-representation"])
        self.assertEqual(contents["properties"]["template-rendering-intent"], "template")
        self.assertEqual(len(contents["images"]), 1)
        svg = ET.parse(folder / contents["images"][0]["filename"]).getroot()
        self.assertEqual(svg.attrib["width"], "160")
        self.assertAlmostEqual(float(svg.attrib["height"]), 25.197191879218284, places=9)

    def test_icon_appearance_inputs_are_full_size_and_opaque(self):
        folder = ASSETS / "AppIcon.appiconset"
        contents = json.loads((folder / "Contents.json").read_text())
        appearances = set()
        for image in contents["images"]:
            variant = image.get("appearances", [{"value": "light"}])[0]["value"]
            appearances.add(variant)
            data = (folder / image["filename"]).read_bytes()
            self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
            width, height, depth, color = struct.unpack(">IIBB", data[16:26])
            self.assertEqual((width, height, depth), (1024, 1024, 8))
            # PNG 2 is RGB without an alpha channel.
            self.assertEqual(color, 2)
            self.assertNotIn(b"tRNS", data)
        self.assertEqual(appearances, {"light", "dark"})

        adopted = {
            "memora-appicon-light.png": PACK / "assets/icon-candidates/light-66.png",
            "memora-appicon-dark.png": PACK / "assets/icon-candidates/dark-66.png",
        }
        for name, source in adopted.items():
            with self.subTest(name=name):
                self.assertEqual((folder / name).read_bytes(), source.read_bytes())

    def test_old_logo_artwork_and_references_are_gone(self):
        for name in ("memora-sidebar-wordmark.imageset", "memora-wordmark.imageset",
                     "memora-symbol.imageset", "memora-sidebar-logo.imageset"):
            self.assertFalse((ASSETS / name).exists(), name)
        self.assertFalse((ROOT / "docs/brand/memora-geometric-v3").exists())
        self.assertFalse((ROOT / "docs/brand/appicon").exists())
        old_types = ("MemoraBrandMark", "MemoraBrandShape", "MemoraBrandGeometry",
                     "MemoraBrandLockup", "MemoraThinkingLogo", "SidebarBrandMark")
        for source in APP_SOURCES:
            for file in source.rglob("*.swift"):
                text = file.read_text()
                for old in old_types + ("memora-sidebar-wordmark", "memora-geometric-v3"):
                    self.assertNotIn(old, text, f"{file}: {old}")

    def test_shared_components_are_wired(self):
        sidebar = (ROOT / "App/SidebarHeaderView.swift").read_text()
        self.assertIn("MemoraWordmark(width: 96)", sidebar)
        self.assertIn("sidebar.logo", sidebar)
        self.assertNotIn("MemoraBrandMark", sidebar)

        symbol = (ROOT / "App/MemoraSymbol.swift").read_text()
        self.assertIn('Image("MemoraSymbol")', symbol)
        self.assertIn("MemoraBrandTokens.height(forWidth: width)", symbol)

        wordmark = (ROOT / "App/MemoraWordmark.swift").read_text()
        self.assertIn('Image("MemoraWordmark")', wordmark)
        self.assertIn(".renderingMode(.template)", wordmark)

        thinking = (ROOT / "App/ThinkingTraceView.swift").read_text()
        self.assertIn("MemoraThinkingIndicator(motion: .still", thinking)
        self.assertTrue((ROOT / "App/MemoraThinkingMotionExampleView.swift").exists())

        answer_bar = (ROOT / "App/AIResponseActionBar.swift").read_text()
        self.assertIn("MemoraSymbol(width: MemoraBrandTokens.inlineSymbolWidth)", answer_bar)

        empty_state = (ROOT / "App/AgentPromptSuggestionsView.swift").read_text()
        self.assertIn("MemoraBrandAssemblyMark(width: MemoraBrandTokens.askAIEmptyStateSymbolWidth)", empty_state)

        assembly = (ROOT / "App/MemoraBrandAssemblyMark.swift").read_text()
        for contract in ("TimelineView(.animation", "accessibilityReduceMotion", "/ 0.78",
                         "assemblyStart", "MemoraAssemblyBlock", "MemoraAssemblyOrb"):
            self.assertIn(contract, assembly)

        geometry = json.loads((PACK / "assets/geometry.json").read_text())
        for piece in geometry["pieces"]:
            name = "MemoraAssembly" + piece["id"].capitalize()
            folder = ASSETS / f"{name}.imageset"
            contents = json.loads((folder / "Contents.json").read_text())
            self.assertEqual(contents["properties"]["template-rendering-intent"], "original")
            svg = ET.parse(folder / contents["images"][0]["filename"]).getroot()
            paths = list(svg.iter("{http://www.w3.org/2000/svg}path"))
            self.assertEqual(len(paths), 1)
            self.assertEqual(paths[0].attrib["d"], piece["path"])

        tokens = (ROOT / "App/MemoraBrandTokens.swift").read_text()
        for value in ("symbolWidth: CGFloat = 100", "symbolHeight: CGFloat = 96",
                      "askAIEmptyStateSymbolWidth: CGFloat = 72",
                      "inlineSymbolWidth: CGFloat = 26",
                      "appIconSymbolOccupancy: CGFloat = 0.66"):
            self.assertIn(value, tokens)

        legacy = (ROOT / "App/MemoraLegacyBrandTokens.swift").read_text()
        for value in ("symbolWidth: CGFloat = 147", "symbolHeight: CGFloat = 71",
                      "radius: CGFloat = 32", "strokeWidth: CGFloat = 7",
                      "verticalLength: CGFloat = 32", "gap: CGFloat = 5"):
            self.assertIn(value, legacy)

    def test_launch_screen_uses_the_symbol_and_matching_canvas(self):
        project = json.loads((ROOT / "Project.json").read_text())
        properties = project["targets"]["Memora"]["info"]["properties"]
        self.assertEqual(properties["UILaunchScreen"]["UIImageName"], "MemoraSymbol")
        self.assertEqual(properties["UILaunchScreen"]["UIColorName"], "MemoraLaunchBackground")
        launch = (ROOT / "App/MemoraLaunchView.swift").read_text()
        self.assertIn("MemoraSymbol(width: MemoraBrandTokens.symbolWidth)", launch)


if __name__ == "__main__":
    unittest.main()

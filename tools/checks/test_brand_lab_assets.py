"""Guard the review-only v2.2 assets used by the DEBUG brand lab.

Run: python3 -B tools/checks/test_brand_lab_assets.py

The lab must never become production wiring. These checks prove that the
supplied artwork is bundled unchanged (or as a direct raster), that the
approved v1 identity is untouched, and that the comparison code stays inside
`#if DEBUG`.
"""
import hashlib
import json
import struct
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "App/Assets.xcassets"
PACK = ROOT / "docs/brand/memora-brand-v22"
LAB_SOURCES = sorted((ROOT / "App").glob("BrandLab*.swift"))

SVG = "{http://www.w3.org/2000/svg}"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def png_size(path):
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", path
    width, height, depth, color = struct.unpack(">IIBB", data[16:26])
    return data, width, height, depth, color


class BrandLabAssetChecks(unittest.TestCase):
    def test_copied_pack_matches_the_manifest(self):
        manifest = json.loads((PACK / "manifest.json").read_text())
        wanted = {
            "wordmark.svg",
            "symbol/color.svg",
            "symbol/ink.svg",
            "symbol/ivory.svg",
            *(f"artwork/{i:02d}-{name}.svg" for i, name in enumerate(
                ("still-life", "archive", "fragment", "dialogue",
                 "strata", "orbit", "monograph", "balance"), start=1)),
            *(f"icon-candidates/{theme}-{pct}.png"
              for pct in (60, 66, 72) for theme in ("light", "dark")),
        }
        entries = {entry["file"]: entry["sha256"]
                   for entry in manifest["assets"] if entry["file"] in wanted}
        self.assertEqual(set(entries), wanted)
        for name, expected in entries.items():
            with self.subTest(name=name):
                self.assertEqual(digest(PACK / "assets" / name), expected)

    def test_bundled_symbols_keep_the_supplied_geometry(self):
        variants = {
            "MemoraPlayfulSymbol": "color.svg",
            "MemoraPlayfulSymbolInk": "ink.svg",
            "MemoraPlayfulSymbolIvory": "ivory.svg",
        }

        def paths(root):
            return [(p.attrib.get("id"), p.attrib.get("fill"), p.attrib.get("d"))
                    for p in root.iter(f"{SVG}path")]

        for imageset, source_name in variants.items():
            with self.subTest(imageset=imageset):
                source = ET.parse(PACK / f"assets/symbol/{source_name}").getroot()
                folder = ASSETS / f"{imageset}.imageset"
                contents = json.loads((folder / "Contents.json").read_text())
                self.assertTrue(contents["properties"]["preserves-vector-representation"])
                self.assertEqual(contents["properties"]["template-rendering-intent"], "original")
                bundled = ET.parse(folder / contents["images"][0]["filename"]).getroot()
                self.assertEqual(bundled.attrib["viewBox"], "38 20 100 96")
                self.assertEqual(bundled.attrib["width"], "100")
                self.assertEqual(bundled.attrib["height"], "96")
                self.assertEqual(paths(bundled), paths(source))
                self.assertEqual(len(paths(bundled)), 4)

    def test_icon_candidates_are_the_supplied_direct_rasters(self):
        for pct in (60, 66, 72):
            folder = ASSETS / f"MemoraIconCandidate{pct}.imageset"
            contents = json.loads((folder / "Contents.json").read_text())
            self.assertEqual(len(contents["images"]), 2)
            for image in contents["images"]:
                theme = "dark" if image.get("appearances") else "light"
                source = PACK / f"assets/icon-candidates/{theme}-{pct}.png"
                bundled = folder / image["filename"]
                with self.subTest(pct=pct, theme=theme):
                    self.assertEqual(digest(bundled), digest(source))
                    data, width, height, depth, color = png_size(bundled)
                    self.assertEqual((width, height, depth), (1024, 1024, 8))
                    self.assertEqual(color, 2, "icon studies are opaque RGB")
                    self.assertNotIn(b"tRNS", data)

    def test_current_icon_baseline_is_the_approved_v1_artwork(self):
        folder = ASSETS / "MemoraCurrentAppIcon.imageset"
        expected = {
            "memora-appicon-light.png":
                "21ee58b4b8045181664eb59838a6cf703f9833879a351a04727cad1bb789f198",
            "memora-appicon-dark.png":
                "48088cb4ced4f1900f1837eaad30b9724be179d8fa2227cd8784156a21131ece",
        }
        for name, sha in expected.items():
            self.assertEqual(digest(folder / name), sha)

        # Production adopted the 66% studies; the old icon stays only here.
        appicon = ASSETS / "AppIcon.appiconset"
        contents = json.loads((appicon / "Contents.json").read_text())
        live = {image["filename"] for image in contents["images"]}
        self.assertEqual(live, set(expected))
        adopted = {
            "memora-appicon-light.png": PACK / "assets/icon-candidates/light-66.png",
            "memora-appicon-dark.png": PACK / "assets/icon-candidates/dark-66.png",
        }
        for name, source in adopted.items():
            self.assertEqual(digest(appicon / name), digest(source))
        for name, sha in expected.items():
            self.assertNotEqual(digest(appicon / name), sha)

    def test_motion_atlas_is_debug_only_and_has_four_scenes(self):
        for name in ("MemoraBrandMotionPlayer.swift", "MemoraBrandMotionData.swift"):
            text = (ROOT / "App" / name).read_text()
            self.assertTrue(text.startswith("#if DEBUG"), name)
            self.assertIn("#endif", text)
        data = (ROOT / "App/MemoraBrandMotionData.swift").read_text()
        for scene, duration in (("assemble", 780), ("retrieve", 940),
                                ("synthesize", 1680), ("reframe", 1880)):
            self.assertIn(f'id: "{scene}"', data)
            self.assertIn(f"duration: {duration}", data)
        player = (ROOT / "App/MemoraBrandMotionPlayer.swift").read_text()
        for contract in ("TimelineView(.animation", "accessibilityReduceMotion",
                         "scenePhase", "minimumJerk"):
            self.assertIn(contract, player)

    def test_artwork_assets_are_the_supplied_svgs(self):
        names = ("still-life", "archive", "fragment", "dialogue",
                 "strata", "orbit", "monograph", "balance")
        for index, name in enumerate(names, start=1):
            folder = ASSETS / f"MemoraArtwork{index:02d}.imageset"
            contents = json.loads((folder / "Contents.json").read_text())
            self.assertTrue(contents["properties"]["preserves-vector-representation"])
            self.assertEqual(contents["properties"]["template-rendering-intent"], "original")
            bundled = (folder / contents["images"][0]["filename"]).read_bytes()
            source = (PACK / f"assets/artwork/{index:02d}-{name}.svg").read_bytes()
            self.assertEqual(bundled, source, name)

    def test_lab_code_is_debug_only_and_not_wired_into_production(self):
        self.assertTrue(LAB_SOURCES, "brand lab sources are missing")
        for source in LAB_SOURCES:
            text = source.read_text()
            with self.subTest(file=source.name):
                self.assertTrue(text.startswith("#if DEBUG"),
                                f"{source.name} must be DEBUG-only")
                self.assertIn("#endif", text)

        gallery = (ROOT / "App/StateGalleryView.swift").read_text()
        self.assertTrue(gallery.startswith("#if DEBUG"))
        self.assertIn("BrandLabView()", gallery)

        symbol_lab = (ROOT / "App/BrandLabSymbolSection.swift").read_text()
        for name in ("MemoraPlayfulSymbol", "MemoraPlayfulSymbolInk",
                     "MemoraPlayfulSymbolIvory"):
            self.assertIn(name, symbol_lab)

        # No non-lab app file may reference the comparison artwork or views.
        for folder in (ROOT / "App", ROOT / "Shared",
                       ROOT / "Widget Extension", ROOT / "Share Extension"):
            for source in folder.rglob("*.swift"):
                if source.name.startswith("BrandLab"):
                    continue
                text = source.read_text()
                if text.startswith("#if DEBUG"):
                    continue
                for token in ("MemoraPlayfulSymbol", "MemoraIconCandidate",
                              "MemoraCurrentAppIcon", "BrandLabView",
                              "BrandLabCatalog", "BrandLabColor"):
                    with self.subTest(file=source, token=token):
                        self.assertNotIn(token, text)

    def test_production_tokens_follow_the_adoption(self):
        palette = (ROOT / "App/MemoraPalette.swift").read_text()
        for value in ("background = adaptive(light: 0xFCFBF8, dark: 0x191917)",
                      "secondaryBackground = adaptive(light: 0xF8F5EF, dark: 0x1E1E1B)",
                      "card = adaptive(light: 0xF5F2EB, dark: 0x232320)"):
            self.assertIn(value, palette)

        project = json.loads((ROOT / "Project.json").read_text())
        properties = project["targets"]["Memora"]["info"]["properties"]
        self.assertEqual(properties["UILaunchScreen"]["UIImageName"], "MemoraSymbol")
        self.assertEqual(properties["UILaunchScreen"]["UIColorName"], "MemoraLaunchBackground")

        brand_tokens = (ROOT / "App/MemoraBrandTokens.swift").read_text()
        self.assertIn("symbolWidth: CGFloat = 100", brand_tokens)
        self.assertIn("symbolHeight: CGFloat = 96", brand_tokens)
        self.assertIn("inlineSymbolWidth: CGFloat = 26", brand_tokens)
        self.assertIn("appIconSymbolOccupancy: CGFloat = 0.66", brand_tokens)

    def test_register_counts_and_holds_are_visible(self):
        catalog = (ROOT / "App/BrandLabCatalog.swift").read_text()
        self.assertEqual(catalog.count("Decision(id:"), 30)
        self.assertEqual(catalog.count("ReviewGate(id:"), 8)
        self.assertIn("基準10・選択済み2・候補13・実験2・保留3", catalog)
        lab = "\n".join(source.read_text() for source in LAB_SOURCES)
        for text in ("未承認", "比較候補", "本番移行", "公開"):
            self.assertIn(text, lab)

    def test_archive_and_prototypes_are_not_imported(self):
        for name in ("archive", "reference", "index.html", "latest-studio.png"):
            self.assertFalse((PACK / name).exists(), name)


if __name__ == "__main__":
    unittest.main()

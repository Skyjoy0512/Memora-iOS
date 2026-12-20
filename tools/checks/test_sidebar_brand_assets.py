"""Guard the monochrome brand, launch assets and AppIcon inputs.

Run: python3 -B tools/checks/test_sidebar_brand_assets.py
"""
import json
import struct
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "App/Assets.xcassets"
SVG = "{http://www.w3.org/2000/svg}"
PRODUCTION_SOURCES = [
    ROOT / "App",
    ROOT / "Shared",
    ROOT / "Widget Extension",
    ROOT / "Share Extension",
]


def read(path):
    return (ROOT / path).read_text()


def png_header(path):
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise AssertionError(path)
    width, height, depth, color = struct.unpack(">IIBB", data[16:26])
    return data, width, height, depth, color


class BrandAssetChecks(unittest.TestCase):
    def test_native_symbol_uses_the_exact_monochrome_geometry(self):
        symbol = read("App/MemoraSymbol.swift")
        for contract in (
            "struct MemoraSymbol: View",
            "Canvas { context, size in",
            "path.addRect(rect(0, 0, 50, 120))",
            "path.addRect(rect(70, 0, 50, 120))",
            "path.addRect(rect(144, 0, 120, 50))",
            "path.addRect(rect(144, 70, 120, 50))",
            "path.addRect(rect(288, 0, 50, 120))",
            "path.addRect(rect(358, 0, 50, 120))",
            "path.addEllipse(in: rect(432, 0, 120, 120))",
            "path.addEllipse(in: rect(144, 0, 120, 120))",
            "case .black: .black",
            "case .white: .white",
            "colorScheme == .dark ? .white : .black",
        ):
            self.assertIn(contract, symbol)
        self.assertNotIn('Image("MemoraSymbol")', symbol)

        tokens = read("App/MemoraBrandTokens.swift")
        for value in (
            "symbolWidth: CGFloat = 552",
            "symbolHeight: CGFloat = 120",
            "compactSymbolWidth: CGFloat = 264",
            "compactSymbolHeight: CGFloat = 120",
            "askAIEmptyStateSymbolWidth: CGFloat = 176",
            "inlineSymbolWidth: CGFloat = 28",
            "authSymbolWidth: CGFloat = 184",
            "calendarBadgeSymbolWidth: CGFloat = 40",
            "appIconSymbolOccupancy: CGFloat = 0.60",
            "height(forWidth width: CGFloat)",
            "compactHeight(forWidth width: CGFloat)",
        ):
            self.assertIn(value, tokens)

    def test_launch_symbol_assets_are_light_and_dark_rasters(self):
        folder = ASSETS / "MemoraSymbol.imageset"
        contents = json.loads((folder / "Contents.json").read_text())
        self.assertEqual(len(contents["images"]), 6)
        variants = set()
        for image in contents["images"]:
            scale = int(image["scale"].rstrip("x"))
            data, width, height, depth, color = png_header(folder / image["filename"])
            self.assertEqual((width, height), (184 * scale, 40 * scale))
            self.assertEqual((depth, color), (8, 6), "launch mark keeps alpha")
            variant = image.get("appearances", [{"value": "light"}])[0]["value"]
            variants.add(variant)
        self.assertEqual(variants, {"light", "dark"})

    def test_wordmark_letterforms_are_unchanged(self):
        folder = ASSETS / "MemoraWordmark.imageset"
        contents = json.loads((folder / "Contents.json").read_text())
        self.assertTrue(contents["properties"]["preserves-vector-representation"])
        self.assertEqual(contents["properties"]["template-rendering-intent"], "template")
        self.assertEqual(len(contents["images"]), 1)
        svg = ET.parse(folder / contents["images"][0]["filename"]).getroot()
        self.assertEqual(svg.attrib["width"], "160")
        self.assertAlmostEqual(float(svg.attrib["height"]), 25.197191879218284, places=9)

        wordmark = read("App/MemoraWordmark.swift")
        self.assertIn('Image("MemoraWordmark")', wordmark)
        self.assertIn(".renderingMode(.template)", wordmark)
        self.assertIn("MemoraBrandColor.primary", wordmark)

    def test_app_icon_inputs_are_full_size_opaque_and_monochrome(self):
        folder = ASSETS / "AppIcon.appiconset"
        contents = json.loads((folder / "Contents.json").read_text())
        live = {image["filename"] for image in contents["images"]}
        self.assertEqual(live, {"memora-appicon-light.png", "memora-appicon-dark.png"})
        for name in live:
            data, width, height, depth, color = png_header(folder / name)
            self.assertEqual((width, height, depth), (1024, 1024, 8))
            self.assertEqual(color, 2, "app icons are opaque RGB")
            self.assertNotIn(b"tRNS", data)
        self.assertNotEqual((folder / "memora-appicon-light.png").read_bytes(),
                            (folder / "memora-appicon-dark.png").read_bytes())

        current = ASSETS / "MemoraCurrentAppIcon.imageset"
        for name in live:
            self.assertEqual((current / name).read_bytes(), (folder / name).read_bytes())

        inverted = ASSETS / "MemoraMonoIcon76Light.imageset"
        inverted_contents = json.loads((inverted / "Contents.json").read_text())
        name = inverted_contents["images"][0]["filename"]
        data, width, height, depth, color = png_header(inverted / name)
        self.assertEqual((width, height, depth), (1024, 1024, 8))
        self.assertEqual(color, 2)
        self.assertNotIn(b"tRNS", data)
        self.assertNotEqual((folder / "memora-appicon-light.png").read_bytes(),
                            (inverted / name).read_bytes())

    def test_palette_accent_and_launch_background_are_neutral(self):
        palette = read("App/MemoraPalette.swift")
        for value in (
            "background = adaptive(light: 0xF8F8F8, dark: 0x212121)",
            "card = adaptive(light: 0xFFFFFF, dark: 0x2C2C2C)",
            "textPrimary = adaptive(light: 0x141414, dark: 0xFFFFFF)",
            "actionLabel = adaptive(light: 0xFFFFFF, dark: 0x000000)",
            "danger = adaptive(light: 0xA04335, dark: 0xF0A18E)",
            "warning = adaptive(light: 0x805900, dark: 0xEBC670)",
            "success = adaptive(light: 0x466B48, dark: 0x9BC79A)",
        ):
            self.assertIn(value, palette)

        accent = json.loads((ASSETS / "AccentColor.colorset/Contents.json").read_text())
        light = accent["colors"][0]["color"]["components"]
        dark = accent["colors"][1]["color"]["components"]
        self.assertEqual((light["red"], light["green"], light["blue"]), ("0.000", "0.000", "0.000"))
        self.assertEqual((dark["red"], dark["green"], dark["blue"]), ("1.000", "1.000", "1.000"))

        launch = json.loads((ASSETS / "MemoraLaunchBackground.colorset/Contents.json").read_text())
        light = launch["colors"][0]["color"]["components"]
        dark = launch["colors"][1]["color"]["components"]
        self.assertEqual((light["red"], light["green"], light["blue"]),
                         ("0.9725490196", "0.9725490196", "0.9725490196"))
        self.assertEqual((dark["red"], dark["green"], dark["blue"]),
                         ("0.1294117647", "0.1294117647", "0.1294117647"))

    def test_shared_components_are_wired(self):
        sidebar = read("App/SidebarHeaderView.swift")
        self.assertIn("MemoraWordmark(width: 97)", sidebar)
        self.assertIn("sidebar.logo", sidebar)

        thinking = read("App/ThinkingTraceView.swift")
        self.assertIn("MemoraThinkingIndicator(motion: .still", thinking)
        self.assertTrue((ROOT / "App/MemoraThinkingMotionExampleView.swift").exists())

        answer_bar = read("App/AIResponseActionBar.swift")
        self.assertIn(
            "MemoraSymbol(width: MemoraBrandTokens.inlineSymbolWidth, variant: .compact)",
            answer_bar)

        empty_state = read("App/AgentPromptSuggestionsView.swift")
        self.assertIn("MemoraSymbol(width: MemoraBrandTokens.askAIEmptyStateSymbolWidth)", empty_state)
        self.assertNotIn("MemoraBrandAssemblyMark", empty_state)

        content = read("App/ContentView.swift")
        self.assertNotIn("MemoraLaunchView", content)
        self.assertNotIn("MemoraSplashView", content)
        for removed in ("MemoraLaunchView.swift", "MemoraSplashView.swift",
                        "MemoraSplashTimeline.swift"):
            self.assertFalse((ROOT / "App" / removed).exists(), removed)

        self.assertFalse((ROOT / "App/MemoraBrandAssemblyMark.swift").exists())
        self.assertFalse((ROOT / "App/MemoraBrandMotionData.swift").exists())
        self.assertFalse((ROOT / "App/MemoraBrandMotionPlayer.swift").exists())
        self.assertFalse((ROOT / "App/MemoraLegacyBrandTokens.swift").exists())

    def test_launch_screen_uses_the_symbol_and_matching_canvas(self):
        project = json.loads((ROOT / "Project.json").read_text())
        properties = project["targets"]["Memora"]["info"]["properties"]
        self.assertEqual(properties["UILaunchScreen"]["UIImageName"], "MemoraSymbol")
        self.assertEqual(properties["UILaunchScreen"]["UIColorName"], "MemoraLaunchBackground")

    def test_widget_mark_is_a_monochrome_template(self):
        folder = ROOT / "Widget Extension/Assets.xcassets/MemoraWidgetSymbol.imageset"
        contents = json.loads((folder / "Contents.json").read_text())
        self.assertEqual(contents["properties"]["template-rendering-intent"], "template")
        svg = ET.parse(folder / "memora-widget-symbol.svg").getroot()
        self.assertEqual(svg.attrib["viewBox"], "0 0 264 120")
        circles = list(svg.iter(f"{SVG}circle"))
        rects = list(svg.iter(f"{SVG}rect"))
        self.assertEqual(len(circles), 1)
        self.assertEqual(len(rects), 2)
        self.assertEqual(circles[0].attrib["cx"], "204")
        self.assertEqual(circles[0].attrib["cy"], "60")
        self.assertEqual(circles[0].attrib["r"], "60")
        self.assertEqual(sorted(r.attrib["x"] for r in rects), ["0", "70"])
        self.assertTrue(all(r.attrib["width"] == "50" and r.attrib["height"] == "120" for r in rects))
        groups = list(svg.iter(f"{SVG}g"))
        self.assertEqual(groups[0].attrib["fill"], "#000000")

        brand = read("Widget Extension/MemoraWidgetBrand.swift")
        self.assertIn("0x21 / 255", brand)
        self.assertIn("0xF8 / 255", brand)
        self.assertIn("width * 120 / 264", brand)

    def test_old_four_color_brand_is_not_bundled_or_referenced(self):
        old_assets = [
            *(f"MemoraArtwork{index:02d}.imageset" for index in range(1, 9)),
            "MemoraAssemblyBlock.imageset",
            "MemoraAssemblyFragment.imageset",
            "MemoraAssemblyPeak.imageset",
            "MemoraAssemblyOrb.imageset",
            "MemoraPlayfulSymbol.imageset",
            "MemoraPlayfulSymbolInk.imageset",
            "MemoraPlayfulSymbolIvory.imageset",
            "MemoraLegacySymbol.imageset",
            "MemoraIconCandidate60.imageset",
            "MemoraIconCandidate66.imageset",
            "MemoraIconCandidate72.imageset",
        ]
        for name in old_assets:
            self.assertFalse((ASSETS / name).exists(), name)

        old_tokens = ("416DA5", "668D67", "D8AC45", "C76B51")
        old_names = ("MemoraPlayfulSymbol", "MemoraAssembly", "MemoraArtwork0",
                     "MemoraIconCandidate", "MemoraLegacySymbol")
        for source in PRODUCTION_SOURCES:
            for file in source.rglob("*.swift"):
                if file.name.startswith("BrandLab"):
                    continue
                text = file.read_text()
                if text.lstrip().startswith("#if DEBUG"):
                    continue
                for token in old_tokens:
                    self.assertNotIn(token, text.upper(), f"{file}: {token}")
                for token in old_names:
                    self.assertNotIn(token, text, f"{file}: {token}")


if __name__ == "__main__":
    unittest.main()

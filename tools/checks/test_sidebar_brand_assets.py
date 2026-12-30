"""Guard the hand-drawn brand, launch assets and AppIcon inputs.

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
    def test_native_symbol_uses_the_hand_drawn_mark(self):
        symbol = read("App/MemoraSymbol.swift")
        for contract in (
            "struct MemoraSymbol: View",
            "let text = variant == .full ? MemoraMarkPath.full : MemoraMarkPath.compact",
            "Path(MemoraHandPath.cgPath(text, scale: width / sourceWidth))",
            ".fill(ink, style: FillStyle(eoFill: true))",
            "case .black: .black",
            "case .white: .white",
            "case .automatic: MemoraPalette.textPrimary",
        ):
            self.assertIn(contract, symbol)
        self.assertNotIn("Image(\"MemoraSymbol\")", symbol)
        self.assertNotIn("rect(0, 0, 50, 120)", symbol)

        tokens = read("App/MemoraBrandTokens.swift")
        for value in (
            "static let symbolWidth: CGFloat = MemoraMarkPath.fullSize.width",
            "static let symbolHeight: CGFloat = MemoraMarkPath.fullSize.height",
            "static let compactSymbolWidth: CGFloat = MemoraMarkPath.compactSize.width",
            "static let compactSymbolHeight: CGFloat = MemoraMarkPath.compactSize.height",
            "static let askAIEmptyStateSymbolWidth: CGFloat = 176",
            "static let inlineSymbolWidth: CGFloat = 34",
            "static let authSymbolWidth: CGFloat = 184",
            "static let calendarBadgeSymbolWidth: CGFloat = 40",
            "static let appIconSymbolOccupancy: CGFloat = 0.68",
            "static let wordmarkAspectRatio: CGFloat = 82.440 / 438.120",
            "static func height(forWidth width: CGFloat) -> CGFloat",
            "static func compactHeight(forWidth width: CGFloat) -> CGFloat",
        ):
            self.assertIn(value, tokens)

        mark = read("Shared/MemoraMarkPath.swift")
        self.assertIn("enum MemoraMarkPath", mark)
        self.assertIn("static let fullSize = CGSize(width: 247.85, height: 120.29)", mark)
        self.assertIn("static let compactSize = CGSize(width: 246.95, height: 110.48)", mark)
        self.assertIn("static let line =", mark)
        self.assertIn("static let ring =", mark)
        self.assertIn("static let dot =", mark)

    def test_launch_symbol_assets_are_light_and_dark_rasters(self):
        folder = ASSETS / "MemoraSymbol.imageset"
        contents = json.loads((folder / "Contents.json").read_text())
        self.assertEqual(len(contents["images"]), 6)
        variants = set()
        for image in contents["images"]:
            scale = int(image["scale"].rstrip("x"))
            data, width, height, depth, color = png_header(folder / image["filename"])
            self.assertEqual((width, height), (184 * scale, 89 * scale))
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
        self.assertEqual(svg.attrib["width"], "438.120")
        self.assertAlmostEqual(float(svg.attrib["height"]), 82.440, places=3)

        wordmark = read("App/MemoraWordmark.swift")
        self.assertIn('Image("MemoraWordmark")', wordmark)
        self.assertIn(".renderingMode(.template)", wordmark)
        self.assertIn("MemoraBrandColor.primary", wordmark)
        self.assertIn("width * MemoraBrandTokens.wordmarkAspectRatio", wordmark)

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

        self.assertFalse((ASSETS / "MemoraMonoIcon76Light.imageset").exists())

    def test_palette_accent_and_launch_background_are_neutral_gray(self):
        palette = read("App/MemoraPalette.swift")
        for value in (
            "background = adaptive(light: 0xF2F2F2, dark: 0x2B2B2B)",
            "card = adaptive(light: 0xFFFFFF, dark: 0x353535)",
            "textPrimary = adaptive(light: 0x1A1A1A, dark: 0xF5F5F5)",
            "actionLabel = adaptive(light: 0xFFFFFF, dark: 0x1A1A1A)",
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
                         ("0.9490196078", "0.9490196078", "0.9490196078"))
        self.assertEqual((dark["red"], dark["green"], dark["blue"]),
                         ("0.1686274510", "0.1686274510", "0.1686274510"))

    def test_shared_components_are_wired(self):
        sidebar = read("App/SidebarHeaderView.swift")
        self.assertIn("MemoraSymbol(width: 44, variant: .compact)", sidebar)
        # The sidebar shows the symbol alone; the serif wordmark was removed on purpose.
        self.assertNotIn("MemoraWordmark", sidebar)
        self.assertNotIn('Text("Memora")', sidebar)
        self.assertNotIn("MemoraTypography.screenTitle", sidebar)
        self.assertIn("sidebar.logo", sidebar)

        thinking = read("App/ThinkingTraceView.swift")
        self.assertIn("ConversationStatusLine(label:", thinking)
        self.assertNotIn("MemoraThinkingIndicator", thinking)
        self.assertIn("MemoraWritingMark", read("App/ConversationStatusLine.swift"))
        self.assertIn("MemoraWritingMark", read("App/MemoraThinkingIndicator.swift"))
        self.assertTrue((ROOT / "App/MemoraThinkingMotionExampleView.swift").exists())

        answer_bar = read("App/AIResponseActionBar.swift")
        self.assertIn("MemoraClosingMark(writes: writes)", answer_bar)

        empty_state = read("App/AgentPromptSuggestionsView.swift")
        self.assertIn("MemoraLoopingDrawing(name: \"mark\")", empty_state)
        self.assertIn("MemoraBrandTokens.askAIEmptyStateSymbolWidth", empty_state)
        self.assertNotIn("MemoraIllustration.chat.image", empty_state)
        self.assertNotIn("MemoraBrandAssemblyMark", empty_state)
        empty = read("App/MemoraEmptyState.swift")
        self.assertIn("illustration: illustration", empty)
        self.assertIn("MemoraTonePanel(", empty)
        self.assertIn("MemoraLivingIllustration(illustration: illustration", read("App/MemoraTonePanel.swift"))
        self.assertNotIn("case legacyIcon", empty)
        loading = read("App/MemoraLoadingLabel.swift")
        self.assertIn("MemoraSpinner(size: size, color: color, immediate: immediate)", loading)

        spinner = read("App/MemoraSpinner.swift")
        self.assertIn("MemoraMarkPath.ring", spinner)
        self.assertIn("accessibilityReduceMotion", spinner)
        skeleton = read("App/MemoraSkeleton.swift")
        self.assertIn("MemoraHandwriting.rows", skeleton)
        self.assertIn("accessibilityReduceMotion", skeleton)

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
        self.assertFalse((ROOT / "Shared/MemoraIcon+Lucide.swift").exists())

    def test_launch_screen_uses_the_symbol_and_matching_canvas(self):
        project = json.loads((ROOT / "Project.json").read_text())
        properties = project["targets"]["Memora"]["info"]["properties"]
        self.assertEqual(properties["UILaunchScreen"]["UIImageName"], "MemoraSymbol")
        self.assertEqual(properties["UILaunchScreen"]["UIColorName"], "MemoraLaunchBackground")
        for target in ("Memora", "Memora Widget Extension"):
            self.assertNotIn("UIAppFonts", project["targets"][target]["info"]["properties"])
        self.assertNotIn("LucideSwift", project["packages"])

    def test_widget_mark_is_a_monochrome_template(self):
        folder = ROOT / "Widget Extension/Assets.xcassets/MemoraWidgetSymbol.imageset"
        contents = json.loads((folder / "Contents.json").read_text())
        self.assertEqual(contents["properties"]["template-rendering-intent"], "template")
        svg = ET.parse(folder / "memora-widget-symbol.svg").getroot()
        self.assertEqual(svg.attrib["width"], "246.95")
        self.assertEqual(svg.attrib["height"], "110.48")
        self.assertEqual(svg.attrib["viewBox"], "0 0 246.95 110.48")
        paths = list(svg.iter(f"{SVG}path"))
        self.assertEqual(len(paths), 1)
        self.assertEqual(paths[0].attrib["fill"], "#000000")
        self.assertEqual(paths[0].attrib["fill-rule"], "evenodd")
        self.assertFalse(list(svg.iter(f"{SVG}circle")))
        self.assertFalse(list(svg.iter(f"{SVG}rect")))

        brand = read("Widget Extension/MemoraWidgetBrand.swift")
        self.assertIn("0x2B / 255", brand)
        self.assertIn("0xF2 / 255", brand)
        ink = read("Widget Extension/MemoraWidgetInk.swift")
        self.assertIn("static let heading = Font.headline", ink)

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

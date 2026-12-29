"""Region guards for top-bar controls and row-left icons in visual regression."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

from PIL import Image, ImageDraw


def load_visual_regression():
    path = Path(__file__).with_name("visual_regression.py")
    spec = importlib.util.spec_from_file_location("visual_regression", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


VISUAL = load_visual_regression()
ENTRY = {
    "name": "probe-light-393",
    "widthPoints": 393,
    "pixelThreshold": 12,
    "maxDifferingRatio": 0.002,
    "minSSIM": 0.995,
    "ignoreRegions": [[0, 0, 170, 50]],
}


def base_image():
    image = Image.new("RGB", (393, 852), (242, 242, 242))
    draw = ImageDraw.Draw(image)
    draw.ellipse((16, 59, 60, 103), fill=(255, 255, 255))
    draw.ellipse((34, 77, 42, 85), fill=(26, 26, 26))
    draw.ellipse((34, 150, 42, 158), fill=(26, 26, 26))
    return image


class VisualRegressionRegionChecks(unittest.TestCase):
    def test_identical_candidate_passes_whole_and_regions(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            baseline = root / "baseline.png"
            candidate = root / "candidate.png"
            base_image().save(baseline)
            base_image().save(candidate)
            result = VISUAL.compare_pair(baseline, candidate, ENTRY, None)
            self.assertTrue(result["passed"], result)
            self.assertTrue(result["regions"]["topBar"]["passed"])
            self.assertTrue(result["regions"]["leadingIcons"]["passed"])

    def test_small_top_bar_change_fails_region_even_when_whole_ratio_passes(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            baseline = root / "baseline.png"
            candidate = root / "candidate.png"
            base_image().save(baseline)
            changed = base_image()
            draw = ImageDraw.Draw(changed)
            draw.rectangle((32, 74, 44, 88), fill=(26, 26, 26))
            changed.save(candidate)
            result = VISUAL.compare_pair(baseline, candidate, ENTRY, None)
            self.assertLessEqual(result["differingRatio"], result["maxDifferingRatio"])
            self.assertFalse(result["regions"]["topBar"]["passed"], result["regions"]["topBar"])
            self.assertFalse(result["passed"])

    def test_small_row_left_icon_change_fails_leading_icon_region(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            baseline = root / "baseline.png"
            candidate = root / "candidate.png"
            base_image().save(baseline)
            changed = base_image()
            draw = ImageDraw.Draw(changed)
            draw.rectangle((32, 148, 44, 160), fill=(26, 26, 26))
            changed.save(candidate)
            result = VISUAL.compare_pair(baseline, candidate, ENTRY, None)
            self.assertTrue(result["regions"]["topBar"]["passed"])
            self.assertFalse(result["regions"]["leadingIcons"]["passed"], result["regions"]["leadingIcons"])
            self.assertFalse(result["passed"])



class DarkControlContrastChecks(unittest.TestCase):
    def test_white_control_requires_dark_content_in_dark_baselines(self):
        import importlib.util

        path = Path(__file__).with_name("dark_control_contrast.py")
        spec = importlib.util.spec_from_file_location("dark_control_contrast", path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        # A blank white circle on the dark page reads as an empty white control.
        blank = Image.new("RGB", (393, 852), (43, 43, 43))
        ImageDraw.Draw(blank).ellipse((170, 700, 214, 744), fill=(245, 245, 245))
        blank_controls = module.white_controls(blank)
        self.assertTrue(blank_controls)
        self.assertTrue(any(control["darkPixels"] < module.MIN_DARK_PIXELS for control in blank_controls))

        # A white primary button with a dark label and a white check circle with
        # a dark mark both pass.
        good = Image.new("RGB", (393, 852), (43, 43, 43))
        draw = ImageDraw.Draw(good)
        draw.rounded_rectangle((20, 720, 373, 772), radius=26, fill=(245, 245, 245))
        draw.rectangle((150, 740, 240, 752), fill=(26, 26, 26))
        draw.ellipse((20, 650, 64, 694), fill=(245, 245, 245))
        draw.line((32, 672, 42, 682), fill=(26, 26, 26), width=4)
        draw.line((42, 682, 56, 662), fill=(26, 26, 26), width=4)
        good_controls = module.white_controls(good)
        self.assertTrue(good_controls)
        self.assertTrue(all(control["darkPixels"] >= module.MIN_DARK_PIXELS for control in good_controls))

        # A short white switch track/knob sample must fail even though its
        # height is below the 36pt minimum for primary buttons.
        white_switch = Image.new("RGB", (393, 852), (43, 43, 43))
        ImageDraw.Draw(white_switch).rounded_rectangle((302, 520, 363, 547), radius=14, fill=(248, 248, 248))
        switch_controls = module.white_controls(white_switch)
        self.assertTrue(switch_controls)
        self.assertTrue(any(control.get("kind") == "switchTrack" and control["darkPixels"] < module.MIN_DARK_PIXELS
                            for control in switch_controls), switch_controls)

        # A white knob on a near-white track is also rejected.
        bright_track = Image.new("RGB", (393, 852), (43, 43, 43))
        draw_track = ImageDraw.Draw(bright_track)
        draw_track.rounded_rectangle((302, 518, 353, 549), radius=15, fill=(220, 220, 220))
        draw_track.ellipse((326, 522, 363, 545), fill=(255, 255, 255))
        knob_controls = module.white_controls(bright_track)
        self.assertTrue(knob_controls)
        self.assertTrue(any(control.get("kind") == "switchKnob" for control in knob_controls), knob_controls)

        # Every current dark baseline must pass the same guard.
        checked, failures = module.scan()
        self.assertGreater(checked, 0)
        self.assertEqual(failures, [])


class TitledCaptureAndCoverageChecks(unittest.TestCase):
    def test_visual_e2e_checks_titles_before_saving(self):
        root = Path(__file__).resolve().parents[2]
        helpers = (root / "tests/visual-capture-helpers.ts").read_text()
        self.assertIn("export async function captureTitled", helpers)
        self.assertIn("notCaptured ${name}", helpers)
        self.assertIn("VISUAL_TITLES", helpers)
        for name in ("qa-ask-thinking", "qa-ask-answering"):
            self.assertIn(f"'{name}':", helpers)
        for test_name in ("visual-regression.e2e.ts", "visual-regression-states.e2e.ts", "visual-regression-added.e2e.ts"):
            source = (root / "tests" / test_name).read_text()
            self.assertIn("captureTitled", source)
            self.assertNotIn("app.screenshot(", source)

    def test_missing_capture_is_counted_as_not_captured(self):
        import argparse
        import contextlib
        import io
        import json
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            baseline = root / "baselines" / "probe.png"
            baseline.parent.mkdir()
            base_image().save(baseline)
            manifest = root / "manifest.json"
            manifest.write_text(json.dumps({"baselines": [{
                "name": "qa-probe-light-393", "baseline": "baselines/probe.png",
                "candidateGlob": "**/qa-probe-light.png", "widthPoints": 393,
            }]}))
            captures = root / "captures"
            captures.mkdir()
            report = root / "report.json"
            args = argparse.Namespace(manifest=str(manifest), capture=[f"393={captures}"],
                                      report=str(report), diff_dir=None)
            with contextlib.redirect_stdout(io.StringIO()):
                code = VISUAL.command_compare(args)
            self.assertEqual(code, 1)
            summary = json.loads(report.read_text())["summary"]
            self.assertEqual(summary["notCaptured"], 1)
            self.assertEqual(summary["passed"], 0)
            self.assertEqual(summary["failed"], 0)


if __name__ == "__main__":
    unittest.main()

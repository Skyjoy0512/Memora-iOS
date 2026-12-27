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


if __name__ == "__main__":
    unittest.main()

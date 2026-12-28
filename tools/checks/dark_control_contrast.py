#!/usr/bin/env python3
"""Check dark-mode baselines for white buttons/circles without a visible dark label or mark.

In dark mode primary actions and confirmation circles are filled with near-white
ink, so their label, spinner and checkmark must use a dark colour. This scan
finds compact near-white filled controls and requires enough dark pixels inside
their bounds; a white-on-white regression fails the suite.
"""
from pathlib import Path
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
BASELINES = ROOT / "tools/checks/fixtures/visual-baselines/baselines"
WHITE_MIN = 225
DARK_MAX_LUMA = 120
MIN_DARK_PIXELS = 12


def white_controls(image):
    array = np.asarray(image.convert("RGB"), dtype=np.int16)
    height, width = array.shape[:2]
    white = array.min(axis=2) >= WHITE_MIN
    labels, _ = ndimage.label(white)
    controls = []
    for index, region in enumerate(ndimage.find_objects(labels), 1):
        if region is None:
            continue
        y0, y1 = region[0].start, region[0].stop
        x0, x1 = region[1].start, region[1].stop
        box_h, box_w = y1 - y0, x1 - x0
        # White primary pills are 44-56pt tall; a switch knob is below 36.
        if not (36 <= box_h <= 78 and 36 <= box_w <= min(width - 20, 390)):
            continue
        if x0 <= 2 or y0 <= 2 or x1 >= width - 2 or y1 >= height - 2:
            continue
        component = labels[region] == index
        area = int(component.sum())
        fill = area / float(box_w * box_h)
        if fill < 0.68:
            continue
        box = array[y0:y1, x0:x1]
        # Count dark ink only inside the white shape (including holes cut by
        # its label/mark), not the dark page visible around a round corner.
        shape = ndimage.binary_fill_holes(component)
        saturation = box.max(axis=2) - box.min(axis=2)
        # Brand logo tiles and drawings are colored; the guard targets the
        # monochrome white primary buttons and confirm circles.
        if int(((saturation > 40) & shape).sum()) > 3:
            continue
        dark = int(((box.mean(axis=2) < DARK_MAX_LUMA) & shape).sum())
        controls.append({
            "box": (x0, y0, box_w, box_h),
            "fill": round(fill, 3),
            "darkPixels": dark,
        })
    return controls


def scan(baseline_dir=BASELINES):
    failures = []
    checked = 0
    for path in sorted(Path(baseline_dir).glob("*-dark-*.png")):
        checked += 1
        image = Image.open(path)
        for control in white_controls(image):
            if control["darkPixels"] < MIN_DARK_PIXELS:
                failures.append({"image": path.name, **control})
    return checked, failures


def main():
    checked, failures = scan()
    if failures:
        for failure in failures:
            print(
                f"FAIL {failure['image']} box={failure['box']} "
                f"darkPixels={failure['darkPixels']}"
            )
        return 1
    print(f"dark control contrast: {checked} dark baselines, all white controls have dark content")
    return 0


if __name__ == "__main__":
    sys.exit(main())

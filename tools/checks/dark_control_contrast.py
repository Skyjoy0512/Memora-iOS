#!/usr/bin/env python3
"""Check dark-mode baselines for white controls without a distinguishable label,
mark, or switch track.

In dark mode primary actions and confirmation circles are filled with near-white
ink, so their label, spinner and checkmark must use a dark colour. Switches
also keep a white knob, so the ON track must stay darker than the knob. This
scan finds compact near-white filled controls and switches, requires enough
dark pixels inside a white control, and rejects a small white switch knob whose
surrounding track is also near-white. A white-on-white regression fails.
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
SWITCH_KNOB_MAX_HEIGHT = 36
SWITCH_RING_LUMA = 200
# `pair-off` is a Bluetooth toggle drawing, not a control; its white knob is
# intentionally blank against the dark page. Keep the exemption to that exact
# illustration region so every real button/switch still goes through the guard.
ILLUSTRATION_EXEMPTIONS = {
    ("qa-fix-pair-off-dark-440.png", (163, 360, 45, 45)),
}
# The summary picture gallery is a set of data drawings, not controls: the
# white bar and tile shapes are the values themselves, with their labels beside
# them rather than dark ink inside the shape.
DRAWING_GALLERY_PREFIXES = ("qa-summary-views-", "qa-ax-summary-views-")


def _luma(array):
    return array.mean(axis=2)


def white_controls(image):
    array = np.asarray(image.convert("RGB"), dtype=np.int16)
    height, width = array.shape[:2]
    luma = _luma(array)
    white = array.min(axis=2) >= WHITE_MIN
    labels, _ = ndimage.label(white)
    controls = []
    for index, region in enumerate(ndimage.find_objects(labels), 1):
        if region is None:
            continue
        y0, y1 = region[0].start, region[0].stop
        x0, x1 = region[1].start, region[1].stop
        box_h, box_w = y1 - y0, x1 - x0
        # White primary pills are 44-56pt tall. Switch knobs and whole switch
        # tracks are shorter than 36pt and were previously skipped.
        is_primary = 36 <= box_h <= 78 and 36 <= box_w <= min(width - 20, 390)
        is_switch_pill = (
            12 <= box_h < SWITCH_KNOB_MAX_HEIGHT
            and 30 <= box_w <= min(width - 20, 110)
            and (box_w >= 45 or box_w >= box_h * 1.75)
        )
        is_knob = (
            12 <= box_h < SWITCH_KNOB_MAX_HEIGHT
            and 22 <= box_w < 45
            and box_w < box_h * 1.75
        )
        if not (is_primary or is_switch_pill or is_knob):
            continue
        if x0 <= 2 or y0 <= 2 or x1 >= width - 2 or y1 >= height - 2:
            continue
        component = labels[region] == index
        area = int(component.sum())
        fill = area / float(box_w * box_h)
        if fill < 0.68:
            continue
        # A switch track is a capsule with curved corners; a square-cornered
        # illustration lid or tile is not a switch.
        if is_switch_pill and fill > 0.94:
            continue
        box = array[y0:y1, x0:x1]
        # Count dark ink only inside the white shape (including holes cut by
        # its label/mark), not the dark page visible around a round corner.
        shape = ndimage.binary_fill_holes(component)
        saturation = box.max(axis=2) - box.min(axis=2)
        # Brand logo tiles and drawings are colored; the guard targets the
        # monochrome white primary buttons, confirm circles and switches.
        if int(((saturation > 40) & shape).sum()) > 3:
            continue
        dark = int(((box.mean(axis=2) < DARK_MAX_LUMA) & shape).sum())
        if is_primary or is_switch_pill:
            controls.append({
                "kind": "control" if is_primary else "switchTrack",
                "box": (x0, y0, box_w, box_h),
                "fill": round(fill, 3),
                "darkPixels": dark,
            })
        elif is_knob:
            # A switch knob is white by design. Its surrounding track must be
            # visibly darker; a near-white ring means the track disappeared.
            pad = 2
            ey0, ey1 = max(0, y0 - pad), min(height, y1 + pad)
            ex0, ex1 = max(0, x0 - pad), min(width, x1 + pad)
            expanded = np.zeros((ey1 - ey0, ex1 - ex0), dtype=bool)
            expanded[y0 - ey0:y1 - ey0, x0 - ex0:x1 - ex0] = component
            ring = ndimage.binary_dilation(expanded, iterations=pad) & ~expanded
            ring_luma = _luma(array[ey0:ey1, ex0:ex1])[ring]
            if ring_luma.size and float(np.median(ring_luma)) >= SWITCH_RING_LUMA:
                controls.append({
                    "kind": "switchKnob",
                    "box": (x0, y0, box_w, box_h),
                    "fill": round(fill, 3),
                    "darkPixels": int(ring_luma.size),
                    "ringLuma": round(float(np.median(ring_luma)), 1),
                })
    return controls


def scan(baseline_dir=BASELINES):
    failures = []
    checked = 0
    for path in sorted(Path(baseline_dir).glob("*-dark-*.png")):
        checked += 1
        if path.name.startswith(DRAWING_GALLERY_PREFIXES):
            continue
        image = Image.open(path)
        for control in white_controls(image):
            if (path.name, tuple(control["box"])) in ILLUSTRATION_EXEMPTIONS:
                continue
            if control.get("kind") == "switchKnob":
                if control.get("ringLuma", 0) >= SWITCH_RING_LUMA:
                    failures.append({"image": path.name, **control})
            elif control["darkPixels"] < MIN_DARK_PIXELS:
                failures.append({"image": path.name, **control})
    return checked, failures


def main():
    checked, failures = scan()
    if failures:
        for failure in failures:
            detail = (
                f"ringLuma={failure['ringLuma']}" if failure.get("kind") == "switchKnob"
                else f"darkPixels={failure['darkPixels']}"
            )
            print(
                f"FAIL {failure['image']} kind={failure.get('kind', 'control')} "
                f"box={failure['box']} {detail}"
            )
        return 1
    print(f"dark control contrast: {checked} dark baselines, all white controls and switches have distinct content or tracks")
    return 0


if __name__ == "__main__":
    sys.exit(main())

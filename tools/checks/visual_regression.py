#!/usr/bin/env python3
"""Compare deterministic simulator screenshots against reviewed baselines.

This tool never updates baselines. A baseline is changed only by a reviewer
copying a verified candidate PNG into the baseline directory and updating the
manifest deliberately. Captures stay outside Git; only the small manifest and
approved baseline PNGs are tracked.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops
import numpy as np

try:
    from skimage.metrics import structural_similarity
except ImportError:  # pragma: no cover - host fallback without skimage
    structural_similarity = None

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_MANIFEST = ROOT / "tools/checks/fixtures/visual-baselines/manifest.json"

# Small toolbar or leading-icon substitutions can hide inside the whole-image
# ratio. Compare those two crops on their own as well as the full screen.
REGION_MAX_DIFFERING_RATIO = 0.0015
REGION_MIN_SSIM = 0.995


def load_rgb(path: Path) -> Image.Image:
    return Image.open(path).convert("RGB")


def mask_rectangles(manifest_entry: dict, image: Image.Image) -> list[tuple[int, int, int, int]]:
    width_points = float(manifest_entry.get("widthPoints", 0))
    scale = image.width / width_points if width_points > 0 else 1.0
    rectangles: list[tuple[int, int, int, int]] = []
    top = manifest_entry.get("maskTopPoints", 0)
    if top:
        rectangles.append((0, 0, image.width, min(image.height, round(top * scale))))
    for region in manifest_entry.get("ignoreRegions", []):
        x, y, w, h = (float(value) for value in region)
        left = max(0, min(image.width, round(x * scale)))
        upper = max(0, min(image.height, round(y * scale)))
        right = max(left, min(image.width, round((x + w) * scale)))
        lower = max(upper, min(image.height, round((y + h) * scale)))
        rectangles.append((left, upper, right, lower))
    return rectangles


def region_boxes(entry: dict, image: Image.Image) -> dict[str, tuple[float, float, float, float]]:
    width_points = float(entry.get("widthPoints") or image.width)
    height_points = image.height * width_points / image.width
    if width_points <= 380:
        top_y, top_height = 22.0, 68.0
    elif width_points <= 410:
        top_y, top_height = 48.0, 88.0
    else:
        top_y, top_height = 60.0, 82.0
    body_top = top_y + top_height
    return {
        "topBar": (0.0, top_y, width_points, top_height),
        "leadingIcons": (16.0, body_top, 48.0, max(0.0, height_points - body_top - 96.0)),
    }


def compare_region(
    name: str,
    box_points: tuple[float, float, float, float],
    baseline: np.ndarray,
    candidate: np.ndarray,
    ignored: np.ndarray,
    scale: float,
    entry: dict,
) -> dict:
    x, y, width, height = box_points
    left = max(0, min(baseline.shape[1], round(x * scale)))
    upper = max(0, min(baseline.shape[0], round(y * scale)))
    right = max(left, min(baseline.shape[1], round((x + width) * scale)))
    lower = max(upper, min(baseline.shape[0], round((y + height) * scale)))
    thresholds = entry.get("regionThresholds", {}).get(name, {})
    max_ratio = float(thresholds.get("maxDifferingRatio", REGION_MAX_DIFFERING_RATIO))
    min_ssim = float(thresholds.get("minSSIM", REGION_MIN_SSIM))
    pixel_threshold = int(entry.get("pixelThreshold", 12))
    region_ignored = ignored[upper:lower, left:right]
    base_region = baseline[upper:lower, left:right]
    cand_region = candidate[upper:lower, left:right]
    delta = np.abs(base_region - cand_region)
    changed = (np.max(delta, axis=2) > pixel_threshold) & ~region_ignored
    compared = int((~region_ignored).sum())
    differing = int(changed.sum())
    ratio = differing / compared if compared else 0.0
    if structural_similarity is None:
        score = None
    else:
        gray_base = base_region.mean(axis=2).copy()
        gray_cand = cand_region.mean(axis=2).copy()
        if region_ignored.any():
            fill = float(gray_base[~region_ignored].mean()) if (~region_ignored).any() else 0.0
            gray_base[region_ignored] = fill
            gray_cand[region_ignored] = fill
        score = round(float(structural_similarity(gray_base, gray_cand, data_range=255.0)), 6)
    ratio_ok = ratio <= max_ratio
    ssim_ok = score is None or score >= min_ssim
    return {
        "boxPoints": [x, y, width, height],
        "comparedPixels": compared,
        "differentPixels": differing,
        "differingRatio": round(ratio, 6),
        "maxDifferingRatio": max_ratio,
        "ssim": score,
        "minSSIM": min_ssim,
        "passed": bool(ratio_ok and ssim_ok),
    }


def compare_pair(baseline_path: Path, candidate_path: Path, entry: dict, report_dir: Path) -> dict:
    result = {
        "name": entry["name"],
        "passed": False,
        "baseline": str(baseline_path),
        "candidate": str(candidate_path),
    }
    if not baseline_path.is_file():
        result["error"] = "baselineMissing"
        return result
    if not candidate_path.is_file():
        result["error"] = "candidateMissing"
        return result
    baseline_image = load_rgb(baseline_path)
    candidate_image = load_rgb(candidate_path)
    result["baselinePixels"] = list(baseline_image.size)
    result["candidatePixels"] = list(candidate_image.size)
    if baseline_image.size != candidate_image.size:
        result["error"] = "dimensionMismatch"
        return result

    rectangles = mask_rectangles(entry, baseline_image)
    baseline = np.asarray(baseline_image, dtype=np.int16)
    candidate = np.asarray(candidate_image, dtype=np.int16)
    mask = np.zeros(baseline.shape[:2], dtype=bool)
    for left, upper, right, lower in rectangles:
        mask[upper:lower, left:right] = True
    scale = baseline_image.width / float(entry.get("widthPoints") or baseline_image.width)

    delta = np.abs(baseline - candidate)
    if mask.any():
        delta[mask] = 0
    pixel_threshold = int(entry.get("pixelThreshold", 12))
    changed = np.max(delta, axis=2) > pixel_threshold
    total = int((~mask).sum())
    differing = int(changed.sum())
    ratio = differing / total if total else 0.0
    result["maskedPixels"] = int(mask.sum())
    result["comparedPixels"] = total
    result["differentPixels"] = differing
    result["differingRatio"] = round(ratio, 6)
    result["maxDifferingRatio"] = float(entry.get("maxDifferingRatio", 0.002))

    if structural_similarity is None:
        result["ssim"] = None
        result["minSSIM"] = None
    else:
        gray_baseline = baseline.mean(axis=2)
        gray_candidate = candidate.mean(axis=2)
        if mask.any():
            # Constant-fill masked areas so status-bar time changes do not lower SSIM.
            gray_baseline = gray_baseline.copy()
            gray_candidate = gray_candidate.copy()
            fill = float(gray_baseline[~mask].mean()) if (~mask).any() else 0.0
            gray_baseline[mask] = fill
            gray_candidate[mask] = fill
        score = float(structural_similarity(gray_baseline, gray_candidate, data_range=255.0))
        result["ssim"] = round(score, 6)
        result["minSSIM"] = float(entry.get("minSSIM", 0.995))

    diff_mask = changed.astype(np.uint8) * 255
    if changed.any():
        diff_array = np.zeros_like(baseline, dtype=np.uint8)
        diff_array[..., 0] = np.where(changed, 255, np.minimum(255, np.max(delta, axis=2) * 4)).astype(np.uint8)
        diff_array[..., 1] = np.where(changed, 0, np.minimum(255, baseline.mean(axis=2) * 0.35)).astype(np.uint8)
        diff_array[..., 2] = np.where(changed, 0, np.minimum(255, baseline.mean(axis=2) * 0.35)).astype(np.uint8)
        diff_image = Image.fromarray(diff_array)
    else:
        diff_image = ImageChops.difference(baseline_image, candidate_image)
    if report_dir is not None:
        report_dir.mkdir(parents=True, exist_ok=True)
        diff_image.save(report_dir / f"{entry['name']}-diff.png")
        Image.fromarray(diff_mask).save(report_dir / f"{entry['name']}-changed.png")

    ratio_ok = ratio <= result["maxDifferingRatio"]
    ssim_ok = result["ssim"] is None or result["ssim"] >= result["minSSIM"]
    regions = {
        name: compare_region(name, box, baseline, candidate, mask, scale, entry)
        for name, box in region_boxes(entry, baseline_image).items()
    }
    result["regions"] = regions
    regions_ok = all(region["passed"] for region in regions.values())
    result["passed"] = bool(ratio_ok and ssim_ok and regions_ok)
    return result


def find_candidate(capture_root: Path, entry: dict) -> Path | None:
    pattern = entry.get("candidateGlob")
    if pattern:
        matches = sorted(capture_root.glob(pattern))
    else:
        matches = sorted(capture_root.rglob("*" + entry["name"] + ".png"))
    if len(matches) != 1:
        return None
    return matches[0]


def command_compare(args: argparse.Namespace) -> int:
    manifest_path = Path(args.manifest).expanduser().resolve()
    manifest = json.loads(manifest_path.read_text())
    captures: dict[str, Path] = {}
    for value in args.capture:
        if "=" not in value:
            raise SystemExit(f"--capture expects WIDTH=DIR, got {value!r}")
        width, directory = value.split("=", 1)
        captures[width.strip()] = Path(directory).expanduser().resolve()
    report_path = Path(args.report).expanduser().resolve() if args.report else None
    diff_dir = Path(args.diff_dir).expanduser().resolve() if args.diff_dir else None
    if report_path is not None and (report_path == ROOT or ROOT in report_path.parents):
        raise SystemExit("Visual regression reports must stay outside the repository")

    if not captures:
        raise SystemExit("At least one --capture WIDTH=DIR is required")
    baseline_root = manifest_path.parent
    results = []
    for entry in manifest["baselines"]:
        width_key = str(entry.get("widthPoints", "default"))
        capture_root = captures.get(width_key) or captures.get("default")
        if capture_root is None:
            # Scope selection: Standard compares the available device width;
            # Full supplies every required width explicitly.
            results.append({
                "name": entry["name"],
                "passed": True,
                "captured": False,
                "skipped": True,
                "status": "skipped",
                "reason": f"capture width {width_key} not requested",
            })
            continue
        candidate = find_candidate(capture_root, entry)
        if candidate is None:
            results.append({
                "name": entry["name"],
                "passed": False,
                "captured": False,
                "status": "notCaptured",
                "error": "candidateGlobDidNotMatchExactlyOnce",
                "captureRoot": str(capture_root),
            })
            continue
        baseline = (baseline_root / entry["baseline"]).resolve()
        if baseline_root not in baseline.parents:
            raise SystemExit(f"Baseline path escapes manifest directory: {entry['baseline']}")
        result = compare_pair(baseline, candidate, entry, diff_dir)
        result["captured"] = True
        result["status"] = "passed" if result["passed"] else "failed"
        results.append(result)

    report = {
        "schemaVersion": 1,
        "manifest": str(manifest_path),
        "baselines": results,
        "summary": {
            "total": len(results),
            "passed": sum(1 for item in results if item.get("status") == "passed"),
            "failed": sum(1 for item in results if item.get("status") == "failed"),
            "notCaptured": sum(1 for item in results if item.get("status") == "notCaptured"),
            "skipped": sum(1 for item in results if item.get("status") == "skipped"),
        },
    }
    output = json.dumps(report, ensure_ascii=False, indent=2)
    if report_path is not None:
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(output + "\n")
    print(output)
    if report["summary"]["passed"] == 0:
        return 1
    return 0 if report["summary"]["failed"] == 0 and report["summary"]["notCaptured"] == 0 else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    compare = sub.add_parser("compare", help="compare captured screenshots with reviewed baselines")
    compare.add_argument("--manifest", default=str(DEFAULT_MANIFEST))
    compare.add_argument("--capture", action="append", default=[], metavar="WIDTH=DIR",
                         help="capture directory for a device width in points; repeat per width")
    compare.add_argument("--report", default=None, help="external JSON report path")
    compare.add_argument("--diff-dir", default=None, help="external directory for diff PNGs")
    args = parser.parse_args()
    if args.command == "compare":
        return command_compare(args)
    return 2


if __name__ == "__main__":
    sys.exit(main())

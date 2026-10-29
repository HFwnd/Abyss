#!/usr/bin/env python3
"""Crop the Shaia sprite set to a fixed 192x160 canvas.

Usage (run from the project root, keep source paths outside the repo):
    python tools/crop_shaia.py \
        --src "C:/AAA/001/ruin_runners_shaia/sprites/shaia" \
        --dst "art_source/derived/shaia_192x160" \
        --box 36,96,228,256

The crop origin is fixed for every 256x256 frame so the character never
jitters between animations. Non-256 frames (icons, misc effects) are copied
as-is and listed in the report.
"""

import argparse
import json
import shutil
from pathlib import Path

from PIL import Image

ALPHA_THRESHOLD = 16


def content_bbox(img: Image.Image):
    """Bounding box of pixels whose alpha is above the noise threshold."""
    alpha = img.getchannel("A").point(lambda v: 255 if v > ALPHA_THRESHOLD else 0)
    return alpha.getbbox()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", required=True, type=Path)
    parser.add_argument("--dst", required=True, type=Path)
    parser.add_argument(
        "--box",
        default="36,96,228,256",
        help="left,top,right,bottom crop box; size must match the canvas",
    )
    args = parser.parse_args()

    box = tuple(int(v) for v in args.box.split(","))
    if len(box) != 4 or box[2] <= box[0] or box[3] <= box[1]:
        raise SystemExit("--box must be 'left,top,right,bottom'")

    src = args.src.resolve()
    dst = args.dst.resolve()
    if not src.is_dir():
        raise SystemExit(f"source not found: {src}")

    dst.mkdir(parents=True, exist_ok=True)

    cropped = copied = skipped = 0
    clipped = []
    size_counts = {}

    for path in sorted(src.rglob("*")):
        if path.is_dir() or path.name.startswith(".DS_Store"):
            continue
        rel = path.relative_to(src)
        out = dst / rel
        out.parent.mkdir(parents=True, exist_ok=True)

        if path.suffix.lower() != ".png":
            # Keep editable sources (e.g. the one .aseprite file) out of the
            # derived tree; they live next to the original.
            skipped += 1
            continue

        img = Image.open(path).convert("RGBA")
        size_counts[str(img.size)] = size_counts.get(str(img.size), 0) + 1

        if img.size == (256, 256):
            bbox = content_bbox(img)
            if bbox:
                overflow = (
                    max(0, box[0] - bbox[0])
                    + max(0, bbox[2] - box[2])
                    + max(0, box[1] - bbox[1])
                    + max(0, bbox[3] - box[3])
                )
                if overflow:
                    clipped.append(
                        {
                            "file": str(rel).replace("\\", "/"),
                            "bbox": bbox,
                            "overflow_px": overflow,
                        }
                    )
            img.crop(box).save(out)
            cropped += 1
        else:
            # Small icons / misc pieces already fit; copy without resampling.
            shutil.copyfile(path, out)
            copied += 1

    report = {
        "source": str(src),
        "output": str(dst),
        "crop_box": box,
        "canvas": [box[2] - box[0], box[3] - box[1]],
        "cropped_256": cropped,
        "copied_other_sizes": copied,
        "skipped_non_png": skipped,
        "source_size_counts": size_counts,
        "clipped_frames": clipped,
        "clipped_count": len(clipped),
    }
    (dst / "_crop_report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8"
    )

    print(f"cropped: {cropped}, copied: {copied}, skipped: {skipped}")
    print(f"clipped frames: {len(clipped)} (decorative arcs / VFX to review)")
    print(f"output: {dst}")


if __name__ == "__main__":
    main()

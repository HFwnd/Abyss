#!/usr/bin/env python3
"""QA gate for pixel-art frames: canvas, feet baseline, 2x2 grain, palette.

Example:
    python tools/check_frames.py \
        --src "art_source/derived/shaia_192x192" \
        --expect-size 192x192 \
        --expect-feet 181 --feet-tolerance 12
"""

import argparse
import json
from pathlib import Path

from PIL import Image

ALPHA_THRESHOLD = 16


def analyse(path: Path, expect_size):
    img = Image.open(path).convert("RGBA")
    w, h = img.size
    alpha = img.getchannel("A").point(lambda v: 255 if v > ALPHA_THRESHOLD else 0)
    bbox = alpha.getbbox()
    if not bbox:
        return {"file": path.name, "error": "empty"}

    px = img.load()
    blocks = uniform = 0
    for y in range(0, h - 1, 2):
        for x in range(0, w - 1, 2):
            a, b, c, d = px[x, y], px[x + 1, y], px[x, y + 1], px[x + 1, y + 1]
            if a[3] == b[3] == c[3] == d[3] == 0:
                continue
            blocks += 1
            if a == b == c == d:
                uniform += 1

    colors = {px[x, y] for y in range(h) for x in range(w) if px[x, y][3] > ALPHA_THRESHOLD}

    return {
        "file": path.name,
        "size_ok": expect_size is None or (w, h) == expect_size,
        "width": w,
        "height": h,
        "bbox": list(bbox),
        "feet_y": bbox[3] - 1,
        "grain_2x2": round(uniform / blocks, 3) if blocks else 1.0,
        "colors": len(colors),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", required=True, type=Path)
    parser.add_argument("--expect-size", default=None, help="WxH, e.g. 192x192")
    parser.add_argument("--expect-feet", type=int, default=None)
    parser.add_argument("--feet-tolerance", type=int, default=8)
    parser.add_argument("--min-grain", type=float, default=0.26,
                        help="content 2x2 uniform ratio floor; Shaia baseline median is 0.339")
    parser.add_argument("--json-out", type=Path, default=None)
    args = parser.parse_args()

    expect_size = None
    if args.expect_size:
        expect_size = tuple(int(v) for v in args.expect_size.lower().split("x"))

    files = sorted(p for p in args.src.resolve().rglob("*.png") if not p.name.startswith("_"))
    results = []
    for path in files:
        row = analyse(path, expect_size)
        row["name"] = str(path.relative_to(args.src.resolve())).replace("\\", "/")
        if "error" not in row:
            row["size_ok"] = row["size_ok"]
            row["grain_ok"] = row["grain_2x2"] >= args.min_grain
            if args.expect_feet is not None:
                row["feet_ok"] = abs(row["feet_y"] - args.expect_feet) <= args.feet_tolerance
            else:
                row["feet_ok"] = None
        results.append(row)

    bad_size = [r for r in results if r.get("size_ok") is False]
    bad_grain = [r for r in results if r.get("grain_ok") is False]
    bad_feet = [r for r in results if r.get("feet_ok") is False]

    print(f"frames: {len(results)}")
    print(f"size mismatches: {len(bad_size)}")
    print(f"grain below {args.min_grain}: {len(bad_grain)}")
    if args.expect_feet is not None:
        print(f"feet outside ±{args.feet_tolerance} of {args.expect_feet}: {len(bad_feet)}")
    for label, rows in (("SIZE", bad_size), ("GRAIN", bad_grain), ("FEET", bad_feet)):
        for r in rows[:8]:
            print(f"  {label} {r['name']} size={r.get('width')}x{r.get('height')} "
                  f"feet={r.get('feet_y')} grain={r.get('grain_2x2')}")

    if args.json_out:
        args.json_out.write_text(
            json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8"
        )
        print("wrote", args.json_out)


if __name__ == "__main__":
    main()

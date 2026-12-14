#!/usr/bin/env python3
"""用高分辨率概念原图重建成 256 定稿，保留自然五官。

`port_256_manifest.csv` 记录了每张三视图的缩放与落点；本脚本把 896×1344
原始图按同样变换缩到 256，复用现有定稿的 alpha，再做 32 色量化。
这样脸部是按原始五官自然缩小，而不是在 256 上手工点像素。

用法（从项目根运行）：
  python tools/rebuild_concept_from_hires.py
"""
from __future__ import annotations

import csv
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CONCEPT = ROOT / "art_source" / "concept"
FINAL = CONCEPT / "final"
MANIFEST = CONCEPT / "port_256_manifest.csv"


def rebuild(source: Path, alpha_source: Path, out: Path, scale: float,
            paste_x: int, paste_y: int, colors: int) -> None:
    hi = cv2.imread(str(source), cv2.IMREAD_COLOR)
    if hi is None:
        raise SystemExit(f"读不到原图: {source}")
    alpha = np.array(Image.open(alpha_source).convert("RGBA"))[:, :, 3]
    matrix = np.float32([[scale, 0, paste_x], [0, scale, paste_y]])
    warped = cv2.warpAffine(hi, matrix, (256, 256), flags=cv2.INTER_AREA)
    rgb = cv2.cvtColor(warped, cv2.COLOR_BGR2RGB)
    rgba = np.dstack([rgb, alpha])
    image = Image.fromarray(rgba, "RGBA")

    quant = image.convert("RGB").quantize(
        colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE
    )
    arr = np.dstack([np.array(quant.convert("RGB")), alpha])
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(arr, "RGBA").save(out)
    print(f"rebuild {out.name} <- {source.name} scale={scale} offset=({paste_x},{paste_y})")


def main() -> None:
    rows = list(csv.DictReader(MANIFEST.open(encoding="utf-8-sig")))
    for row in rows:
        source = CONCEPT / row["source"]
        alpha_source = FINAL / row["file"].replace("final/", "")
        out = FINAL / (Path(row["file"]).stem + "_hires_256.png")
        rebuild(
            source,
            alpha_source,
            out,
            float(row["scale"]),
            int(row["paste_x"]),
            int(row["paste_y"]),
            int(row["clean_colors"]),
        )


if __name__ == "__main__":
    main()

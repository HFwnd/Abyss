#!/usr/bin/env python3
"""把 ComfyUI / MOSS 生成的单张角色图处理成 256×256 游戏内精灵。

流程：
  1. 边界色抠底 + 最大连通域（去掉背景与文字）；
  2. 可选水平翻转，统一朝右；
  3. 按目标总高缩放，并压出 2px 块；
  4. 32 色量化 + alpha 二值化；
  5. 以脚底/腿部质心对齐锚点 x，脚底最低像素对齐 feet_y。

用法（从项目根运行）：
  python tools/build_moss_sprite.py <raw.png> <out.png> \
      --target-height 128 --max-width 180 --anchor-x 132 --feet-y 245

注意：输出是占位/关键帧候选；正式帧仍需手绘清理。
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_m0_comfy_assets as g  # noqa: E402


def add_red_fuller(image: Image.Image) -> Image.Image:
    """沿最大亮色连通域（剑刃）中线画 1px 红血槽。"""
    arr = np.array(image)
    r, g, b, a = (arr[:, :, i].astype(int) for i in range(4))
    bright = ((r > 110) & (g > 110) & (b > 110) & (a > 0)).astype(np.uint8)
    bright[:150, :] = 0
    bright[:, :95] = 0
    count, labels, stats, _ = cv2.connectedComponentsWithStats(bright, connectivity=8)
    if count <= 1:
        return image
    idx = max(range(1, count), key=lambda i: stats[i, cv2.CC_STAT_AREA])
    x0, w = stats[idx, cv2.CC_STAT_LEFT], stats[idx, cv2.CC_STAT_WIDTH]
    blade = labels == idx
    for x in range(x0, x0 + w):
        ys = np.where(blade[:, x])[0]
        if len(ys) > 4:
            arr[int(np.median(ys)), x, :3] = (168, 50, 58)
    return Image.fromarray(arr, "RGBA")


def build(
    raw: Path,
    out: Path,
    target_height: int,
    max_width: int,
    anchor_x: int,
    feet_y: int,
    colors: int,
    tolerance: float,
    flip: bool,
    red_fuller: bool,
) -> Image.Image:
    image = Image.open(raw).convert("RGBA")
    if flip:
        image = image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    image = g.key_background(image, tolerance)
    image = g.keep_largest(image)
    image = g.fit_sprite(image, max_width, target_height)

    arr = np.array(image)
    quant = Image.fromarray(arr[:, :, :3]).quantize(
        colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE
    )
    alpha = (arr[:, :, 3] > 128).astype(np.uint8) * 255
    image = Image.fromarray(np.dstack([np.array(quant.convert("RGB")), alpha]), "RGBA")

    bbox = image.getchannel("A").getbbox()
    if not bbox:
        raise SystemExit(f"空图: {raw}")
    aarr = np.array(image)[:, :, 3]
    xs = np.where(aarr[int(bbox[3] * 0.8):, :] > 0)[1]
    cx = float(xs.mean()) if len(xs) else image.width / 2.0
    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    canvas.alpha_composite(image, (int(round(anchor_x - cx)), feet_y - bbox[3]))
    if red_fuller:
        canvas = add_red_fuller(canvas)
    return canvas


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("raw", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--target-height", type=int, default=128)
    parser.add_argument("--max-width", type=int, default=180)
    parser.add_argument("--anchor-x", type=int, default=132)
    parser.add_argument("--feet-y", type=int, default=245)
    parser.add_argument("--colors", type=int, default=32)
    parser.add_argument("--tolerance", type=float, default=42.0)
    parser.add_argument("--flip", action="store_true")
    parser.add_argument("--red-fuller", action="store_true",
                        help="沿剑刃最大亮色连通域画 1px 红血槽（绋用）")
    args = parser.parse_args()

    frame = build(
        args.raw,
        args.out,
        args.target_height,
        args.max_width,
        args.anchor_x,
        args.feet_y,
        args.colors,
        args.tolerance,
        args.flip,
        args.red_fuller,
    )
    args.out.parent.mkdir(parents=True, exist_ok=True)
    frame.save(args.out)
    print(
        f"out: {args.out} bbox={frame.getchannel('A').getbbox()} "
        f"colors={len({frame.getpixel((x, y))[:3] for y in range(256) for x in range(256) if frame.getpixel((x, y))[3] > 0})}"
    )


if __name__ == "__main__":
    main()

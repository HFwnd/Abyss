#!/usr/bin/env python3
"""把概念图压成 2px 块关键帧，头部保留 1px 细节。

用途：从 `art_source/concept/final/` 的三视图生成逐帧重绘前的关键帧候选。
方法：
  0. 可选 --target-height：按 (anchor_x, feet_y) 缩放人物到目标高度；
  1. 全图量化到 N 色（默认 32，MEDIANCUT，无抖动），alpha 二值化；
  2. 身体/武器按 2×2 取众数降采样，再 2× 最近邻放大；
  3. 头部矩形从量化图按 1px 保留，贴回画布；
  4. 输出 256×256，脚底最低像素对齐回原图。

注意：这是关键帧候选，不是正式逐帧素材；边界与零星像素仍需手绘清理。

用法（从项目根运行）：
  python tools/build_2px_keyframe.py \
      art_source/concept/final/ch01_fei_concept_side_256.png \
      art_source/concept/final/keyframes/ch01_fei_idle_side_256.png \
      --head-box 108,44,170,100

  # 游戏内尺度：总高 128 px
  python tools/build_2px_keyframe.py \
      art_source/concept/final/ch01_fei_concept_side_256.png \
      art_source/concept/final/keyframes/ch01_fei_idle_ingame_256.png \
      --head-box 108,44,170,100 --target-height 128
"""
from __future__ import annotations

import argparse
from collections import Counter
from pathlib import Path

from PIL import Image

ALPHA_MIN = 8
ALPHA_BINARY = 128
DEFAULT_ANCHOR_X = 132
DEFAULT_FEET_Y = 245


def parse_box(text: str) -> tuple[int, int, int, int]:
    values = tuple(int(v) for v in text.split(","))
    if len(values) != 4:
        raise argparse.ArgumentTypeError("head-box 需要 x1,y1,x2,y2")
    return values


def quantized_rgba(src: Image.Image, colors: int, alpha_threshold: int = ALPHA_BINARY) -> Image.Image:
    """RGB 量化后把 alpha 二值化，避免缩放产生半透明糊边。"""
    rgb = src.convert("RGB").quantize(
        colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE
    )
    quantized = rgb.convert("RGBA")
    qpx = quantized.load()
    src_px = src.load()
    for y in range(src.height):
        for x in range(src.width):
            alpha = src_px[x, y][3]
            if alpha <= alpha_threshold:
                qpx[x, y] = (0, 0, 0, 0)
            else:
                qpx[x, y] = (*qpx[x, y][:3], 255)
    return quantized


def mode_downsample(src: Image.Image, factor: int) -> Image.Image:
    """每 factor×factor 块取出现最多的不透明颜色；全透明块保持透明。"""
    w, h = src.size
    out = Image.new("RGBA", (w // factor, h // factor), (0, 0, 0, 0))
    src_px = src.load()
    out_px = out.load()
    for by in range(out.height):
        for bx in range(out.width):
            block = [
                src_px[bx * factor + i, by * factor + j]
                for j in range(factor)
                for i in range(factor)
                if src_px[bx * factor + i, by * factor + j][3] > ALPHA_MIN
            ]
            if block:
                out_px[bx, by] = Counter(block).most_common(1)[0][0]
    return out


def scale_to_height(
    src: Image.Image, target_height: int, anchor_x: int, feet_y: int
) -> tuple[Image.Image, float, tuple[int, int]]:
    """以 (anchor_x, feet_y) 为中心缩放到目标人物总高；返回画布、比例与偏移。"""
    bbox = src.getchannel("A").getbbox()
    if not bbox:
        return src, 1.0, (0, 0)
    scale = target_height / float(bbox[3] - bbox[1])
    resized = src.resize(
        (round(src.width * scale), round(src.height * scale)), Image.Resampling.LANCZOS
    )
    ox = round(anchor_x - anchor_x * scale)
    oy = round(feet_y - feet_y * scale)
    canvas = Image.new("RGBA", src.size, (0, 0, 0, 0))
    canvas.alpha_composite(resized, (ox, oy))
    return canvas, scale, (ox, oy)


def transform_box(
    box: tuple[int, int, int, int], scale: float, offset: tuple[int, int]
) -> tuple[int, int, int, int]:
    x1, y1, x2, y2 = box
    return (
        round(offset[0] + x1 * scale),
        round(offset[1] + y1 * scale),
        round(offset[0] + x2 * scale),
        round(offset[1] + y2 * scale),
    )


def build(
    src: Image.Image,
    colors: int,
    head_box: tuple[int, int, int, int],
    target_height: int | None = None,
    anchor_x: int = DEFAULT_ANCHOR_X,
    feet_y: int = DEFAULT_FEET_Y,
    alpha_threshold: int = ALPHA_BINARY,
) -> Image.Image:
    base = src
    scale = 1.0
    offset = (0, 0)
    if target_height:
        base, scale, offset = scale_to_height(src, target_height, anchor_x, feet_y)
        head_box = transform_box(head_box, scale, offset)

    quantized = quantized_rgba(base, colors, alpha_threshold)
    body = mode_downsample(quantized, 2).resize(base.size, Image.Resampling.NEAREST)
    x1, y1, x2, y2 = head_box
    body.paste((0, 0, 0, 0), (x1, y1, x2, y2))
    body.alpha_composite(quantized.crop((x1, y1, x2, y2)), (x1, y1))
    return align_feet(body, src)


def align_feet(frame: Image.Image, src: Image.Image) -> Image.Image:
    """只做纵向对齐，把最低像素对齐回原图；横向保持锚点缩放结果。"""
    src_bbox = src.getchannel("A").getbbox()
    out_bbox = frame.getchannel("A").getbbox()
    if not src_bbox or not out_bbox:
        return frame
    dy = src_bbox[3] - out_bbox[3]
    if dy == 0:
        return frame
    shifted = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    shifted.alpha_composite(frame, (0, dy))
    return shifted


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("src", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--head-box", required=True, type=parse_box)
    parser.add_argument("--colors", type=int, default=32)
    parser.add_argument("--target-height", type=int, default=None,
                        help="缩放到该人物总高后再 2px 化；省略则保持概念图尺寸")
    parser.add_argument("--anchor-x", type=int, default=DEFAULT_ANCHOR_X)
    parser.add_argument("--feet-y", type=int, default=DEFAULT_FEET_Y)
    parser.add_argument("--alpha-threshold", type=int, default=ALPHA_BINARY,
                        help="alpha 二值化阈值；越低保留越多半透明边缘")
    args = parser.parse_args()

    image = Image.open(args.src).convert("RGBA")
    frame = build(
        image,
        args.colors,
        args.head_box,
        args.target_height,
        args.anchor_x,
        args.feet_y,
        args.alpha_threshold,
    )
    args.out.parent.mkdir(parents=True, exist_ok=True)
    frame.save(args.out)

    bbox = frame.getchannel("A").getbbox()
    opaque = {frame.getpixel((x, y))[:3] for y in range(frame.height) for x in range(frame.width)
              if frame.getpixel((x, y))[3] > ALPHA_MIN}
    print(f"out: {args.out} size={frame.size} bbox={bbox} colors={len(opaque)}")


if __name__ == "__main__":
    main()

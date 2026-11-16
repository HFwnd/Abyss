#!/usr/bin/env python3
"""把 256 概念图直接缩小成游戏内关键帧（不做 2px 块化）。

与 build_2px_keyframe 的区别：
  - 不做 2×2 众数降采样，输出是更细的 1px 像素；
  - 可选 nearest / box / lanczos 重采样，默认 nearest（五官最清楚）；
  - 可选轻度锐化、1px 深色外描边与方向性 rim（上/左浅、下/右深）。

用法（从项目根运行）：
  python tools/build_direct_keyframe.py \
      art_source/concept/final/ch01_fei_concept_side_refined_256.png \
      art_source/concept/final/keyframes/ch01_fei_idle_direct_256.png \
      --target-height 128 --resample nearest
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ALPHA_BINARY = 128
DEFAULT_ANCHOR_X = 132
DEFAULT_FEET_Y = 245

RESAMPLE = {
    "nearest": Image.Resampling.NEAREST,
    "box": Image.Resampling.BOX,
    "lanczos": Image.Resampling.LANCZOS,
}


def build(
    src: Image.Image,
    target_height: int,
    anchor_x: int,
    feet_y: int,
    resample: str,
    colors: int,
    sharpen: bool,
    outline: bool,
    rim: bool,
) -> Image.Image:
    bbox = src.getchannel("A").getbbox()
    if not bbox:
        raise SystemExit("空图")
    scale = target_height / float(bbox[3] - bbox[1])
    resized = src.resize(
        (round(src.width * scale), round(src.height * scale)), RESAMPLE[resample]
    )
    canvas = Image.new("RGBA", src.size, (0, 0, 0, 0))
    canvas.alpha_composite(resized, (round(anchor_x - anchor_x * scale), round(feet_y - feet_y * scale)))

    if sharpen:
        sharp = canvas.convert("RGB").filter(
            ImageFilter.UnsharpMask(radius=1.0, percent=80, threshold=2)
        ).convert("RGBA")
        sharp.putalpha(canvas.getchannel("A"))
        canvas = sharp

    arr = np.array(canvas)
    quant = Image.fromarray(arr[:, :, :3]).quantize(
        colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE
    )
    alpha = (arr[:, :, 3] > ALPHA_BINARY).astype(np.uint8) * 255
    frame = Image.fromarray(np.dstack([np.array(quant.convert("RGB")), alpha]), "RGBA")

    if outline:
        mask = frame.getchannel("A").point(lambda v: 255 if v else 0)
        dilated = mask.filter(ImageFilter.MaxFilter(3))
        rim = Image.new("RGBA", frame.size, (0, 0, 0, 0))
        rp = rim.load()
        mp = mask.load()
        dp = dilated.load()
        for y in range(frame.height):
            for x in range(frame.width):
                if dp[x, y] > 0 and mp[x, y] == 0:
                    rp[x, y] = (20, 16, 20, 255)
        rim.alpha_composite(frame)
        frame = rim

    if rim:
        mask = frame.getchannel("A").point(lambda v: 255 if v else 0)
        dilated = mask.filter(ImageFilter.MaxFilter(3))
        mp = mask.load()
        dp = dilated.load()
        rim_img = Image.new("RGBA", frame.size, (0, 0, 0, 0))
        rp = rim_img.load()
        light, dark = (154, 168, 186, 255), (20, 16, 20, 255)
        for y in range(frame.height):
            for x in range(frame.width):
                if not dp[x, y] or mp[x, y]:
                    continue
                below = mp[x, y + 1] if y + 1 < frame.height else 0
                right = mp[x + 1, y] if x + 1 < frame.width else 0
                above = mp[x, y - 1] if y - 1 >= 0 else 0
                left = mp[x - 1, y] if x - 1 >= 0 else 0
                if below or right:
                    rp[x, y] = light
                elif above or left:
                    rp[x, y] = dark
        rim_img.alpha_composite(frame)
        frame = rim_img
    return frame


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("src", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--target-height", type=int, default=128)
    parser.add_argument("--anchor-x", type=int, default=DEFAULT_ANCHOR_X)
    parser.add_argument("--feet-y", type=int, default=DEFAULT_FEET_Y)
    parser.add_argument("--resample", choices=RESAMPLE.keys(), default="nearest")
    parser.add_argument("--colors", type=int, default=32)
    parser.add_argument("--sharpen", action="store_true")
    parser.add_argument("--outline", action="store_true")
    parser.add_argument("--rim", action="store_true",
                        help="上/左加 1px 浅色轮廓、下/右加深色轮廓，提升暗背景可读性")
    args = parser.parse_args()

    image = Image.open(args.src).convert("RGBA")
    frame = build(
        image,
        args.target_height,
        args.anchor_x,
        args.feet_y,
        args.resample,
        args.colors,
        args.sharpen,
        args.outline,
        args.rim,
    )
    args.out.parent.mkdir(parents=True, exist_ok=True)
    frame.save(args.out)
    opaque = {frame.getpixel((x, y))[:3] for y in range(frame.height) for x in range(frame.width)
              if frame.getpixel((x, y))[3] > 0}
    print(f"out: {args.out} bbox={frame.getchannel('A').getbbox()} colors={len(opaque)}")


if __name__ == "__main__":
    main()

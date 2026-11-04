#!/usr/bin/env python3
"""把 ComfyUI 出的 384 重绘结果转成合规的 192 像素帧。

ComfyUI 的 IMAGE 是 RGB 三通道，alpha 会在 VAEDecode/SaveImage 里丢掉；
SDXL 动漫模型出的是连续渐变插画（几千色），而像素风要求固定 24-32 色。
所以要在 python 侧补四件事（对应 docs/AI改造流程_v1.md §2、§4、§5）：

  1. alpha 回贴    —— 从原始 src_384 取 alpha，非角色区域强制透明
  2. 最近邻降采样  —— 384 → 192（--block2x 时生成内容再走 96 → 192，压出 2x2 像素块）
  3. 调色板对齐    —— 把生成内容的颜色**映射到基线帧自己的调色板**（--palette-from），
                      这样整帧色数 ≤ 基线色数，风格与角色原有配色一致，不会新长出几百色
  4. 遮罩内合成    —— 只把遮罩区（白）换成生成结果，遮罩外一律保留基线原像素
                      （§4「未遮罩区保持 100% 原像素」是硬要求，所以量化后必须按遮罩合成）

用法：
  python tools/post_ai_frame.py --gen <生成图384.png> --src <src_384.png> --out <输出192.png>
                                [--mask <遮罩.png>] [--palette-from <基线192.png>]
                                [--colors 32] [--block2x] [--dither]
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image

TARGET = 192


def load_rgba(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def build_palette(img: Image.Image, max_colors: int) -> np.ndarray:
    """取图像不透明区域的调色板（唯一色）；超过上限时用 MEDIANCUT 归并。"""
    arr = np.array(img)
    opaque = arr[..., 3] > 128
    if not opaque.any():
        return np.zeros((1, 3), np.uint8)
    pix = arr[opaque][:, :3]
    uniq = np.unique(pix, axis=0)
    if len(uniq) <= max_colors:
        return uniq.astype(np.int16)
    # 用 PIL 量化求代表色
    tmp = Image.fromarray(uniq[None, :, :].astype(np.uint8), "RGB")
    q = tmp.quantize(colors=max_colors, method=Image.MEDIANCUT, dither=Image.Dither.NONE)
    pal = np.array(q.convert("RGB"))[0]
    return np.unique(pal, axis=0).astype(np.int16)


def build_palette_union(base: Image.Image, gen: Image.Image, mask: np.ndarray,
                        max_colors: int) -> np.ndarray:
    """联合调色板：未遮罩区保留原色（保证 100% 原像素不动），
    剩余预算留给生成区的新色（暗钢、黑铁这类基线里没有的颜色）。"""
    b = np.array(base)
    g = np.array(gen)
    keep = np.unique(b[(b[..., 3] > 128) & ~mask][:, :3], axis=0)
    gp = g[(g[..., 3] > 128) & mask][:, :3]
    budget = max(4, max_colors - len(keep))
    if len(gp):
        tmp = Image.fromarray(gp[None, :, :].astype(np.uint8), "RGB")
        q = tmp.quantize(colors=budget, method=Image.MEDIANCUT, dither=Image.Dither.NONE)
        add = np.unique(np.array(q.convert("RGB"))[0], axis=0)
    else:
        add = np.zeros((0, 3), np.uint8)
    return np.unique(np.concatenate([keep, add]), axis=0).astype(np.int16)


def map_to_palette(img: Image.Image, palette: np.ndarray) -> Image.Image:
    """把图像不透明区域每个像素映射到调色板里最近的颜色（RGB 欧氏距离）。"""
    arr = np.array(img).astype(np.int16)
    opaque = arr[..., 3] > 128
    if not opaque.any():
        return img
    pix = arr[opaque][:, :3]
    # pix: N×3, palette: K×3
    d = ((pix[:, None, :] - palette[None, :, :]) ** 2).sum(axis=2)
    idx = d.argmin(axis=1)
    out = arr.copy()
    out[opaque, :3] = palette[idx]
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def plain_192(img: Image.Image) -> Image.Image:
    return img.resize((TARGET, TARGET), Image.NEAREST)


def blocky_192(img: Image.Image) -> Image.Image:
    half = TARGET // 2
    return img.resize((half, half), Image.NEAREST).resize((TARGET, TARGET), Image.NEAREST)


def load_mask(path: Path) -> np.ndarray:
    m = Image.open(path).convert("L")
    if m.size != (TARGET, TARGET):
        m = m.resize((TARGET, TARGET), Image.NEAREST)
    return np.array(m) > 128


def process(gen_path: Path, src_path: Path, out_path: Path,
            colors: int = 32, block2x: bool = False, dither: bool = False,
            mask_path: Path | None = None, palette_path: Path | None = None,
            palette_union: bool = False) -> dict:
    gen = load_rgba(gen_path)
    src = load_rgba(src_path)
    if gen.size != src.size:
        gen = gen.resize(src.size, Image.NEAREST)

    # 1) alpha 回贴
    gen = gen.convert("RGB").convert("RGBA")
    gen.putalpha(src.getchannel("A"))

    # 2) 降采样：基线恒为纯 192（它是真值），生成内容可再压 2x2 块
    base_small = plain_192(src)
    gen_small = blocky_192(gen) if block2x else plain_192(gen)

    # 3) 调色板对齐
    if palette_union and mask_path is not None:
        palette = build_palette_union(base_small, gen_small, load_mask(mask_path), colors)
    else:
        pal_src = load_rgba(palette_path) if palette_path else base_small
        palette = build_palette(pal_src, colors)
    gen_mapped = map_to_palette(gen_small, palette)

    # 4) 按遮罩合成（用 np.where 硬替换，不走 Image.paste 的边缘混合，
    #    否则会混出调色板里没有的中间色）
    #    只在「遮罩内 且 生成图本身不透明」的像素取生成结果——block2x 的 4:1 采样会让
    #    alpha 图与 192 基线错位，出现基线不透明而生成图透明的像素，若直接复制会把
    #    ComfyUI 的灰底 RGB 带进来。
    if mask_path is not None:
        m = load_mask(mask_path)
        b = np.array(base_small)
        g = np.array(gen_mapped)
        use = m & (g[..., 3] > 128)
        out = b.copy()
        out[use] = g[use]
        final = Image.fromarray(out, "RGBA")
    else:
        final = gen_mapped

    final.putalpha(base_small.getchannel("A"))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, "PNG", optimize=True)

    arr = np.array(final)
    opaque = arr[..., 3] > 128
    ys, xs = np.nonzero(opaque)
    bbox = (int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())) if len(ys) else None
    return {
        "out": str(out_path),
        "size": final.size,
        "opaque_px": int(opaque.sum()),
        "bbox": bbox,
        "foot_baseline": bbox[3] if bbox else None,
        "colors": int(len(np.unique(arr[opaque][:, :3], axis=0))) if opaque.any() else 0,
        "palette_size": int(len(palette)),
        "masked": mask_path is not None,
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--gen", required=True, help="ComfyUI 生成的 384 图")
    ap.add_argument("--src", required=True, help="对应的 src_384（提供 alpha）")
    ap.add_argument("--out", required=True, help="输出 192 png 路径")
    ap.add_argument("--mask", help="遮罩（白=用生成结果），省略则整角色替换")
    ap.add_argument("--palette-from", help="调色板来源图（默认用 src 降采样得到）")
    ap.add_argument("--colors", type=int, default=32)
    ap.add_argument("--block2x", action="store_true", help="生成内容走 96→192 压出 2x2 像素块")
    ap.add_argument("--palette-union", action="store_true",
                    help="联合调色板：未遮罩区原色 + 生成区新色（推荐，否则新护甲的暗钢色会被压回浅色）")
    ap.add_argument("--dither", action="store_true", help="（保留参数，调色板映射为最近色，不抖动）")
    args = ap.parse_args()

    info = process(Path(args.gen), Path(args.src), Path(args.out),
                   args.colors, args.block2x, args.dither,
                   Path(args.mask) if args.mask else None,
                   Path(args.palette_from) if args.palette_from else None,
                   args.palette_union)
    print(f"输出 {info['out']}")
    print(f"  尺寸 {info['size'][0]}x{info['size'][1]}  不透明 {info['opaque_px']}px"
          f"  合成模式 {'遮罩内' if info['masked'] else '整角色'}")
    print(f"  包围盒 {info['bbox']}  脚底 y={info['foot_baseline']}"
          f"  调色板 {info['palette_size']} 色，成图 {info['colors']} 色")
    return 0


if __name__ == "__main__":
    sys.exit(main())

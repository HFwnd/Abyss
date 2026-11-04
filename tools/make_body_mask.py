#!/usr/bin/env python3
"""从整身遮罩里挖掉头部，得到「只改身体与武器、保留脸作锚点」的遮罩。

docs/AI改造流程_v1.md §2 要求：遮罩范围只含服装（躯干/腿部/肩甲/披风）与武器，
**脸、姿势、脚底、阴影要保留作对齐锚点**。但 manifest 里给的 mask_full 是整角色轮廓，
头部也被 100% 覆盖，直接拿去重绘会把脸和头发一起涂掉、身份特征丢失。

本工具按角色包围盒的上方比例挖空头部区域，输出新遮罩（白=重绘）：
  python tools/make_body_mask.py --src <src_384.png> --mask <mask_full.png> \
                                 --out <mask_body.png> [--head-frac 0.30] [--feather 0]
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def build(src: Path | str, mask: Path | str, out: Path | str,
          head_frac: float = 0.30, feather: int = 0) -> dict:
    """从整身遮罩挖掉头部，返回 {bbox, cut, before, after}。

    gen_ai_keyframes.py 直接调用本函数；CLI 也走它。
    """
    src = Path(src)
    out = Path(out)
    src_arr = np.array(Image.open(src).convert("RGBA"))
    mask_img = Image.open(mask).convert("L")
    if mask_img.size != (src_arr.shape[1], src_arr.shape[0]):
        mask_img = mask_img.resize((src_arr.shape[1], src_arr.shape[0]), Image.NEAREST)
    m = np.array(mask_img) > 128

    opaque = src_arr[..., 3] > 128
    ys, xs = np.nonzero(opaque)
    if not len(ys):
        raise ValueError(f"{src.name} 没有实体像素")
    y0, y1 = int(ys.min()), int(ys.max())
    h = y1 - y0 + 1
    cut = y0 + int(round(h * max(0.0, min(1.0, head_frac))))

    o = m.copy()
    o[:cut, :] = False            # 头部整体不重绘，脸/发/表情保持原像素

    if feather > 0:
        from PIL import ImageFilter
        im = Image.fromarray((o * 255).astype(np.uint8), "L")
        im = im.filter(ImageFilter.GaussianBlur(feather))
        o = np.array(im) > 128

    before = int((m & opaque).sum())
    after = int((o & opaque).sum())
    Image.fromarray((o * 255).astype(np.uint8), "L").save(out, "PNG")
    return {"bbox": (0, y0, src_arr.shape[1] - 1, y1), "cut": cut,
            "before": before, "after": after, "out": str(out)}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True, help="src_384（决定角色包围盒）")
    ap.add_argument("--mask", required=True, help="原始遮罩（白=重绘）")
    ap.add_argument("--out", required=True)
    ap.add_argument("--head-frac", type=float, default=0.30,
                    help="从包围盒顶部往下挖掉的比例（0.30 = 头顶 30%% 视为头部）")
    ap.add_argument("--feather", type=int, default=0, help="边界羽化像素（0=硬边）")
    args = ap.parse_args()

    try:
        r = build(args.src, args.mask, args.out, args.head_frac, args.feather)
    except ValueError as err:
        print(err, file=sys.stderr)
        return 1

    y0, y1 = r["bbox"][1], r["bbox"][3]
    print(f"包围盒 y{y0}..{y1}（高 {y1 - y0 + 1}），挖掉 y<{r['cut']} 的头部（{args.head_frac:.0%}）")
    red = (1 - r["after"] / max(1, r["before"])) * 100
    print(f"重绘像素 {r['before']} → {r['after']}（减少 {red:.1f}%）")
    print(f"输出 {r['out']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

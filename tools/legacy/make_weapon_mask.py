#!/usr/bin/env python3
"""从整身遮罩与护甲遮罩里反解出「武器区」，并向外扩张留出换装余量。

背景：给定的 `<target>_mask_full.png` 覆盖整个角色，`<target>_mask_armor.png`
少了一圈像素——那圈就是武器。所以 `weapon = full & ~armor`。

换武器（细剑+圆盾 → 巨剑 / 双短剑）时，新武器通常比原武器占得更宽，
必须把武器区向外扩张若干像素，否则新武器会被遮罩边缘切掉。
扩张用最大滤波器（灰度形态学膨胀），不做羽化，保持二值。

用法：
  python tools/make_weapon_mask.py --src ...src_384.png --full ...mask_full.png \
      --armor ...mask_armor.png --out ...mask_weapon.png --dilate 14
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


def load_mask(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("L")) > 128


def build(src: Path, full_mask: Path, armor_mask: Path, out: Path,
          dilate_px: int = 14) -> dict:
    """返回 dict：{before, after, bbox, out}；无武器像素时抛 ValueError。"""
    f = load_mask(full_mask)
    a = load_mask(armor_mask)
    w = f & ~a
    before = int(w.sum())
    if before == 0:
        raise ValueError(f"{full_mask.name} 与 {armor_mask.name} 相同，反解不出武器区")

    if dilate_px > 0:
        img = Image.fromarray((w * 255).astype(np.uint8), "L")
        k = int(dilate_px) * 2 + 1
        w = np.array(img.filter(ImageFilter.MaxFilter(k))) > 128

    ys, xs = np.nonzero(w)
    bbox = [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())]
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((w * 255).astype(np.uint8), "L").save(out)
    after = int(w.sum())
    print(f"  武器区 {before} → {after} px（扩张 {dilate_px}px，bbox={bbox}）")
    return {"before": before, "after": after, "bbox": bbox, "out": str(out)}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--full", required=True)
    ap.add_argument("--armor", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--dilate", type=int, default=14)
    args = ap.parse_args()
    build(Path(args.src), Path(args.full), Path(args.armor), Path(args.out), args.dilate)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

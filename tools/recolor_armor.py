"""程序化换色：把遮罩区里的「红/橙暖色」硬映射为深冷钢灰。

用途：SDXL（非 inpainting checkpoint）在当前素材上无法真正把红甲重绘成黑钢甲，
但能吞掉露肤、加宽腰封。于是先用 AI 出「覆盖更多」的变体，再用本脚本把残留的
红/橙像素整体压暗并转冷，得到「深色重甲」的读感。

只改遮罩区；遮罩外像素 100% 保持原样。
换色是硬映射（保亮度序，不混合），不会产生半透明幽灵色。

用法（在 Abyss 项目根）：
    python tools/recolor_armor.py <in.png> <mask.png> <out.png> [--darken 0.40] [--colors 0]

--darken  : 目标亮度倍率（0.40 = 压到原亮度的 40%）
--colors  : >0 时把结果重新量化到该色数（0 = 不量化）
"""

import argparse
import colorsys
from pathlib import Path

import numpy as np
from PIL import Image

# 只吃「红色布料」。实测该帧遮罩区内的色相分布：
#   h 0–10 / s≈0.44 / v≈0.30  → 红布（比基尼上衣，要改）
#   h 10–20 / v≈0.74          → 肤色（绝不能碰）
#   h 40–60                   → 金发/金饰（不能碰）
# 因此收窄到 h∈[350,360]∪[0,12] 且 s≥0.30。
HUE_WARM = [(350, 360), (0, 12)]
SAT_MIN = 0.30
VAL_MIN = 0.12

# 目标冷钢色的 4 档固定色（暗→亮），只加 4 个新色，落在 PALETTE_SLACK 余量内
N0 = (0.14, 0.16, 0.19)
N1 = (0.22, 0.25, 0.29)
N2 = (0.32, 0.36, 0.41)
N3 = (0.46, 0.50, 0.56)


def _warm_mask(rgb: np.ndarray) -> np.ndarray:
    """rgb: uint8 (h,w,3) -> bool (h,w)，标记红/橙系像素。"""
    flat = rgb.reshape(-1, 3).astype(np.float64) / 255.0
    hsv = np.array([colorsys.rgb_to_hsv(*p) for p in flat])
    h = hsv[:, 0] * 360.0
    s = hsv[:, 1]
    v = hsv[:, 2]
    warm = np.zeros(h.shape, dtype=bool)
    for lo, hi in HUE_WARM:
        warm |= (h >= lo) & (h < hi)
    warm &= (s >= SAT_MIN) & (v >= VAL_MIN)
    return warm.reshape(rgb.shape[0], rgb.shape[1])


def recolor(in_path: Path, mask_path: Path, out_path: Path,
            darken: float = 0.40, colors: int = 0) -> dict:
    img = Image.open(in_path).convert("RGBA")
    arr = np.array(img)
    rgb = arr[..., :3]

    m = Image.open(mask_path).convert("L")
    if m.size != img.size:
        m = m.resize(img.size, Image.NEAREST)
    mask = np.array(m) > 128

    hit = _warm_mask(rgb) & mask
    if not hit.any():
        return {"pixels": 0, "changed": 0}

    flat = rgb.reshape(-1, 3).astype(np.float64) / 255.0
    hsv = np.array([colorsys.rgb_to_hsv(*p) for p in flat])
    v = hsv[:, 2].copy()
    # 保亮度序压暗：亮部仍亮、暗部压深，再吸附到 4 档固定暗钢色。
    # 用固定档位而不是「本帧已有灰阶」——基线的灰阶集中在中亮部，
    # 吸附过去只会越换越亮（红→灰的亮度换算是上升的）。
    new_v = np.clip(v * darken, 0.06, 0.62)
    lv_rgb = np.array([N0, N1, N2, N3])
    lv_v = lv_rgb.max(axis=1)          # 每档的 V（最大通道）
    steel = lv_rgb[np.abs(new_v[:, None] - lv_v[None, :]).argmin(axis=1)]
    flat_hit = hit.reshape(-1)
    out_rgb = flat.copy()
    out_rgb[flat_hit] = steel[flat_hit]
    out = np.clip(out_rgb * 255.0, 0, 255).round().astype(np.uint8).reshape(rgb.shape)

    result = arr.copy()
    result[..., :3][hit] = out[hit]
    res = Image.fromarray(result, "RGBA")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    res.save(out_path)
    return {"pixels": int(hit.sum()), "levels": len(lv_rgb)}


def _grey_ramp(rgb: np.ndarray, alpha: np.ndarray) -> np.ndarray:
    """取本帧已有的中性/冷灰色作亮度阶梯，返回 (n,3) float 0-1，按亮度升序。

    没有足够灰阶时（纯暖色角色），用最暗的中性色按比例压暗补足。
    """
    px = rgb[alpha > 128].reshape(-1, 3).astype(np.float64) / 255.0
    if len(px) == 0:
        return np.array([[0.15, 0.16, 0.19]])
    hsv = np.array([colorsys.rgb_to_hsv(*p) for p in px])
    neutral = (hsv[:, 1] <= 0.25) | ((hsv[:, 0] * 360 >= 195) &
                                     (hsv[:, 0] * 360 <= 250) & (hsv[:, 1] <= 0.45))
    cand = px[neutral]
    if len(cand) == 0:
        cand = px
    # 去重后按亮度排序
    uniq = np.unique(np.round(cand * 255).astype(np.uint8), axis=0).astype(np.float64) / 255.0
    order = uniq[:, 0] * 0.299 + uniq[:, 1] * 0.587 + uniq[:, 2] * 0.114
    ramp = uniq[np.argsort(order)]
    # 基线角色的灰阶通常只覆盖中亮部，缺暗端。往下补最多 4 档暗钢色，
    # 外加色数受 check_ai_frame 的 PALETTE_SLACK=4 余量容纳。
    los = np.array([0.10, 0.16, 0.23, 0.31])
    have = ramp[:, 0] * 0.299 + ramp[:, 1] * 0.587 + ramp[:, 2] * 0.114
    add = [colorsys.hsv_to_rgb(STEEL_HUE, 0.16, v)
           for v in los if have.min() > v + 0.02 or not np.any(np.abs(have - v) < 0.05)]
    add = np.array(add[:4]).reshape(-1, 3) if len(add) else np.zeros((0, 3))
    if len(add):
        ramp = np.vstack([ramp, add])
        order = ramp[:, 0] * 0.299 + ramp[:, 1] * 0.587 + ramp[:, 2] * 0.114
        ramp = ramp[np.argsort(order)]
    return ramp


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("mask")
    ap.add_argument("out")
    ap.add_argument("--darken", type=float, default=0.40)
    ap.add_argument("--colors", type=int, default=0)
    a = ap.parse_args()

    r = recolor(Path(a.src), Path(a.mask), Path(a.out), a.darken, a.colors)
    print(f"recolor {Path(a.src).name} -> {Path(a.out).name}  "
          f"命中 {r['pixels']} px  量化={r['quantized']}")


if __name__ == "__main__":
    main()

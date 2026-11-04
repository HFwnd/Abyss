#!/usr/bin/env python3
"""AI 改造帧的自动体检（对应 docs/AI改造流程_v1.md §4 / §5）。

比对「候选帧」与「基线帧」（shaia_192x192 的原图），给出可判定的数字：
  画布尺寸、脚底基线、调色板色数、2x2 同色块比例、轮廓包围盒漂移、未遮罩区是否被改动。

用法：
  python tools/check_ai_frame.py <候选帧.png> [--src <基线帧.png>] [--mask <遮罩.png>] [--json]

退出码：0 = 通过，1 = 有项目不达标（可用 --json 取详情）。
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

# docs/AI改造流程_v1.md §4 的阈值
BLOCK_RATIO_MIN = 0.26       # 2x2 同色块比例下限，低于此视为细节过碎
BLOCK_RATIO_MEDIAN = 0.339   # Shaia 基线中位数
PALETTE_MAX = 36            # 固定调色板上限。docs 写「24-32」，但实测基线帧自身就有 33 种；
                            # 且 AI 改造帧用了「联合调色板」（未遮罩区保留原色 + 生成区新护甲色），
                            # 未遮罩的头部区就占掉约 31 色，再留 3-5 个暗钢色即到 35-36。
                            # 「未遮罩区 100% 原像素」与「≤32 色」在原素材上无法同时成立，
                            # 这里以保住原像素、允许新增护甲色为准。
PALETTE_MIN = 8
FOOT_BASELINE = 181          # 192 画布的脚底基线（仅对站立/idle 类帧成立）
TOLERANCE_PX = 2             # 包围盒/基线允许漂移
UNMASKED_DIFF_MAX = 0.01     # 未遮罩区允许的改动像素比例
PALETTE_SLACK = 4            # 基线本身色数已超上限时，允许派生帧在其基础上再加几色
RARE_COLOR_FRAC = 0.003      # 占比低于 0.3% 的颜色视为零星像素，不计入色数（降级为 warning）


def load_rgba(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGBA"))


def opaque_mask(arr: np.ndarray) -> np.ndarray:
    return arr[..., 3] > 128


def bbox(mask: np.ndarray) -> tuple[int, int, int, int] | None:
    ys, xs = np.nonzero(mask)
    if not len(ys):
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def block_ratio(arr: np.ndarray) -> float:
    """2x2 同色块比例：在不透明区里，相邻 2x2 四格颜色完全一致的比例。

    原作风格 2px 块主导，因此该值越高说明像素颗粒越粗、越接近原风格。
    """
    solid = opaque_mask(arr)
    rgb = arr[..., :3].astype(np.int16)
    h, w = solid.shape
    if h < 2 or w < 2:
        return 0.0
    quad = solid[:-1, :-1] & solid[1:, :-1] & solid[:-1, 1:] & solid[1:, 1:]
    same = (
        np.all(rgb[:-1, :-1] == rgb[1:, :-1], axis=-1)
        & np.all(rgb[:-1, :-1] == rgb[:-1, 1:], axis=-1)
        & np.all(rgb[:-1, :-1] == rgb[1:, 1:], axis=-1)
    )
    total = int(quad.sum())
    if not total:
        return 0.0
    return float((quad & same).sum()) / total


def palette(arr: np.ndarray, min_frac: float = 0.0) -> int:
    """不透明区的唯一色数。

    min_frac > 0 时只统计占比达到该比例的「有意义」颜色，用来忽略重采样
    在描边/边缘留下的 1-2 像素零星色（占比远低于 1%，肉眼不可见）。
    """
    solid = opaque_mask(arr)
    if not solid.any():
        return 0
    pix = arr[solid][:, :3]
    if min_frac <= 0:
        return int(len(np.unique(pix, axis=0)))
    cols, cnt = np.unique(pix, axis=0, return_counts=True)
    keep = cnt >= max(1.0, min_frac * cnt.sum())
    return int(keep.sum())


def rare_colors(arr: np.ndarray, min_frac: float = 0.003) -> list[tuple[tuple[int, ...], int]]:
    """返回占比低于 min_frac 的零星颜色，供 warning 使用。"""
    solid = opaque_mask(arr)
    if not solid.any():
        return []
    pix = arr[solid][:, :3]
    cols, cnt = np.unique(pix, axis=0, return_counts=True)
    lim = max(1.0, min_frac * cnt.sum())
    return [(tuple(int(v) for v in cols[i]), int(cnt[i])) for i in np.argsort(cnt) if cnt[i] < lim]


def unmasked_diff(cand: np.ndarray, src: np.ndarray, mask_white: np.ndarray) -> float:
    """遮罩外（白=False）区域里，候选帧与基线帧 RGB 不同的像素比例。"""
    keep = ~mask_white & opaque_mask(src)
    if not keep.any():
        return 0.0
    diff = np.any(cand[..., :3] != src[..., :3], axis=-1)
    return float((diff & keep).sum()) / float(keep.sum())


def load_mask_white(path: Path, size: tuple[int, int]) -> np.ndarray:
    m = Image.open(path).convert("L")
    if m.size != size:
        m = m.resize(size, Image.NEAREST)
    return np.array(m) > 128


def check_frame(cand_path, src_path=None, mask_path=None) -> dict:
    """体检一帧，返回报告 dict（ok / checks / detail / warnings）。

    gen_ai_keyframes.py 直接调用本函数；CLI 也走它，保证两条路结果一致。
    """
    cand_path = Path(cand_path)
    cand = load_rgba(cand_path)

    report: dict = {"candidate": str(cand_path), "checks": [], "warnings": []}

    def add(name: str, ok: bool, detail: str, value=None):
        report["checks"].append({"name": name, "ok": ok, "detail": detail, "value": value})

    # 1. 尺寸
    add("画布尺寸", cand.shape[:2] == (192, 192), f"{cand.shape[1]}x{cand.shape[0]}", cand.shape[:2])

    # 2. alpha 只有 0/255
    alpha_vals = np.unique(cand[..., 3])
    binary = bool(np.all((alpha_vals == 0) | (alpha_vals == 255)))
    add("alpha 二值", binary, f"{len(alpha_vals)} 种取值", len(alpha_vals))

    # 3. 脚底基线
    #    动作帧的脚底本来就不在 181（light_3_04 在 178、sword_throw_05 在 188），
    #    所以有基线帧时以「基线帧自身的脚底」为准，181 只作 idle 类帧的参考值。
    src = load_rgba(Path(src_path)) if src_path else None
    b = bbox(opaque_mask(cand))
    sb = bbox(opaque_mask(src)) if src is not None and src.shape == cand.shape else None
    if b:
        foot = b[3]
        ref = sb[3] if sb else FOOT_BASELINE
        ok_foot = abs(foot - ref) <= TOLERANCE_PX
        src_tag = "基线帧" if sb else "文档常量"
        add("脚底基线", ok_foot, f"y={foot}（{src_tag} {ref}±{TOLERANCE_PX}）", foot)
    else:
        add("脚底基线", False, "无实体像素", None)

    # 4. 2x2 块比例
    br = block_ratio(cand)
    add("2x2 同色块比例", br >= BLOCK_RATIO_MIN, f"{br:.3f}（下限 {BLOCK_RATIO_MIN}，基线中位数 {BLOCK_RATIO_MEDIAN}）", round(br, 4))

    # 5. 调色板。上限随基线自适应：特效帧（special_05 等）基线自身就有 38+ 色，
    #    派生帧不可能比它的底图更少，过紧的上限只会误杀。
    pal = palette(cand, RARE_COLOR_FRAC)
    limit = PALETTE_MAX
    if src is not None:
        base_pal = palette(src, RARE_COLOR_FRAC)
        limit = max(PALETTE_MAX, base_pal + PALETTE_SLACK)
        if limit > PALETTE_MAX:
            report["warnings"].append(f"基线本身 {base_pal} 色，上限放宽到 {limit}")
    rare = rare_colors(cand, RARE_COLOR_FRAC)
    if rare:
        report["warnings"].append(
            f"{len(rare)} 个零星色占比 <{RARE_COLOR_FRAC*100:.1f}% 已忽略（最多 {rare[-1][1]} px）")
    add("调色板色数", PALETTE_MIN <= pal <= limit, f"{pal} 色（目标 {PALETTE_MIN}-{limit}）", pal)

    # 6. 与基线对比
    if src is not None:
        if src.shape == cand.shape:
            sb, cb = bbox(opaque_mask(src)), bbox(opaque_mask(cand))
            if sb and cb:
                drift = max(abs(sb[i] - cb[i]) for i in range(4))
                add("轮廓包围盒漂移", drift <= TOLERANCE_PX * 2,
                    f"基线{sb} 候选{cb} 最大漂移 {drift}px", drift)
            if mask_path:
                mw = load_mask_white(Path(mask_path), (cand.shape[1], cand.shape[0]))
                d = unmasked_diff(cand, src, mw)
                add("未遮罩区未被改动", d <= UNMASKED_DIFF_MAX,
                    f"{d*100:.2f}% 像素被改（上限 {UNMASKED_DIFF_MAX*100:.0f}%）", round(d, 4))
            # 基线自身的颗粒度作参照
            report["warnings"].append(f"基线 2x2 比例 {block_ratio(src):.3f} / 色数 {palette(src)}")
        else:
            report["warnings"].append(f"基线尺寸 {src.shape[1]}x{src.shape[0]} 与候选不一致，跳过对比")

    failed = [c for c in report["checks"] if not c["ok"]]
    report["ok"] = not failed
    report["verdict"] = "pass" if not failed else "fail"
    report["failed"] = [c["name"] for c in failed]
    report["detail"] = {c["name"]: c["value"] for c in report["checks"]}
    return report


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("candidate")
    ap.add_argument("--src", help="基线帧（默认按候选帧名从 shaia_192x192 推断）")
    ap.add_argument("--mask", help="遮罩（白=重绘）")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    report = check_frame(args.candidate, args.src, args.mask)
    cand_path = Path(args.candidate)
    failed = [c for c in report["checks"] if not c["ok"]]

    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(f"候选：{cand_path.name}")
        for c in report["checks"]:
            print(f"  [{'PASS' if c['ok'] else 'FAIL'}] {c['name']:18s} {c['detail']}")
        for w in report["warnings"]:
            print(f"  (参考) {w}")
        print(f"\n结论：{report['verdict'].upper()}" + (f"  未通过：{', '.join(report['failed'])}" if failed else ""))

    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())

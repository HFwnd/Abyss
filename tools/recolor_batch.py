"""批量程序化换色：基线 192 帧 → 深色重甲配色版。

当前 ComfyUI 环境（非 inpainting 的 SDXL checkpoint、无像素风 LoRA、无 ControlNet）
无法真正把红甲重绘成黑钢甲，只能出噪点。所以这一档交付「颜色层改造」：
形体与轮廓 100% 保留基线原帧，只把遮罩区里的暖色布料压暗转冷。
按 docs/AI改造流程_v1.md §7，形体改造（加甲片、换武器）本来就归人工侧。

用法（Abyss 项目根）：
    python tools/recolor_batch.py            # 全部 12 帧
    python tools/recolor_batch.py fei        # 只绋的 6 帧
    python tools/recolor_batch.py ling --darken 0.55
"""

import argparse
from pathlib import Path

from PIL import Image

import gen_ai_keyframes as G
import recolor_armor as R

OUT = G.PREVIEW / "recolor"


def _mask_192(target: str) -> Path:
    """把 384 的护甲遮罩按最近邻缩到 192，写到临时目录并返回路径。"""
    p = G.IN_DIR / f"{target}_mask_armor.png"
    m = Image.open(p).convert("L")
    if m.size != (192, 192):
        m = m.resize((192, 192), Image.NEAREST)
    tmp = OUT / "_masks"
    tmp.mkdir(parents=True, exist_ok=True)
    dst = tmp / f"{target}_mask_armor_192.png"
    m.save(dst)
    return dst


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("who", nargs="?", default="all", choices=["all", "fei", "ling"])
    ap.add_argument("--darken", type=float, default=0.62)
    ap.add_argument("--colors", type=int, default=32)
    a = ap.parse_args()

    OUT.mkdir(parents=True, exist_ok=True)
    done = []
    for target, who, rel, _mode in G.FRAMES:
        if a.who != "all" and who != a.who:
            continue
        src = G.BASE_DIR / rel
        if not src.exists():
            print(f"skip {target}: 基线不存在 {src}")
            continue
        mask = _mask_192(target).resolve()
        out = OUT / f"{target}_recolor.png"
        r = R.recolor(src, mask, out, a.darken, a.colors)
        done.append((target, r["pixels"]))
        print(f"{target:26s} 命中 {r['pixels']:5d} px -> {out.name}")

    print(f"\n完成 {len(done)}/{sum(1 for f in G.FRAMES if a.who == 'all' or f[1] == a.who)} 帧 -> {OUT}")


if __name__ == "__main__":
    main()

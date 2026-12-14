# -*- coding: utf-8 -*-
"""五怪 key_cc_halo 阈值标定：跑阈值梯度，取 body 像素损失≤2.5% 且 bbox 每侧缩≤2px 的最大阈值。
损失口径：halo 后 body 像素数（非 bg）相对普通 key_cc 的减少比例。
bbox 收缩口径：|Δ| 每侧 ≤2px。"""
import sys
sys.path.insert(0, r"D:\Abyss\tools")
import monster_full_rerun as mfr
import monster_anim_post as mp
from PIL import Image

MIDS = ["em01", "em02", "em03", "em05", "em06"]
THRESH = [60, 80, 100, 120, 140]

for mid in MIDS:
    raw = mp.CFG[mid]["base_raw"]
    base_keyed = mp.key_cc(raw)
    bb0 = base_keyed.getbbox()
    n0 = sum(1 for p in base_keyed.getdata() if p[3] > 0)
    print(f"== {mid} base bbox={bb0} body_px={n0}")
    for d in THRESH:
        k = mfr.key_cc_halo(raw, d)
        bb = k.getbbox()
        n = sum(1 for p in k.getdata() if p[3] > 0)
        loss = (n0 - n) / n0
        dside = max(abs(bb0[0] - bb[0]), abs(bb0[1] - bb[1]),
                    abs(bb0[2] - bb[2]), abs(bb0[3] - bb[3]))
        ok = "OK" if loss <= 0.025 and dside <= 2 else "--"
        print(f"   absorb={d:3d} body_px={n:7d} loss={loss*100:5.2f}% bbox={bb} dside={dside} {ok}")

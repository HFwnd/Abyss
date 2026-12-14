# -*- coding: utf-8 -*-
"""五怪 halo_absorb 探针：body 最小色距（key_cc 结果距 bg 的 manhattan 最小值）
+ bg↔壳层距离直方图。absorb 阈值必须 < body_min_dist（留 5 余量）。"""
import sys, os
sys.path.insert(0, r"D:\Abyss\tools")
import monster_anim_post as mp
from PIL import Image
from collections import Counter

for mid in ["em01", "em02", "em03", "em05", "em06"]:
    raw = mp.CFG[mid]["base_raw"]
    base = Image.open(raw).convert("RGBA")
    w, h = base.size
    corners = sorted(
        (sum(base.getpixel(p)[:3]), base.getpixel(p)[:3])
        for p in ((2, 2), (w - 3, 2), (2, h - 3), (w - 3, h - 3))
    )
    bg = corners[1][1]
    # body 最小色距：key_cc 抠出主体后，主体像素距 bg 的最小 manhattan
    keyed = mp.key_cc(raw)
    kb = keyed.getbbox()
    kpx = keyed.load()
    dists = []
    shell = Counter()  # 壳层样本：key_cc 边缘外圈无法直接取，改用全图距 bg 40..170 的颜色统计
    allpx = base.load()
    hist = Counter()
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            p = allpx[x, y]
            if p[3] == 0:
                continue
            d = abs(p[0] - bg[0]) + abs(p[1] - bg[1]) + abs(p[2] - bg[2])
            hist[d // 20 * 20] += 1
            if 40 <= d < 170:
                shell[p[:3]] += 1
            if p[:3] != (0, 0, 0, 0) and keyed.getpixel((x, y))[3] > 0:
                dists.append(d)
    body_min = min(dists)
    body_q1 = sorted(dists)[len(dists) // 100]
    print(f"== {mid} bg={bg} body_min_dist={body_min} body_p1={body_q1} bbox={kb}")
    print("   hist(20步):", {k: hist[k] for k in sorted(hist) if k <= 260})
    print("   壳层候选色(40-170):", shell.most_common(8))

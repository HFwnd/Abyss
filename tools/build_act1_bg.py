# -*- coding: utf-8 -*-
# 任务单 024e4fbf-C：Act1 三层视差背景（苔藓遗迹）
# 规格：1920x1080，横向无缝循环（周期 1920，所有形状按取模分布）；
# far 最淡接近天空色 → near 最深最饱和；最小颗粒 4px 保像素口径；near 大量留白给程序压暗。
import math
import random
from PIL import Image, ImageDraw

W, H = 1920, 1080
P = 4  # 最小颗粒
rng = random.Random(20261211)


def vgrad(d, x0, x1, y0, y1, stops):
    """纵向阶梯渐变（像素风：大色块段）。stops = [(y, (r,g,b,a))] 升序。"""
    for y in range(y0, y1):
        for i in range(len(stops) - 1):
            if stops[i][0] <= y < stops[i + 1][0]:
                c = stops[i][1]
                break
        else:
            c = stops[-1][1]
        d.rectangle([x0, y, x1, y + 1], fill=c)


def silhouette_band(d, y_base, amp, count, color, seed_offset=0, p=P):
    """天际线剪影：矩形塔群，周期 = W（在 x 与 x±W 复绘保证无缝）。"""
    for i in range(count):
        x = (i * (W // count) + rng.randrange(-80, 80) + seed_offset) % W
        for ox in (-W, 0, W):
            bx = x + ox
            w = rng.randrange(60, 200) // p * p
            h = rng.randrange(amp[0], amp[1]) // p * p
            d.rectangle([bx, y_base - h, bx + w, y_base], fill=color)


def far_layer():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 天空：蓝绿灰阶（最淡，接近天空色）
    vgrad(d, 0, W, 0, H, [
        (0, (30, 42, 56, 255)),      # 顶 #1E2A38
        (260, (40, 54, 66, 255)),    # #283642
        (520, (56, 72, 78, 255)),    # #38484E
        (760, (86, 104, 98, 255)),   # 地平线雾 #566862
        (900, (110, 128, 116, 255)), # #6E8074
        (H, (110, 128, 116, 255)),
    ])
    # 云带（横向长条，周期分布）
    for _ in range(14):
        y = rng.randrange(80, 600) // P * P
        x = rng.randrange(0, W)
        w = rng.randrange(200, 700) // P * P
        h = rng.randrange(3, 7) * P
        c = (52, 66, 74, 255)
        for ox in (-W, 0, W):
            d.rectangle([x + ox, y, x + ox + w, y + h], fill=c)
    # 巨型遗迹剪影（最淡层）
    sil = (62, 76, 80, 255)      # #3E4C50
    sil2 = (70, 86, 88, 255)     # 稍亮变体
    silhouette_band(d, 900, (300, 620), 9, sil, p=P)
    # 尖顶/断柱细节
    for i in range(12):
        x = (i * 160 + rng.randrange(-40, 40)) % W
        for ox in (-W, 0, W):
            bx = x + ox
            h = rng.randrange(120, 380) // P * P
            w = rng.randrange(16, 44) // P * P
            d.rectangle([bx, 900 - h, bx + w, 900], fill=rng.choice([sil, sil2]))
            if rng.random() < 0.5:  # 柱头横梁
                d.rectangle([bx - P, 900 - h, bx + w + P, 900 - h + 3 * P], fill=sil2)
    # 地平线雾带
    vgrad(d, 0, W, 860, 960, [(860, (86, 104, 98, 255)), (930, (104, 122, 112, 255)), (960, (104, 122, 112, 255))])
    d.rectangle([0, 960, W, H], fill=(104, 122, 112, 255))
    return img


def mid_layer():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base = 980
    col = (42, 52, 58, 255)      # #2A343A 残柱主色
    cold = (34, 42, 48, 255)     # 暗部
    colh = (56, 68, 72, 255)     # 亮缘
    # 残柱群（周期 W）
    for i in range(7):
        x = (i * (W // 7) + rng.randrange(-90, 90)) % W
        for ox in (-W, 0, W):
            bx = x + ox
            w = rng.randrange(10, 22) * P
            h = rng.randrange(180, 560) // P * P
            top = base - h
            d.rectangle([bx, top, bx + w, base], fill=col)
            d.rectangle([bx, top, bx + P, base], fill=colh)          # 左缘亮
            d.rectangle([bx + w - P, top, bx + w, base], fill=cold)  # 右缘暗
            # 柱头/断口
            d.rectangle([bx - 2 * P, top, bx + w + 2 * P, top + 4 * P], fill=col)
            d.rectangle([bx - 2 * P, top, bx + w + 2 * P, top + P], fill=colh)
            # 柱身凹槽
            for gy in range(top + 8 * P, base, 12 * P):
                d.rectangle([bx + w // 2 - P, gy, bx + w // 2, gy + 6 * P], fill=cold)
    # 拱门两座
    for ax in (380, 1400):
        for ox in (-W, 0, W):
            cx = ax + ox
            aw, thick = 260, 34
            ay = base - 420
            d.rectangle([cx, ay, cx + thick, base], fill=col)
            d.rectangle([cx + aw, ay, cx + aw + thick, base], fill=col)
            # 拱顶（近似弧：竖条阶梯）
            for t in range(0, aw + thick, P):
                prog = min(t / aw, 1.0)
                drop = int(math.sin(prog * math.pi) * 120) // P * P
                d.rectangle([cx + t, ay - drop, cx + t + P, ay + 4 * P], fill=col)
            d.rectangle([cx, ay - 4 * P, cx + aw + thick, ay], fill=col)
    # 碎砖堆
    for _ in range(26):
        x = rng.randrange(0, W)
        for ox in (-W, 0, W):
            bx = x + ox
            w = rng.randrange(3, 9) * P
            h = rng.randrange(2, 5) * P
            y = base - h
            d.rectangle([bx, y, bx + w, base], fill=rng.choice([col, cold, colh]))
    d.rectangle([0, base, W, H], fill=(30, 38, 44, 255))
    return img


def near_layer():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    dk = (24, 32, 20, 255)       # #182014 最深绿
    mid = (34, 46, 26, 255)      # #222E1A
    # 顶部垂藤（前景框景，稀疏留白）
    for i in range(16):
        x = (i * 120 + rng.randrange(-50, 50)) % W
        for ox in (-W, 0, W):
            bx = x + ox
            ln = rng.randrange(80, 420) // P * P
            x0 = bx
            for yy in range(0, ln, P):
                swing = int(math.sin(yy / 60 + i) * 3) * P
                d.rectangle([x0 + swing, yy, x0 + swing + P, yy + P],
                            fill=dk if rng.random() < 0.7 else mid)
                if rng.random() < 0.1:  # 叶节点
                    d.rectangle([x0 + swing - P, yy, x0 + swing + 2 * P, yy + 2 * P], fill=mid)
    # 底部草丛/蕨叶剪影带（稀疏簇，不铺满）
    for i in range(22):
        x = (i * 88 + rng.randrange(-36, 36)) % W
        for ox in (-W, 0, W):
            bx = x + ox
            h = rng.randrange(40, 150) // P * P
            for k in range(rng.randrange(3, 6)):  # 每簇几根叶片
                lx = bx + k * rng.randrange(2, 5) * P
                lh = h // rng.randrange(1, 3)
                lean = rng.randrange(-3, 4)
                for yy in range(lh):
                    xx = lx + int(lean * yy / lh) * P
                    d.rectangle([xx, H - yy - P, xx + P, H - yy], fill=dk if yy > lh // 2 else mid)
    # 两侧大型近景叶（框景）
    for side in (0, 1):
        x0 = 0 if side == 0 else W - 26 * P
        for k in range(5):
            y0 = 200 + k * 170
            fw = rng.randrange(12, 22) * P
            fl = rng.randrange(120, 300) // P * P
            dirx = 1 if side == 0 else -1
            for t in range(fl):
                xx = x0 + int(dirx * t * 0.3 // 1) // P * P
                yy = y0 + t
                if xx < 0 or xx + fw > W: break
                d.rectangle([xx, yy, xx + fw, yy + P], fill=dk if t % 3 else mid)
    return img


far = far_layer()
mid = mid_layer()
near = near_layer()
base_dir = r"D:\Abyss\assets\environment\act1_moss_ruins\backgrounds"
far.save(base_dir + r"\act1_bg_far.png")
mid.save(base_dir + r"\act1_bg_mid.png")
near.save(base_dir + r"\act1_bg_near.png")
print("saved 3 layers")

# 合成预览：far + mid(0.6 透明) + 近似 gameplay 层示意
comp = far.copy()
mid2 = mid.copy()
comp.alpha_composite(mid2)
comp.save(base_dir + r"\act1_bg_preview_stack.png")
print("preview saved")

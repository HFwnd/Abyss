# -*- coding: utf-8 -*-
# 任务单 024e4fbf-B：Act1 正式 TileSet（苔藓遗迹，替代 m0_tiles_placeholder）
# 契约：32px 网格；行 0 前 3 格语义与 m1_room.gd _paint_tiles 索引一致：
#   (0,0)=solid 顶面亮砖 (1,0)=solid 内部深砖 (2,0)=platform 薄平台；(3,0)=门框柱备用
# 16 色 Shaia 口径：2px 大色块 + 1px 描边/高光；前景可读性（绋红/泠蓝角色站地面轮廓清晰）。
import random
from PIL import Image

# 16 色板
OUT = (26, 26, 32, 255)        # 描边 #1A1A20
HI = (200, 204, 189, 255)      # 石最亮 #C8CCBD
LI = (169, 175, 158, 255)      # 石亮 #A9AF9E
LM = (138, 143, 126, 255)      # 石亮面 #8A8F7E
MM = (110, 115, 100, 255)      # 石中面 #6E7364
DM = (85, 88, 76, 255)         # 石暗面 #55584C
DK = (60, 63, 54, 255)         # 石深面 #3C3F36
DD = (42, 44, 38, 255)         # 石最深/砖缝 #2A2C26
MOS = (94, 124, 58, 255)       # 苔藓绿 #5E7C3A
MOD = (70, 96, 44, 255)        # 苔藓深 #46602C
MOL = (121, 160, 84, 255)      # 苔藓亮 #79A054
WB = (74, 78, 68, 255)         # 背景墙砖面 #4A4E44
WD = (58, 61, 53, 255)         # 背景墙砖暗 #3A3D35
EARTH = (92, 70, 50, 255)      # 腐殖棕 #5C4632
ROOT = (140, 123, 90, 255)     # 须根黄褐 #8C7B5A
VOID = (0, 0, 0, 0)

T = 32
COLS, ROWS = 8, 8
rng = random.Random(20261211)

def new_tile():
    return Image.new("RGBA", (T, T), VOID)

def brick_rows(px, top, bottom, face, seam=DD, joint_every=16, offset=0):
    """画砖：竖缝在 x=offset 及 offset+joint_every，横缝每 8px。"""
    for y in range(top, bottom):
        for x in range(T):
            if (x + offset) % joint_every == 0 or (y - top) % 8 == 7:
                px[x, y] = seam
            else:
                px[x, y] = face

def speckle(px, top, bottom, colors, n=18, x0=0, x1=T):
    for _ in range(n):
        x = rng.randrange(x0, x1); y = rng.randrange(top, bottom)
        if px[x, y][3]:
            px[x, y] = rng.choice(colors)

def moss_edge(px, y_surface, clusters=5, x0=0, x1=T):
    """顶面边缘苔藓簇：向下垂 2-5px。"""
    for _ in range(clusters):
        cx = rng.randrange(x0 + 1, x1 - 2)
        depth = rng.randrange(2, 6)
        w = rng.randrange(2, 5)
        for dy in range(depth):
            for dx in range(w):
                x, y = cx + dx, y_surface + dy
                if x < x1 and rng.random() < 0.85:
                    px[x, y] = MOD if dy > depth - 2 or rng.random() < 0.4 else (MOL if rng.random() < 0.25 else MOS)

def top_brick(moss=0, crack=False):
    """solid 顶面亮砖：y0 亮线 + 亮面 + 下部渐暗 + 苔藓。"""
    t = new_tile(); px = t.load()
    for x in range(T):
        px[x, 0] = HI
        px[x, 1] = LI
        for y in range(2, 12):
            px[x, y] = LM
        for y in range(12, 20):
            px[x, y] = MM if (x + y) % 16 else DM
        for y in range(20, 32):
            px[x, y] = DM if (y - 20) % 8 != 7 else DD
    speckle(px, 2, 12, [LI, MM], 14)
    if crack:
        cx = rng.randrange(6, 26)
        for y in range(2, 30):
            if rng.random() < 0.75:
                px[cx + (y % 3) - 1, y] = DD
    if moss:
        moss_edge(px, 1, clusters=moss, x0=2, x1=T - 2)
    return t

def inner_brick(moss_hang=0, rubble=False):
    """solid 内部深砖：整格暗砖纹。"""
    t = new_tile(); px = t.load()
    brick_rows(px, 0, 32, DK)
    # 大面微调：让中间不是纯色
    for _ in range(30):
        x = rng.randrange(1, 31); y = rng.randrange(0, 31)
        if px[x, y] == DK:
            px[x, y] = DM
    if rubble:
        for _ in range(4):
            x = rng.randrange(3, 28); y = rng.randrange(3, 28)
            px[x, y] = DD; px[x + 1, y] = DD
            px[x, y + 1] = DM
    if moss_hang:
        # 从砖缝垂下的苔藓短须
        for _ in range(moss_hang):
            x = rng.randrange(2, 30); y0 = rng.randrange(6, 24)
            for dy in range(rng.randrange(2, 5)):
                if rng.random() < 0.8:
                    px[x, y0 + dy] = MOD if rng.random() < 0.5 else MOS
    return t

def platform_tile(cap=None, moss=0):
    """platform 薄平台：上 12px 板，下方透明。cap: 'L'/'R' 端帽加竖描边。"""
    t = new_tile(); px = t.load()
    for x in range(T):
        px[x, 0] = OUT
        px[x, 1] = HI
        px[x, 2] = LI
        for y in range(3, 9):
            px[x, y] = MM
        px[x, 9] = DM
        px[x, 10] = DD
        px[x, 11] = OUT
    speckle(px, 3, 9, [DM, LI], 10)
    if cap == "L":
        for y in range(0, 12):
            px[0, y] = OUT
    if cap == "R":
        for y in range(0, 12):
            px[T - 1, y] = OUT
    if moss:
        moss_edge(px, 1, clusters=moss)
    return t

def edge_cap(side="L"):
    """顶面砖端帽：暴露侧边加描边+暗缘。"""
    t = top_brick(moss=rng.choice([0, 2]))
    px = t.load()
    xs = range(0, 3) if side == "L" else range(T - 3, T)
    for y in range(T):
        for x in xs:
            edge = (x == 0) if side == "L" else (x == T - 1)
            px[x, y] = OUT if edge else (DD if y > 12 else DM)
    return t

def corner_cap(corner="TL"):
    """外角：顶面+侧面双暴露。"""
    t = top_brick()
    px = t.load()
    for y in range(T):
        for x in range(3):
            cx = x if corner[1] == "L" else T - 1 - x
            edge = (x == 0)
            px[cx, y] = OUT if edge else (DD if y > 12 else DM)
    return t

def bg_wall(variant=0):
    """背景墙砖（非碰撞）：整体更淡更平，无强描边，营造退后感。"""
    t = new_tile(); px = t.load()
    faces = [WB, WD]
    base = WB if variant % 2 == 0 else WD
    for y in range(T):
        for x in range(T):
            px[x, y] = base
    brick_rows(px, 0, 32, base, seam=WD if base == WB else WB, joint_every=16, offset=variant * 8 % 16)
    speckle(px, 0, 32, faces, 24)
    if variant == 2:  # 拱形装饰残段
        for x in range(8, 24):
            d = abs(x - 16)
            if d < 8:
                px[x, 4 + d // 3] = WD
    return t

def door_frame():
    """门框柱：暗石柱+苔藓+横箍。"""
    t = new_tile(); px = t.load()
    for y in range(T):
        for x in range(4, 12):
            px[x, y] = DM
        px[4, y] = OUT
        px[11, y] = OUT
        px[7, y] = DK
    for y in (6, 7, 20, 21):
        for x in range(4, 12):
            px[x, y] = ROOT if y < 10 else EARTH
    moss_edge(px, 2, clusters=2, x0=4, x1=12)
    return t

def deco_tile(kind):
    t = new_tile(); px = t.load()
    if kind == "pure_moss":        # 苔藓地衣盖（铺在顶面砖上层的装饰格）
        for y in range(T):
            for x in range(T):
                r = rng.random()
                px[x, y] = MOL if r < 0.12 else (MOS if r < 0.6 else MOD)
    elif kind == "vine":           # 垂藤：从格顶垂下的须条
        for x in (5, 13, 21, 27):
            y = rng.randrange(2, 8)
            for _ in range(rng.randrange(8, 24)):
                px[x, y] = MOD
                if rng.random() < 0.3:
                    px[x + 1, y] = MOS
                y += 1
                if y >= 32: break
    elif kind == "bones":          # 骨/石碎片
        for _ in range(3):
            x = rng.randrange(2, 26); y = rng.randrange(16, 28)
            px[x, y] = ROOT; px[x + 1, y] = ROOT; px[x, y + 1] = OUT
    return t

# ---- 组装 8×8 ----
sheet = Image.new("RGBA", (COLS * T, ROWS * T), VOID)
layout = {}
# 行 0：契约格
layout[(0, 0)] = top_brick()
layout[(1, 0)] = inner_brick()
layout[(2, 0)] = platform_tile()
layout[(3, 0)] = door_frame()
layout[(4, 0)] = inner_brick(moss_hang=2)   # 备用：内部苔藓
# 行 1：顶面砖变体
layout[(0, 1)] = top_brick(moss=4)
layout[(1, 1)] = top_brick(moss=2)
layout[(2, 1)] = top_brick(moss=6)
layout[(3, 1)] = top_brick(crack=True)
layout[(4, 1)] = top_brick(moss=1)
# 行 2：内部深砖变体
layout[(0, 2)] = inner_brick(rubble=True)
layout[(1, 2)] = inner_brick(moss_hang=3)
layout[(2, 2)] = inner_brick()
layout[(3, 2)] = inner_brick(moss_hang=1, rubble=True)
layout[(4, 2)] = inner_brick(moss_hang=2)
# 行 3：端帽/外角
layout[(0, 3)] = edge_cap("L")
layout[(1, 3)] = edge_cap("R")
layout[(2, 3)] = corner_cap("TL")
layout[(3, 3)] = corner_cap("TR")
layout[(4, 3)] = platform_tile(cap=None, moss=2)
# 行 4：platform 变体
layout[(0, 4)] = platform_tile(cap="L")
layout[(1, 4)] = platform_tile(cap="R")
layout[(2, 4)] = platform_tile(moss=3)
layout[(3, 4)] = platform_tile(cap="L", moss=1)
layout[(4, 4)] = platform_tile(cap="R", moss=1)
# 行 5：背景墙砖（非碰撞）
for i, v in enumerate([0, 1, 2, 3]):
    layout[(i, 5)] = bg_wall(v)
# 行 6：装饰
layout[(0, 6)] = deco_tile("pure_moss")
layout[(1, 6)] = deco_tile("vine")
layout[(2, 6)] = deco_tile("bones")
layout[(3, 6)] = door_frame()
# 行 7 备用：更多内部变体
layout[(0, 7)] = inner_brick(moss_hang=4)
layout[(1, 7)] = inner_brick(rubble=True)
layout[(2, 7)] = top_brick(crack=True)
layout[(3, 7)] = bg_wall(0)

for (cx, cy), tile in layout.items():
    sheet.paste(tile, (cx * T, cy * T))

out_path = r"D:\Abyss\assets\environment\act1_moss_ruins\tiles\act1_tiles_v1.png"
sheet.save(out_path)
print("saved:", out_path, sheet.size)

# 4x 预览（灰底便于看透明区）
prev = sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST)
bg = Image.new("RGB", prev.size, (30, 34, 34))
bg.paste(prev, (0, 0), prev)
from PIL import ImageDraw
d = ImageDraw.Draw(bg)
for i in range(1, COLS):
    d.line([(i * T * 4, 0), (i * T * 4, bg.height)], fill=(60, 66, 60), width=1)
for j in range(1, ROWS):
    d.line([(0, j * T * 4), (bg.width, j * T * 4)], fill=(60, 66, 60), width=1)
bg.save(r"D:\Abyss\assets\environment\act1_moss_ruins\tiles\act1_tiles_v1_preview4x.png")
print("preview saved")

# 可读性测试：绋红/泠蓝两块 20x40 色块站在行 0 顶面砖上（模拟角色剪影对比）
test = Image.new("RGBA", (T * 3, T * 2), (30, 34, 34, 255))
for gx in range(3):
    test.paste(layout[(gx, 0)], (gx * T, T))
tp = test.load()
for y in range(T - 42, T - 2):
    for x in range(8, 28):
        tp[x, y] = (168, 50, 58, 255)      # 绋红
    for x in range(72, 92):
        tp[x, y] = (121, 208, 230, 255)    # 泠蓝
test.save(r"D:\Abyss\assets\environment\act1_moss_ruins\tiles\act1_tiles_v1_readtest.png")
print("readability test saved")

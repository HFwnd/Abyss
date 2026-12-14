# 任务单 dece0cc5 自查：四条验收标准的量化检查
# 1) y>=181 残留（em03 飞行怪豁免）；2) 贴地带横向暗块残留；3) 孤立碎块数；
# 4) 调色板外颜色；附：与备份对比 bbox 宽度变化（主体完整性间接证据）
import os, sys
from collections import deque
from PIL import Image

sys.path.insert(0, r"D:\Abyss\tools")
import monster_anim_post as mp

REV2 = r"D:\Abyss\assets\enemies\_review\m1_monsters_v2"
FR = os.path.join(REV2, "frames")
DEL = os.path.join(REV2, "deliver")
BAK = os.path.join(REV2, "_pre_shadowstrip", "deliver")

def cc_blocks(px, w, h):
    opset = {(x, y) for y in range(h) for x in range(w) if px[x, y][3] > 0}
    seen, blocks = set(), []
    for s in opset:
        if s in seen:
            continue
        comp = [s]; seen.add(s); q = deque([s])
        while q:
            x, y = q.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (x + dx, y + dy)
                if n in opset and n not in seen:
                    seen.add(n); comp.append(n); q.append(n)
        blocks.append(comp)
    return blocks

print(f"{'frame':<24}{'below181':>8}{'bandDark':>8}{'isolCC':>7}{'palOut':>7}{'dW':>4}{'dH':>4}  verdict")
issues = 0
for f in sorted(os.listdir(DEL)):
    if not f.endswith(".png") or "_move_" not in f and "_telegraph_" not in f:
        continue
    mid = f[:4]
    img = Image.open(os.path.join(DEL, f)).convert("RGBA")
    px = img.load()
    w, h = img.size
    flying = mid in mp.FLYING
    below = sum(1 for y in range(181, h) for x in range(w) if px[x, y][3] > 0) if not flying else -1
    # 贴地带残留（与 post strip_ground_shadow ②③ 同判据，只数不清，应清零）
    band = 0
    if not flying:
        OUT = mp.OUTLINE
        for y in range(173, 181):
            for x in range(w):
                c = px[x, y]
                if c[3] == 0 or c[:3] != OUT:
                    continue
                has_body = all_op = False
                opaque = True
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        if dx == 0 and dy == 0:
                            continue
                        nx, ny = x + dx, y + dy
                        n = px[nx, ny] if 0 <= nx < w and 0 <= ny < h else (0, 0, 0, 0)
                        if n[3] > 0 and n[:3] != OUT:
                            has_body = True
                        if n[3] == 0:
                            opaque = False
                if has_body or opaque:
                    continue
                band += 1
        blocks = cc_blocks(px, w, h)
        for comp in blocks:
            ys = [p[1] for p in comp]; xs = [p[0] for p in comp]
            top, bot = min(ys), max(ys)
            bw = max(xs) - min(xs) + 1; bh = bot - top + 1
            if top >= 173 and bot <= 180 and bw >= bh * 1.3 and all(px[x, y][:3] == OUT for x, y in comp):
                band += len(comp)
    blocks = cc_blocks(px, w, h)
    isol = len(blocks) - 1 if blocks else 0
    allowed = {c[0] for c in mp.P[mid]} | {mp.OUTLINE}
    pal_out = sum(1 for y in range(h) for x in range(w) if px[x, y][3] > 0 and px[x, y][:3] not in allowed)
    # 与备份对比 bbox（宽高差 = 删阴影导致的合理收缩；dH>0 或 dW<-4 说明可能误删主体）
    dW = dH = 0
    bak = os.path.join(BAK, f)
    if os.path.exists(bak):
        ob = Image.open(bak).convert("RGBA").getbbox()
        nb = img.getbbox()
        dW = (nb[2] - nb[0]) - (ob[2] - ob[0])
        dH = (nb[3] - nb[1]) - (ob[3] - ob[1])
    bad = (below > 0) or (band > 0) or (isol > 0) or (pal_out > 0) or (dW < -4) or (dH > 0)
    issues += bad
    print(f"{f:<24}{below:>8}{band:>8}{isol:>7}{pal_out:>7}{dW:>4}{dH:>4}  {'<< CHECK' if bad else 'ok'}")
print("ISSUES:", issues)

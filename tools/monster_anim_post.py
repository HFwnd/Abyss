# M1 batch2 animation post: key -> CC -> group-normalized scale -> palette remap -> outline -> place -> gif/sheet
import os, sys, json
from collections import deque
from PIL import Image

REV2 = r"D:\Abyss\assets\enemies\_review\m1_monsters_v2"
OUT = os.path.join(REV2, "frames")
os.makedirs(OUT, exist_ok=True)
PROD = r"D:\Abyss\assets\enemies"
V1 = r"D:\Abyss\assets\enemies\_review\m1_monsters_v1"
OUTLINE = (0x1A, 0x1A, 0x20)

# palettes: list of ((r,g,b), budget or None)
P = {
    "em01": [((0x1A,0x1A,0x20),None),((0x14,0x14,0x1A),None),((0x1E,0x1E,0x26),None),((0x2B,0x2B,0x33),None),
             ((0x3A,0x3A,0x44),None),((0x8F,0x88,0x78),None),((0xC9,0xBF,0xA6),None),((0xB3,0x3A,0x3A),0.03),
             ((0x2A,0x2A,0x20),None)],
    "em02": [((0x1A,0x1A,0x20),None),((0x33,0x3A,0x31),None),((0x4A,0x52,0x45),None),((0x61,0x6B,0x5C),None),
             ((0x7E,0x85,0x78),None),((0xAE,0xB5,0xA0),None),((0xD8,0xCF,0xB4),None),((0x4C,0x7A,0x55),None),
             ((0x6F,0xAF,0x7A),0.20),((0x2A,0x2A,0x24),None),((0x55,0x55,0x4A),None)],
    "em03": [((0x24,0x1C,0x2C),None),((0x3A,0x2F,0x45),None),((0x56,0x45,0x63),None),((0x6B,0x4A,0x6E),None),
             ((0x7E,0x5B,0x7E),None),((0x3E,0x84,0x94),None),((0x5F,0xB7,0xC4),None),((0xA8,0xE0,0xE8),0.03),
             ((0x7A,0x2A,0x2A),0.03)],
    "em04": [((0x1A,0x1A,0x20),None),((0x2A,0x23,0x20),None),((0x4E,0x30,0x20),None),((0x7A,0x4B,0x2E),None),
             ((0x9A,0x6A,0x45),None),((0x33,0x37,0x3C),None),((0x4A,0x4F,0x55),None),((0x5E,0x62,0x68),None),
             ((0x8C,0x8F,0x94),None),((0xED,0x88,0x0D),0.05)],
    "em05": [((0x1A,0x1A,0x20),None),((0x26,0x2D,0x18),None),((0x3A,0x44,0x24),None),((0x2E,0x3A,0x1C),None),
             ((0x4B,0x5A,0x2E),None),((0x6B,0x7D,0x42),None),((0xA8,0xC2,0x4A),None),((0xD7,0xE8,0x6A),0.15),
             ((0x55,0x60,0x3A),None)],
    "em06": [((0x1A,0x1A,0x20),None),((0x15,0x1E,0x2C),None),((0x2C,0x3B,0x52),None),((0x4A,0x66,0x83),None),
             ((0x3E,0x5B,0x72),None),((0x55,0x7A,0x96),None),((0x4E,0x8E,0x96),None),((0x7F,0xD1,0xD9),None),
             ((0xBF,0xF3,0xF5),0.02),((0x23,0x2D,0x3A),None)],
}
NO_OUTLINE = {"em03"}  # remap without outline color, then draw 1px outline
BRIGHTEN = {"em06": 1.4}
FLYING = {"em03"}

CFG = {
    "em01": {"dir": "em01_hound",       "base_raw": os.path.join(V1, "raw4/em01_idle_b4_raw.png"),
             "placed": os.path.join(V1, "em01_new_pending/em01_hound_idle_01.png")},
    "em02": {"dir": "em02_bone_archer", "base_raw": os.path.join(V1, "raw6/em02_idle_b6_raw.png")},
    "em03": {"dir": "em03_soul_bat",    "base_raw": os.path.join(V1, "raw6/em03_idle_b6_raw.png")},
    "em04": {"dir": "em04_iron_guard",  "base_raw": os.path.join(V1, "raw4/em04_idle_b4_raw.png")},
    "em05": {"dir": "em05_plague_bug",  "base_raw": os.path.join(V1, "raw/em05_idle_raw.png")},
    "em06": {"dir": "em06_soul_priest", "base_raw": os.path.join(V1, "raw4/em06_idle_b4_raw.png")},
}

def key_cc(path):
    img = Image.open(path).convert("RGBA")
    px = img.load()
    w, h = img.size
    from collections import Counter
    c = Counter()
    for i in range(0, w, 8):
        c[px[i, 0]] += 1; c[px[i, h-1]] += 1
    for j in range(0, h, 8):
        c[px[0, j]] += 1; c[px[w-1, j]] += 1
    bg = c.most_common(1)[0][0]
    def is_bg(p): return abs(p[0]-bg[0]) + abs(p[1]-bg[1]) + abs(p[2]-bg[2]) < 60
    mask = bytearray(w*h)
    dq = deque()
    for i in range(w):
        for j in (0, h-1):
            if is_bg(px[i, j]) and not mask[j*w+i]: mask[j*w+i] = 1; dq.append((i, j))
    for j in range(h):
        for i in (0, w-1):
            if is_bg(px[i, j]) and not mask[j*w+i]: mask[j*w+i] = 1; dq.append((i, j))
    while dq:
        x, y = dq.popleft()
        for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
            nx, ny = x+dx, y+dy
            if 0 <= nx < w and 0 <= ny < h and not mask[ny*w+nx] and is_bg(px[nx, ny]):
                mask[ny*w+nx] = 1; dq.append((nx, ny))
    # 二次清扫：封闭内部背景区（盾牌-身体夹缝、镂空处）flood fill 从画布边进不去。
    # 对「颜色是背景色但几何上封闭」的像素单独跑连通域：不贴画布边且平均色贴背景（色距<40）→ 并入背景。
    # 材质高光（如 em04 钢灰 #8C8F94，距灰绿背景 manhattan≈59）靠色距阈值豁免，不会被误删。
    inner_seen = bytearray(w*h)
    for sy in range(h):
        for sx in range(w):
            i = sy*w+sx
            if inner_seen[i] or mask[i] or not is_bg(px[sx, sy]):
                continue
            comp = [i]; inner_seen[i] = 1
            q2 = deque([(sx, sy)])
            touch_edge = (sx == 0 or sx == w-1 or sy == 0 or sy == h-1)
            sr = sg = sb = 0
            while q2:
                x, y = q2.popleft()
                p = px[x, y]
                sr += p[0]; sg += p[1]; sb += p[2]
                if x == 0 or x == w-1 or y == 0 or y == h-1:
                    touch_edge = True
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    nx, ny = x+dx, y+dy
                    j = ny*w+nx
                    if 0 <= nx < w and 0 <= ny < h and not inner_seen[j] and not mask[j] and is_bg(px[nx, ny]):
                        inner_seen[j] = 1; comp.append(j); q2.append((nx, ny))
            if touch_edge or not comp:
                continue
            n = len(comp)
            if abs(sr/n-bg[0]) + abs(sg/n-bg[1]) + abs(sb/n-bg[2]) < 40:
                for i in comp:
                    mask[i] = 1
    # largest CC of non-bg
    seen = bytearray(w*h)
    best = []
    for sy in range(h):
        for sx in range(w):
            i = sy*w+sx
            if seen[i] or mask[i]: continue
            comp = [i]; seen[i] = 1; dq = deque([(sx, sy)])
            while dq:
                x, y = dq.popleft()
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    nx, ny = x+dx, y+dy
                    j = ny*w+nx
                    if 0 <= nx < w and 0 <= ny < h and not seen[j] and not mask[j]:
                        seen[j] = 1; comp.append(j); dq.append((nx, ny))
            if len(comp) > len(best): best = comp
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for i in best:
        x, y = i % w, i // w
        op[x, y] = px[x, y]
    return out

def bbox_of(img):
    return img.getbbox()

def remap(img, pal, exclude_outline):
    px = img.load()
    w, h = img.size
    cols = [p[0] for p in pal if not (exclude_outline and p[0] == OUTLINE)]
    limited = {cols.index(p[0]): p[1] for p in pal if p[1] is not None and not (exclude_outline and p[0] == OUTLINE)}
    assign = {}
    total = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0: continue
            total += 1
            best, bd = 0, 10**9
            for i, c in enumerate(cols):
                d = (r-c[0])**2 + (g-c[1])**2 + (b-c[2])**2
                if d < bd: bd, best = d, i
            assign[(x, y)] = (best, bd)
    for li, budget in limited.items():
        holders = [k for k, v in assign.items() if v[0] == li]
        maxn = int(budget * total)
        if len(holders) <= maxn: continue
        holders.sort(key=lambda k: -assign[k][1])
        for k in holders[: len(holders)-maxn]:
            r, g, b, a = px[k[0], k[1]]
            nb, nd = 0, 10**9
            for i, c in enumerate(cols):
                if i == li: continue
                d = (r-c[0])**2 + (g-c[1])**2 + (b-c[2])**2
                if d < nd: nd, nb = d, i
            assign[k] = (nb, nd)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for (x, y), (i, _) in assign.items():
        op[x, y] = (*cols[i], 255)
    return out

def add_outline(img):
    px = img.load()
    w, h = img.size
    edges = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    nx, ny = x+dx, y+dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 0:
                        edges.append((x, y)); break
    for x, y in edges:
        px[x, y] = (*OUTLINE, 255)
    return img

def cleanup_small_cc(canvas, flying):
    # 缩放后兜底：NEAREST 采样会把 1px 细尖部件断线成孤块，贴地阴影碎屑也会残留成孤块。
    # 规则一（地面怪）：主体底边以上 10px 贴地带内、尺寸 ≤6px 的孤块判定为碎屑，直接删。
    # 规则二：其余孤块在掩码上试控行胀 ≤3 轮，能碰到主体就真膨胀桥接连回（保住断线的翅尖/弓臂），碰不到也删。
    px = canvas.load()
    w, h = canvas.size
    opset = {(x, y) for y in range(h) for x in range(w) if px[x, y][3] > 0}
    if not opset:
        return
    blocks = []
    seen = set()
    for start in opset:
        if start in seen:
            continue
        comp = [start]; seen.add(start)
        q = deque([start])
        while q:
            x, y = q.popleft()
            for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                n = (x+dx, y+dy)
                if n in opset and n not in seen:
                    seen.add(n); comp.append(n); q.append(n)
        blocks.append(comp)
    blocks.sort(key=len, reverse=True)
    if len(blocks) < 2:
        return
    main = set(blocks[0])
    ground_y = max(y for _, y in blocks[0])
    for comp in blocks[1:]:
        # 规则一：贴地碎屑（飞行怪豁免——飞行怪没有贴地阴影问题，且翅尖必须保）
        ys = [y for _, y in comp]
        xs = [x for x, _ in comp]
        flat_low = (max(ys) >= ground_y - 6 and (max(ys) - min(ys) + 1) <= 4
                    and ((max(xs) - min(xs) + 1) >= (max(ys) - min(ys) + 1) * 2 or len(comp) <= 9))
        if not flying and len(comp) <= 15 and flat_low:
            for x, y in comp:
                px[x, y] = (0, 0, 0, 0)
            continue
        # 规则二：试控行胀
        cur = set(comp)
        touch = False
        for _ in range(3):
            ring = set()
            for x, y in cur:
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    n = (x+dx, y+dy)
                    if 0 <= n[0] < w and 0 <= n[1] < h and n not in cur:
                        ring.add(n)
            if ring & main:
                touch = True
                break
            cur |= ring
        if not touch:
            for x, y in comp:
                px[x, y] = (0, 0, 0, 0)
            continue
        # 真膨胀填色：新像素颜色取块内最近像素
        for x, y in cur - set(comp):
            if px[x, y][3] == 0:
                bx, by = min(comp, key=lambda p: abs(p[0]-x) + abs(p[1]-y))
                c = px[bx, by]
                px[x, y] = (c[0], c[1], c[2], 255)

_base_cache = {}

def strip_ground_shadow(canvas, flying):
    """任务单 dece0cc5（2026-12-08）：底部阴影剥离。非飞行怪两步：
    ① 硬规则：y>=181（feet 基线）的不透明像素并入背景——主体底边固定在 180，以下只可能是阴影/裂纹；
    ② 贴地带（y 173..180）内独立连通域：整块都在带内 + 横向延展（宽 >= 高*1.3）+ 平均亮度 <95
       → 判为贴地阴影/裂纹残段，并入背景。纵向结构（em01 爪、em04 铁腿、em06 袍摆）宽高比不满足
       天然豁免；与躯干相连的暗块因块顶超出贴地带同样豁免。飞行怪（em03）整体跳过。
    返回删除像素数，供日志统计。"""
    if flying:
        return 0
    px = canvas.load()
    w, h = canvas.size
    FEET = 181
    removed = 0
    # ① 基线以下一律并入背景
    for y in range(FEET, h):
        for x in range(w):
            if px[x, y][3] > 0:
                px[x, y] = (0, 0, 0, 0)
                removed += 1
    # ② 贴地带内描边色横条剥落（连体暗带主刀）：暗带被 remap 吸进描边色。迭代剥落——
    #    上邻是身体色（非描边不透明）= 该部件自己的 1px 底描边，保；
    #    8 邻全不透明 = 实心暗面内部（em04 盾暗面），保；
    #    上邻透明或带内描边色 = 底描边之下的阴影层（腿间暗带、脚圈碎屑、袍底阴影裙边），
    #    逐轮自上而下剥除。v2 视觉验证：em02 阴影裙边削除后绿袍完整、em05 腿间横带清空。
    for _round in range(6):
        killed = []
        for y in range(FEET - 8, FEET):
            for x in range(w):
                c = px[x, y]
                if c[3] == 0 or c[:3] != OUTLINE:
                    continue
                up = px[x, y - 1] if y - 1 >= 0 else (0, 0, 0, 0)
                if up[3] > 0 and up[:3] != OUTLINE:
                    continue  # 身体色在上方 = 身体底描边
                solid = True
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        if dx == 0 and dy == 0:
                            continue
                        nx, ny = x + dx, y + dy
                        n = px[nx, ny] if 0 <= nx < w and 0 <= ny < h else (0, 0, 0, 0)
                        if n[3] == 0:
                            solid = False
                if solid:
                    continue  # 实心暗面内部
                killed.append((x, y))  # 上邻透明/待剥描边色且有透明邻 = 阴影层
        if not killed:
            break
        for x, y in killed:
            px[x, y] = (0, 0, 0, 0)
            removed += 1
    # ③ 贴地带内独立描边色横块（碎屑残段兜底）：整块都在带内 + 横向延展 + 全描边色。
    #    非描边暗阶（em05 暗绿腿、em06 袍暗蓝、em01 黑爪）不是描边色，天然豁免。
    band_top, band_bot = FEET - 8, FEET - 1
    opset = {(x, y) for y in range(h) for x in range(w) if px[x, y][3] > 0}
    seen = set()
    for start in opset:
        if start in seen:
            continue
        comp = [start]
        seen.add(start)
        q = deque([start])
        while q:
            x, y = q.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (x + dx, y + dy)
                if n in opset and n not in seen:
                    seen.add(n)
                    comp.append(n)
                    q.append(n)
        ys = [p[1] for p in comp]
        xs = [p[0] for p in comp]
        top, bot = min(ys), max(ys)
        bw = max(xs) - min(xs) + 1
        bh = bot - top + 1
        if top < band_top or bot > band_bot:
            continue  # 块超出贴地带 = 主体部件（与躯干/腿相连）
        if bw < bh * 1.3:
            continue  # 纵向结构 = 爪尖/腿/袍摆，保护
        if not all(px[x, y][:3] == OUTLINE for x, y in comp):
            continue  # 含非描边色 = 身体暗阶
        for x, y in comp:
            px[x, y] = (0, 0, 0, 0)
        removed += len(comp)
    return removed

def base_key(mid):
    # base_raw 的 key_cc 结果按怪缓存：每帧 process_frame 都要用它算缩放比例，不必重复抠底
    if mid not in _base_cache:
        _base_cache[mid] = key_cc(CFG[mid]["base_raw"])
    return _base_cache[mid]

def process_frame(src, mid):
    cfg = CFG[mid]
    img = key_cc(src)
    if mid in BRIGHTEN:
        f = BRIGHTEN[mid]
        px = img.load()
        for y in range(img.size[1]):
            for x in range(img.size[0]):
                r, g, b, a = px[x, y]
                if a: px[x, y] = (min(255,int(r*f)), min(255,int(g*f)), min(255,int(b*f)), a)
    img = remap(img, P[mid], mid in NO_OUTLINE)
    if mid in NO_OUTLINE:
        img = add_outline(img)
    # group-normalized scale: ratio from base raw bbox -> production idle placed bbox
    base_img = base_key(mid)
    bb = bbox_of(base_img)
    bw, bh = bb[2] - bb[0], bb[3] - bb[1]
    prod = Image.open(cfg.get("placed") or os.path.join(PROD, cfg["dir"], "animations", f"{mid}_{cfg['dir'].split('_',1)[1]}_idle_01.png")).convert("RGBA")
    pb = bbox_of(prod)
    pw = pb[2] - pb[0]
    scale = pw / bw
    fb = bbox_of(img)
    fw = fb[2] - fb[0]; fh = fb[3] - fb[1]
    nw, nh = max(1, int(fw*scale)), max(1, int(fh*scale))
    if nh > 181:  # clamp
        s2 = 181 / nh
        nw, nh = int(nw*s2), int(nh*s2)
    img = img.crop(fb).resize((nw, nh), Image.NEAREST)
    canvas = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    if mid in FLYING:
        cy = (pb[1] + pb[3]) // 2
        top = cy - nh // 2
    else:
        top = 180 - nh
    left = 96 - nw // 2
    canvas.alpha_composite(img, (left, max(0, top)))
    strip_ground_shadow(canvas, mid in FLYING)
    cleanup_small_cc(canvas, mid in FLYING)
    # cleanup 的膨胀桥接可能造出 y>=181 越线像素与新贴地碎屑，补一遍剥落收尾（幂等）
    strip_ground_shadow(canvas, mid in FLYING)
    return canvas

def run(rawdir):
    made = {}
    for f in sorted(os.listdir(rawdir)):
        if not f.endswith("_raw.png"): continue
        stem = f[:-len("_raw.png")]
        mid = stem[:4]
        canvas = process_frame(os.path.join(rawdir, f), mid)
        dst = os.path.join(OUT, stem.replace("_2a", "") + ".png")
        canvas.save(dst)
        made[stem] = dst
        print("frame:", os.path.basename(dst))
    return made

if __name__ == "__main__":
    run(sys.argv[1] if len(sys.argv) > 1 else os.path.join(REV2, "raw2a"))
    print("ANIM POST DONE")

# 诊断（修改单 34d58192）：现役 EM04 帧底部贴地色块形态实测
# 输出每帧脚线带（y 165..181）的颜色字符图 + 带内局部连通域分析（含向上延根检测），
# 为 ground_blob_strip 规则定阈值。只读，不改任何资产。
import sys
from collections import deque, Counter
from PIL import Image

sys.path.insert(0, r"D:\Abyss\tools")
import monster_anim_post as mp

PROD = r"D:\Abyss\assets\enemies\_review\m1_full_rerun\em04_preview\old_treated"
FEET = 181
BAND_TOP = FEET - 12  # y=169

# 调色板颜色 -> 单字符
pal = [c for c, _ in mp.P["em04"]]
letters = ".OABCD EFGH"  # index 0=透明, 1=描边, 2..=色板顺序
def ch(c):
    if c[3] == 0:
        return "."
    if c[:3] == mp.OUTLINE:
        return "O"
    for i, p in enumerate(pal):
        if c[:3] == p:
            return "ABCDEFGHIJ"[i] if i < 10 else "?"
    return "?"

def band_components(px, w, h):
    # 带内局部连通域（只在带行内 4 连通），附向上延根（y=BAND_TOP-1 是否有同 x 不透明像素）
    seen = set()
    out = []
    for y in range(BAND_TOP, FEET):
        for x in range(w):
            if (x, y) in seen or px[x, y][3] == 0:
                continue
            comp = [(x, y)]
            seen.add((x, y))
            q = deque([(x, y)])
            while q:
                cx, cy = q.popleft()
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = cx + dx, cy + dy
                    if BAND_TOP <= ny < FEET and 0 <= nx < w and (nx, ny) not in seen and px[nx, ny][3] > 0:
                        seen.add((nx, ny))
                        comp.append((nx, ny))
                        q.append((nx, ny))
            xs = [p[0] for p in comp]
            ys = [p[1] for p in comp]
            x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
            roots = sorted({px_ for px_, py_ in comp if py_ == BAND_TOP and px[px_, BAND_TOP - 1][3] > 0})
            feet_cols = sorted({px_ for px_, py_ in comp if py_ == FEET - 1})
            cols = Counter(px[p_][:3] for p_ in comp)
            out.append({
                "bbox": (x0, y0, x1, y1), "size": len(comp),
                "w": x1 - x0 + 1, "h": y1 - y0 + 1,
                "roots": roots, "root_w": (max(roots) - min(roots) + 1) if roots else 0,
                "feet_w": (max(feet_cols) - min(feet_cols) + 1) if feet_cols else 0,
                "colors": cols.most_common(3),
            })
    return out

frames = ["em04_iron_guard_idle_01.png"] + [f"em04_iron_guard_move_{i:02d}.png" for i in range(1, 7)] + \
         [f"em04_iron_guard_telegraph_{i:02d}.png" for i in range(1, 4)]
for fn in frames:
    img = Image.open(f"{PROD}\\{fn}").convert("RGBA")
    px = img.load()
    w, h = img.size
    # 全画布 bbox 与身体主体 bbox（带外部分）用于越界判断
    all_xs = [x for y in range(h) for x in range(w) if px[x, y][3] > 0]
    core_xs = [x for y in range(h) for x in range(w) if y < BAND_TOP and px[x, y][3] > 0]
    print(f"\n=== {fn}  full_x=[{min(all_xs)},{max(all_xs)}] core_x(带外)=[{min(core_xs)},{max(core_xs)}] ===")
    for y in range(165, FEET):
        row = "".join(ch(px[x, y]) for x in range(min(all_xs), max(all_xs) + 1))
        print(f"{y:3d} {row}")
    comps = band_components(px, w, h)
    for c in comps:
        touches_feet = c["feet_w"] > 0
        print(f"  comp bbox={c['bbox']} size={c['size']} w={c['w']} h={c['h']} "
              f"roots_n={len(c['roots'])} root_w={c['root_w']} feet_w={c['feet_w']} "
              f"colors={[(('#%02X%02X%02X' % k), v) for k, v in c['colors']]} "
              f"{'<-- 触脚线' if touches_feet else ''}")

# EM05 pipeline trial pixelization: key -> pad 8 -> NN 384 -> palette snap (<=14) -> cleanup
# -> outline #1A1A20 -> NN 192 -> feet_y=181. Plus derived frames + verify metrics.
import os, sys
from collections import deque
from PIL import Image

ROOT = r"D:\Abyss\assets\enemies\_review\pipeline_test_em05"
RAW = os.path.join(ROOT, "raw")
OUT = os.path.join(ROOT)
PALETTE = [(0x4B,0x5A,0x2E),(0x2E,0x3A,0x1C),(0x5C,0x6E,0x33),(0x6B,0x7D,0x42),(0x3A,0x44,0x24),
           (0x46,0x55,0x2A),(0x8A,0x9C,0x3A),(0x9F,0xB8,0x4A),(0xA8,0xC2,0x4A),(0xB7,0xCF,0x63),
           (0xD7,0xE8,0x6A),(0xDC,0xEF,0x8C)]
OUTLINE = (0x1A,0x1A,0x20)


def key_cc(img, min_px=400):
    px = img.load()
    w, h = img.size
    from collections import Counter
    c = Counter()
    for i in range(0, w, 8):
        c[px[i,0]] += 1; c[px[i,h-1]] += 1
    for j in range(0, h, 8):
        c[px[0,j]] += 1; c[px[w-1,j]] += 1
    bg = c.most_common(1)[0][0]
    def is_bg(p): return abs(p[0]-bg[0])+abs(p[1]-bg[1])+abs(p[2]-bg[2]) < 70
    mask = bytearray(w*h)
    dq = deque()
    for i in range(w):
        for j in (0, h-1):
            if is_bg(px[i,j]) and not mask[j*w+i]: mask[j*w+i] = 1; dq.append((i,j))
    for j in range(h):
        for i in (0, w-1):
            if is_bg(px[i,j]) and not mask[j*w+i]: mask[j*w+i] = 1; dq.append((i,j))
    while dq:
        x, y = dq.popleft()
        for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
            nx, ny = x+dx, y+dy
            if 0 <= nx < w and 0 <= ny < h and not mask[ny*w+nx] and is_bg(px[nx,ny]):
                mask[ny*w+nx] = 1; dq.append((nx,ny))
    # keep components of non-bg above min_px
    seen = bytearray(w*h)
    out = Image.new("RGBA", (w,h), (0,0,0,0))
    op = out.load()
    for sy in range(h):
        for sx in range(w):
            i = sy*w+sx
            if seen[i] or mask[i]: continue
            comp = [i]; seen[i] = 1; dq = deque([(sx,sy)])
            while dq:
                x, y = dq.popleft()
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    nx, ny = x+dx, y+dy
                    j = ny*w+nx
                    if 0 <= nx < w and 0 <= ny < h and not seen[j] and not mask[j]:
                        seen[j] = 1; comp.append(j); dq.append((nx,ny))
            if len(comp) >= min_px:
                for i in comp:
                    x, y = i % w, i // w
                    op[x,y] = px[x,y]
    return out


def snap(img):
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x,y]
            if a == 0: continue
            best, bd = PALETTE[0], 10**9
            for c in PALETTE:
                d = (r-c[0])**2 + (g-c[1])**2 + (b-c[2])**2
                if d < bd: bd, best = d, c
            px[x,y] = (*best, a)
    return img


def cleanup(img):
    # remove tiny isolated islands (<60 px) in palette-snapped image
    px = img.load()
    w, h = img.size
    seen = bytearray(w*h)
    for sy in range(h):
        for sx in range(w):
            i = sy*w+sx
            if seen[i] or px[sx,sy][3] == 0: continue
            comp = [i]; seen[i] = 1; dq = deque([(sx,sy)])
            while dq:
                x, y = dq.popleft()
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    nx, ny = x+dx, y+dy
                    j = ny*w+nx
                    if 0 <= nx < w and 0 <= ny < h and not seen[j] and px[nx,ny][3] > 0:
                        seen[j] = 1; comp.append(j); dq.append((nx,ny))
            if len(comp) < 60:
                for i in comp:
                    x, y = i % w, i // w
                    px[x,y] = (0,0,0,0)
    return img


def outline(img):
    px = img.load()
    w, h = img.size
    edges = []
    for y in range(h):
        for x in range(w):
            if px[x,y][3] == 0:
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    nx, ny = x+dx, y+dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx,ny][3] > 0:
                        edges.append((x,y)); break
    for x, y in edges:
        px[x,y] = (*OUTLINE, 255)
    return img


def pixelize_192(src, dst, shear_bottom=0, dy=0):
    img = Image.open(src).convert("RGBA")
    img = key_cc(img)
    bb = img.getbbox()
    img = img.crop((bb[0]-8, bb[1]-8, bb[2]+8, bb[3]+8))
    img = img.resize((384, 384), Image.NEAREST)
    img = snap(img)
    img = cleanup(img)
    img = outline(img)
    img = img.resize((192, 192), Image.NEAREST)
    px = img.load()
    # 清掉 384->192 合并后 y>=181 的残留
    for y in range(181, 192):
        for x in range(192):
            px[x,y] = (0,0,0,0)
    if dy or shear_bottom:
        src_img = img.copy()
        sp = src_img.load()
        px = img.load()
        for y in range(192):
            for x in range(192):
                px[x,y] = (0,0,0,0)
        for y in range(192):
            for x in range(192):
                r, g, b, a = sp[x,y]
                if a == 0: continue
                nx = x + (shear_bottom if y > 100 else 0)
                ny = y + dy
                if 0 <= nx < 192 and 0 <= ny < 192:
                    px[nx,ny] = (r,g,b,a)
    # 重新贴底
    bb = img.getbbox()
    if bb:
        canvas = Image.new("RGBA", (192,192), (0,0,0,0))
        h = bb[3]-bb[1]
        top = min(180 - h + 1, 180)
        canvas.alpha_composite(img.crop((0, bb[1], 192, bb[3])), (bb[0], top))
        canvas.save(dst)
    else:
        img.save(dst)


def metrics(path):
    img = Image.open(path).convert("RGBA")
    px = img.load()
    total = black = hi = out20 = 0
    colors = set()
    bb = img.getbbox()
    for y in range(192):
        for x in range(192):
            r, g, b, a = px[x,y]
            if a == 0: continue
            total += 1
            if (r,g,b) == (0,0,0): black += 1
            if (r,g,b) == OUTLINE: out20 += 1
            mx, mn = max(r,g,b), min(r,g,b)
            l = (mx+mn)/510
            s = 0 if mx==mn else ((mx-mn)/(mx+mn) if l<=0.5 else (mx-mn)/(510-mx-mn))
            if s > 0.85: hi += 1
            colors.add((r,g,b))
    return {"colors": len(colors), "pure_black": black, "outline_pct": round(out20*100/max(1,total),1),
            "sat_gt_085_pct": round(hi*100/max(1,total),1), "bbox": bb, "feet_y": bb[3]+1}

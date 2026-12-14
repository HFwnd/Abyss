# M1 monster sprite post-process: key bg -> largest CC -> quantize -> outline -> fit target -> feet_y=181
import os, sys, json
from collections import deque, Counter
from PIL import Image

RAW = sys.argv[1] if len(sys.argv) > 1 else r"D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw"
OUT = r"D:\Abyss\assets\enemies\_review\m1_monsters_v1"
TARGET = {"em01": (120, 70), "em02": (70, 120), "em03": (120, 80),
          "em04": (100, 120), "em05": (90, 60), "em06": (70, 130)}
OUTLINE = (26, 26, 32, 255)  # #1A1A20 not pure black
NAMES = {"em01": "hound", "em02": "bone_archer", "em03": "soul_bat",
         "em04": "iron_guard", "em05": "plague_beetle", "em06": "soul_priest"}


def key_background(img):
    rgb = img.convert("RGB")
    w, h = rgb.size
    px = rgb.load()
    c = Counter()
    for i in range(0, w, 8):
        c[px[i, 0]] += 1
        c[px[i, h - 1]] += 1
    for j in range(0, h, 8):
        c[px[0, j]] += 1
        c[px[w - 1, j]] += 1
    bg = c.most_common(1)[0][0]

    def is_bg(p):
        return abs(p[0] - bg[0]) + abs(p[1] - bg[1]) + abs(p[2] - bg[2]) < 60

    mask = bytearray(w * h)
    dq = deque()
    for i in range(w):
        for j in (0, h - 1):
            if is_bg(px[i, j]) and not mask[j * w + i]:
                mask[j * w + i] = 1
                dq.append((i, j))
    for j in range(h):
        for i in (0, w - 1):
            if is_bg(px[i, j]) and not mask[j * w + i]:
                mask[j * w + i] = 1
                dq.append((i, j))
    while dq:
        x, y = dq.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not mask[ny * w + nx] and is_bg(px[nx, ny]):
                mask[ny * w + nx] = 1
                dq.append((nx, ny))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for y in range(h):
        base = y * w
        for x in range(w):
            if not mask[base + x]:
                r, g, b = px[x, y]
                op[x, y] = (r, g, b, 255)
    return out


def largest_cc(img):
    w, h = img.size
    a = img.split()[3].load()
    seen = bytearray(w * h)
    best = []
    for sy in range(h):
        for sx in range(w):
            i = sy * w + sx
            if seen[i] or a[sx, sy] == 0:
                continue
            comp = [i]
            seen[i] = 1
            dq = deque([(sx, sy)])
            while dq:
                x, y = dq.popleft()
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    j = ny * w + nx
                    if 0 <= nx < w and 0 <= ny < h and not seen[j] and a[nx, ny] > 0:
                        seen[j] = 1
                        comp.append(j)
                        dq.append((nx, ny))
            if len(comp) > len(best):
                best = comp
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    src = img.load()
    for i in best:
        x, y = i % w, i // w
        op[x, y] = src[x, y]
    return out


def process(src_path, out_path, tw, th):
    img = Image.open(src_path)
    sprite = key_background(img)
    sprite = largest_cc(sprite)
    # quantize to <=16 colors (RGB over creature pixels only)
    alpha = sprite.split()[3]
    rgb = sprite.convert("RGB")
    q = rgb.quantize(16, method=Image.MEDIANCUT).convert("RGB")
    sprite = Image.merge("RGBA", (*q.split(), alpha))
    # 1px dark outline: transparent px with opaque 4-neighbor
    w, h = sprite.size
    p = sprite.load()
    edges = []
    for y in range(h):
        for x in range(w):
            if p[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and p[nx, ny][3] > 0:
                        edges.append((x, y))
                        break
    for x, y in edges:
        p[x, y] = OUTLINE
    # crop bbox on alpha
    bbox = sprite.getbbox()
    sprite = sprite.crop(bbox)
    bw, bh = sprite.size
    scale = min(tw / bw, th / bh)
    nw, nh = max(1, int(bw * scale)), max(1, int(bh * scale))
    sprite = sprite.resize((nw, nh), Image.NEAREST)
    # place: centered x=96, feet_y=181
    canvas = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    top = 181 - nh
    left = 96 - nw // 2
    if top < 0:
        s2 = min(tw / nw, 181 / nh)
        nw2, nh2 = int(nw * s2), int(nh * s2)
        sprite = sprite.resize((nw2, nh2), Image.NEAREST)
        nw, nh = nw2, nh2
        top = 181 - nh
        left = 96 - nw // 2
    canvas.alpha_composite(sprite, (left, top))
    canvas.save(out_path)
    return nw, nh


meta = {}
for f in sorted(os.listdir(RAW)):
    if not f.endswith("_raw.png"):
        continue
    stem = f[: -len("_raw.png")]
    mid = stem[:4]
    pose = "idle" if "idle" in stem else "attack"
    tw, th = TARGET[mid]
    dst = os.path.join(OUT, f"{mid}_{NAMES[mid]}_{pose}_01.png")
    nw, nh = process(os.path.join(RAW, f), dst, tw, th)
    meta[f] = {"out": dst, "placed": [nw, nh], "target": [tw, th]}
    print(f, "->", os.path.basename(dst), f"placed {nw}x{nh}")

with open(os.path.join(OUT, "_process_report.json"), "w", encoding="utf-8") as fh:
    json.dump(meta, fh, ensure_ascii=False, indent=1)
print("PROCESS DONE")

# M1 monster rework: remap sprite pixels to rework-order target palettes with limited-color budgets
# Outputs to review staging only; production overwrite happens after user approval.
import os, sys, colorsys
from PIL import Image

REV = r"D:\Abyss\assets\enemies\_review\m1_monsters_v1"
PROD = r"D:\Abyss\assets\enemies"
OUT = os.path.join(REV, "rework")
os.makedirs(OUT, exist_ok=True)
OUTLINE = (26, 26, 32)  # #1A1A20

# (r, g, b, budget) budget=None = unlimited fraction; otherwise max fraction of opaque pixels
PALETTES = {
    "em02": [((0x1A, 0x1A, 0x20), None), ((0x33, 0x3A, 0x31), None), ((0x4A, 0x52, 0x45), None),
             ((0x61, 0x6B, 0x5C), None), ((0x7E, 0x85, 0x78), None), ((0xAE, 0xB5, 0xA0), None),
             ((0xD8, 0xCF, 0xB4), None), ((0x4C, 0x7A, 0x55), None), ((0x6F, 0xAF, 0x7A), 0.20),
             ((0x2A, 0x2A, 0x24), None), ((0x55, 0x55, 0x4A), None)],
    "em03": [((0x1A, 0x1A, 0x20), None), ((0x24, 0x1C, 0x2C), None), ((0x3A, 0x2F, 0x45), None),
             ((0x56, 0x45, 0x63), None), ((0x52, 0x39, 0x4F), None), ((0x6B, 0x4A, 0x6E), None),
             ((0x7E, 0x5B, 0x7E), None), ((0x3E, 0x84, 0x94), None), ((0x5F, 0xB7, 0xC4), None),
             ((0xA8, 0xE0, 0xE8), 0.03), ((0x7A, 0x2A, 0x2A), 0.03)],
    "em04": [((0x1A, 0x1A, 0x20), None), ((0x2A, 0x23, 0x20), None), ((0x4E, 0x30, 0x20), None),
             ((0x7A, 0x4B, 0x2E), None), ((0x9A, 0x6A, 0x45), None), ((0x33, 0x37, 0x3C), None),
             ((0x4A, 0x4F, 0x55), None), ((0x5E, 0x62, 0x68), None), ((0x8C, 0x8F, 0x94), None),
             ((0xED, 0x88, 0x0D), 0.05)],
    "em05": [((0x1A, 0x1A, 0x20), None), ((0x26, 0x2D, 0x18), None), ((0x3A, 0x44, 0x24), None),
             ((0x2E, 0x3A, 0x1C), None), ((0x4B, 0x5A, 0x2E), None), ((0x6B, 0x7D, 0x42), None),
             ((0xA8, 0xC2, 0x4A), None), ((0xD7, 0xE8, 0x6A), 0.15), ((0x55, 0x60, 0x3A), None)],
    "em06": [((0x1A, 0x1A, 0x20), None), ((0x15, 0x1E, 0x2C), None), ((0x2C, 0x3B, 0x52), None),
             ((0x4A, 0x66, 0x83), None), ((0x3E, 0x5B, 0x72), None), ((0x55, 0x7A, 0x96), None),
             ((0x4E, 0x8E, 0x96), None), ((0x7F, 0xD1, 0xD9), None), ((0xBF, 0xF3, 0xF5), 0.02),
             ((0x23, 0x2D, 0x3A), None)],
}

JOBS = {
    "em02": [(os.path.join(PROD, "em02_bone_archer/animations/em02_bone_archer_idle_01.png"), "em02_bone_archer_idle_01.png"),
             (os.path.join(PROD, "em02_bone_archer/animations/em02_bone_archer_attack_01.png"), "em02_bone_archer_attack_01.png")],
    "em04": [(os.path.join(PROD, "em04_iron_guard/animations/em04_iron_guard_idle_01.png"), "em04_iron_guard_idle_01.png"),
             (os.path.join(PROD, "em04_iron_guard/animations/em04_iron_guard_attack_01.png"), "em04_iron_guard_attack_01.png")],
    "em05": [(os.path.join(PROD, "em05_plague_beetle/animations/em05_plague_beetle_idle_01.png"), "em05_plague_bug_idle_01.png")],
    "em06": [(os.path.join(PROD, "em06_soul_priest/animations/em06_soul_priest_idle_01.png"), "em06_soul_priest_idle_01.png"),
             (os.path.join(PROD, "em06_soul_priest/animations/em06_soul_priest_attack_01.png"), "em06_soul_priest_attack_01.png")],
}


def remap(src, dst, pal):
    img = Image.open(src).convert("RGBA")
    px = img.load()
    w, h = img.size
    cols = [p[0] for p in pal]
    limited = {i: p[1] for i, p in enumerate(pal) if p[1] is not None}
    # assign nearest
    assign = {}
    total = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            total += 1
            best, bd = 0, 10**9
            for i, c in enumerate(cols):
                d = (r - c[0])**2 + (g - c[1])**2 + (b - c[2])**2
                if d < bd:
                    bd, best = d, i
            assign[(x, y)] = (best, bd)
    # budget enforcement
    for li, budget in limited.items():
        holders = [(k, v) for k, v in assign.items() if v[0] == li]
        maxn = int(budget * total)
        if len(holders) <= maxn:
            continue
        holders.sort(key=lambda kv: -kv[1][1])  # worst fit first
        for k, v in holders[: len(holders) - maxn]:
            r, g, b, a = px[k[0], k[1]]
            nb, nd = -1, 10**9
            for i, c in enumerate(cols):
                if i == li:
                    continue
                d = (r - c[0])**2 + (g - c[1])**2 + (b - c[2])**2
                if d < nd:
                    nd, nb = d, i
            assign[k] = (nb, nd)
    # write
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    counts = {i: 0 for i in range(len(cols))}
    for (x, y), (i, _) in assign.items():
        op[x, y] = (*cols[i], 255)
        counts[i] += 1
    out.save(dst)
    stats = ", ".join(f"#{cols[i][0]:02X}{cols[i][1]:02X}{cols[i][2]:02X}={counts[i]*100//max(1,total)}%" for i in sorted(counts, key=lambda i: -counts[i])[:6])
    # saturation check
    hi = 0
    for (x, y), (i, _) in assign.items():
        c = cols[i]
        mx, mn = max(c), min(c)
        if mx == 0:
            continue
        l = (mx + mn) / 510
        s = (mx - mn) / (mx + mn) if l <= 0.5 else (mx - mn) / (510 - mx - mn)
        if s > 0.85:
            hi += 1
    print(os.path.basename(dst), f"saturated>0.85: {hi*100/max(1,total):.1f}%", "|", stats)


for mid, jobs in JOBS.items():
    for src, name in jobs:
        if os.path.exists(src):
            remap(src, os.path.join(OUT, name), PALETTES[mid])
        else:
            print("SKIP missing", src)
print("REMAP DONE (staging)")

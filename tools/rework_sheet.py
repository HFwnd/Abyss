# rework contact sheet + hard verification metrics
import os
from PIL import Image, ImageDraw, ImageFont

OUT = r"D:\Abyss\assets\enemies\_review\m1_monsters_v1\rework"
BG = (30, 34, 34, 255)
FILES = [
    ("em02_bone_archer_idle_01.png", "EM02 idle"), ("em02_bone_archer_attack_01.png", "EM02 attack"),
    ("em03_soul_bat_idle_01.png", "EM03 idle"), ("em03_soul_bat_attack_01.png", "EM03 attack"),
    ("em04_iron_guard_idle_01.png", "EM04 idle"), ("em04_iron_guard_attack_01.png", "EM04 attack"),
    ("em05_plague_bug_idle_01.png", "EM05 idle"), ("em05_plague_bug_attack_01.png", "EM05 attack(自爆蓄力)"),
    ("em06_soul_priest_idle_01.png", "EM06 idle"), ("em06_soul_priest_attack_01.png", "EM06 attack"),
]
try:
    font = ImageFont.truetype("consola.ttf", 12)
    fc = ImageFont.truetype("msyh.ttc", 13)
except Exception:
    font = fc = ImageFont.load_default()

W, H = 4 * 220 + 60, 2 * 250 + 70
sheet = Image.new("RGB", (W, H), (30, 34, 34))
d = ImageDraw.Draw(sheet)
d.text((20, 8), "M1 rework contact sheet (1:1, 9 frames + EM01 unchanged)", fill=(200, 200, 190), font=font)

report = []
for i, (f, label) in enumerate(FILES):
    p = os.path.join(OUT, f)
    if not os.path.exists(p):
        report.append(f"{f}: MISSING")
        continue
    img = Image.open(p).convert("RGBA")
    px = img.load()
    total = black = hi = 0
    colors = {}
    for y in range(192):
        for x in range(192):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            total += 1
            if (r, g, b) in ((0, 0, 0), (2, 2, 2)):
                black += 1
            mx, mn = max(r, g, b), min(r, g, b)
            l = (mx + mn) / 510
            s = 0 if mx == mn else ((mx - mn) / (mx + mn) if l <= 0.5 else (mx - mn) / (510 - mx - mn))
            if s > 0.85:
                hi += 1
            colors[(r, g, b)] = colors.get((r, g, b), 0) + 1
    dom = sorted(colors.items(), key=lambda kv: -kv[1])[:3]
    dom_s = " ".join(f"#{r:02X}{g:02X}{b:02X}:{c*100//max(1,total)}%" for (r, g, b), c in dom)
    ncolors = len(colors)
    report.append(f"{f}: colors={ncolors} pure_black={black*100/max(1,total):.2f}% sat>0.85={hi*100/max(1,total):.2f}% | {dom_s}")
    x = 40 + (i % 4) * 220
    y = 40 + (i // 4) * 250
    d.text((x, y), label, fill=(220, 214, 196), font=fc)
    sheet.paste(img, (x + 8, y + 24), img)
    d.line([(x + 8, y + 24 + 181), (x + 200, y + 24 + 181)], fill=(90, 100, 100), width=1)

sheet.save(os.path.join(OUT, "contact_sheet_rework.png"))
with open(os.path.join(OUT, "verify_report.txt"), "w", encoding="utf-8") as fh:
    fh.write("\n".join(report))
print("\n".join(report))
print("REWORK SHEET DONE")

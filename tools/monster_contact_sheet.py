# contact sheet: 6 monsters x (idle|attack), 1:1 + grayscale strip
import os
from PIL import Image, ImageDraw, ImageFont

OUT = r"D:\Abyss\assets\enemies\_review\m1_monsters_v1"
NAMES = {"em01": "hound", "em02": "bone_archer", "em03": "soul_bat",
         "em04": "iron_guard", "em05": "plague_beetle", "em06": "soul_priest"}
CN = {"em01": "EM01 深渊猎犬", "em02": "EM02 骨弓手", "em03": "EM03 噬魂蝠",
      "em04": "EM04 铁壳守卫", "em05": "EM05 腐爆虫", "em06": "EM06 缚魂祭司"}
BG = (30, 34, 34, 255)
CELL_W, CELL_H, PAD = 440, 236, 24
W = PAD * 2 + CELL_W * 2
H = PAD * 2 + CELL_H * 6

sheet = Image.new("RGBA", (W, H), BG)
gray = Image.new("RGBA", (W, H), BG)
try:
    font = ImageFont.truetype("consola.ttf", 14)
    font_cn = ImageFont.truetype("msyh.ttc", 15)
except Exception:
    font = ImageFont.load_default()
    font_cn = font
d = ImageDraw.Draw(sheet)
dg = ImageDraw.Draw(gray)
d.text((PAD, 6), "M1 monsters batch1 contact sheet (1:1 192x192 / left idle, right attack)", fill=(200, 200, 190, 255), font=font)
dg.text((PAD, 6), "grayscale check (same layout)", fill=(200, 200, 190, 255), font=font)

for r, mid in enumerate(["em01", "em02", "em03", "em04", "em05", "em06"]):
    y = PAD + r * CELL_H + 18
    d.text((PAD, y), CN[mid], fill=(220, 214, 196, 255), font=font_cn)
    dg.text((PAD, y), CN[mid], fill=(220, 214, 196, 255), font=font_cn)
    for c, pose in enumerate(["idle", "attack"]):
        x = PAD + c * CELL_W + 130
        name = f"{mid}_{NAMES[mid]}_{pose}_01.png"
        img = Image.open(os.path.join(OUT, name)).convert("RGBA")
        # feet baseline marker at y=181
        d.line([(x, y + 30 + 181), (x + 192, y + 30 + 181)], fill=(90, 100, 100, 255), width=1)
        dg.line([(x, y + 30 + 181), (x + 192, y + 30 + 181)], fill=(90, 100, 100, 255), width=1)
        sheet.alpha_composite(img, (x, y + 30))
        g = img.convert("RGBA")
        px = g.load()
        for j in range(192):
            for i in range(192):
                pr, pg, pb, pa = px[i, j]
                if pa > 0:
                    lum = (pr * 299 + pg * 587 + pb * 114) // 1000
                    px[i, j] = (lum, lum, lum, pa)
        gray.alpha_composite(g, (x, y + 30))
        d.text((x + 4, y + 14), f"{name}  1:1", fill=(160, 160, 152, 255), font=font)

sheet.convert("RGB").save(os.path.join(OUT, "contact_sheet_batch4.png"))
gray.convert("RGB").save(os.path.join(OUT, "contact_sheet_batch4_gray.png"))
print("SHEETS DONE", sheet.size)

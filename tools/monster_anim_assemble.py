# M1 batch2: sequence assembly (move 6-frame cycle w/ bob), gif previews, contact sheet
import os, sys
from PIL import Image, ImageDraw, ImageFont

REV2 = r"D:\Abyss\assets\enemies\_review\m1_monsters_v2"
FR = os.path.join(REV2, "frames")
OUT = os.path.join(REV2, "deliver")
os.makedirs(OUT, exist_ok=True)
GROUPS = {"em01": "hound", "em02": "bone_archer", "em03": "soul_bat",
          "em04": "iron_guard", "em05": "plague_bug", "em06": "soul_priest"}
BOB = [0, -1, -2, -1, 0, -1]  # move 6-frame vertical offsets (<=2px)
SEQ_MOVE = [1, 2, 3, 4, 3, 2]

def load(mid, kind, idx):
    # post 输出命名不含怪名：em04_move04.png / em04_tel03.png（带怪名的旧文件已挪 _old_v2a）
    name = f"{mid}_{'tel' if kind == 'telegraph' else 'move'}{idx:02d}.png"
    p = os.path.join(FR, name)
    return Image.open(p).convert("RGBA") if os.path.exists(p) else None

def build_move(mid):
    frames = []
    for i, src in enumerate(SEQ_MOVE):
        img = load(mid, "move", src)
        if img is None: return 0
        frames.append((img, BOB[i]))
    n = 0
    for i, (img, dy) in enumerate(frames, 1):
        canvas = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        canvas.alpha_composite(img, (0, dy))
        canvas.save(os.path.join(OUT, f"{mid}_{GROUPS[mid]}_move_{i:02d}.png"))
        n += 1
    return n

def build_tele(mid):
    n = 0
    for i in (1, 2, 3):
        img = load(mid, "telegraph", i)
        if img is None: continue
        img.save(os.path.join(OUT, f"{mid}_{GROUPS[mid]}_telegraph_{i:02d}.png"))
        n += 1
    return n

def gif(mid, kind, files, fps):
    imgs = [Image.open(os.path.join(OUT, f)).convert("RGBA") for f in files if os.path.exists(os.path.join(OUT, f))]
    if len(imgs) < 2: return
    bg = Image.new("RGB", (192, 192), (30, 34, 34))
    dur = int(1000 / fps)
    imgs[0].save(os.path.join(OUT, f"preview_{mid}_{kind}.gif"), save_all=True,
                 append_images=imgs[1:], duration=dur, loop=0, transparency=0, disposal=2)

def sheet():
    names = []
    for mid in GROUPS:
        for i in range(1, 7): names.append(f"{mid}_{GROUPS[mid]}_move_{i:02d}.png")
        for i in (1, 2, 3): names.append(f"{mid}_{GROUPS[mid]}_telegraph_{i:02d}.png")
    cols, cell = 9, 208
    rows = (len(names) + cols - 1) // cols
    W, H = cols * cell + 40, rows * 236 + 50
    sheet = Image.new("RGB", (W, H), (30, 34, 34))
    d = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("consola.ttf", 10)
        fc = ImageFont.truetype("msyh.ttc", 14)
    except Exception:
        font = fc = ImageFont.load_default()
    d.text((20, 6), "M1 batch2A: move x6 + telegraph x3 (1:1, per monster rows of 6+3)", fill=(200,200,190), font=font)
    gray = sheet.copy()
    dg = ImageDraw.Draw(gray)
    for i, f in enumerate(names):
        p = os.path.join(OUT, f)
        if not os.path.exists(p): continue
        x = 20 + (i % cols) * cell
        y = 40 + (i // cols) * 236
        img = Image.open(p).convert("RGBA")
        d.text((x, y), f.replace(".png", ""), fill=(170,170,160), font=font)
        d.line([(x, y + 20 + 181), (x + 192, y + 20 + 181)], fill=(90,100,100), width=1)
        sheet.paste(img, (x, y + 20), img)
        g = img.copy()
        px = g.load()
        for yy in range(192):
            for xx in range(192):
                r, gg, b, a = px[xx, yy]
                if a > 0:
                    lum = (r*299 + gg*587 + b*114) // 1000
                    px[xx, yy] = (lum, lum, lum, a)
        gray.paste(g, (x, y + 20), g)
    sheet.save(os.path.join(REV2, "contact_sheet_2A.png"))
    gray.save(os.path.join(REV2, "contact_sheet_2A_gray.png"))
    return len(names)

if __name__ == "__main__":
    total = 0
    for mid in GROUPS:
        a = build_move(mid); b = build_tele(mid)
        gif(mid, "move", [f"{mid}_{GROUPS[mid]}_move_{i:02d}.png" for i in range(1, 7)], 12)
        gif(mid, "telegraph", [f"{mid}_{GROUPS[mid]}_telegraph_{i:02d}.png" for i in (1, 2, 3)], 10)
        print(mid, "move", a, "tele", b)
        total += a + b
    print("sheet frames:", sheet())
    print("TOTAL:", total)

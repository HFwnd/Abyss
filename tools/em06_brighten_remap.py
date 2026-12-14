# EM06 brighten (x2.2) then remap to blue palette — staging only
import os
from PIL import Image

src_txt = open(r"D:\Abyss\tools\monster_palette_remap.py", encoding="utf-8").read()
ns = {}
exec(src_txt[: src_txt.index("for mid, jobs in JOBS.items()")], ns)
remap, PALETTES, OUT, PROD = ns["remap"], ns["PALETTES"], ns["OUT"], ns["PROD"]

BRIGHT = r"D:\Abyss\assets\enemies\_review\m1_monsters_v1\rework\em06_brightened"
os.makedirs(BRIGHT, exist_ok=True)
for f in ("em06_soul_priest_idle_01.png", "em06_soul_priest_attack_01.png"):
    img = Image.open(os.path.join(PROD, "em06_soul_priest/animations", f)).convert("RGBA")
    px = img.load()
    for y in range(192):
        for x in range(192):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            px[x, y] = (min(255, int(r * 2.2)), min(255, int(g * 2.2)), min(255, int(b * 2.2)), a)
    tmp = os.path.join(BRIGHT, f)
    img.save(tmp)
    remap(tmp, os.path.join(OUT, f), PALETTES["em06"])
print("EM06 BRIGHTEN+REMAP DONE")

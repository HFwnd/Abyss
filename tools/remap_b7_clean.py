# remap b7/b8 outputs: em03 pair + em05 attack (staging only)
import os
from PIL import Image
import importlib.util
spec = importlib.util.spec_from_file_location("remap", r"D:\Abyss\tools\monster_palette_remap.py")
# reuse PALETTES via import without executing JOBS loop: read module then call remap manually
src = open(r"D:\Abyss\tools\monster_palette_remap.py", encoding="utf-8").read()
ns = {}
exec(src[: src.index("for mid, jobs in JOBS.items()")], ns)
remap = ns["remap"]
PALETTES = ns["PALETTES"]
OUT = ns["OUT"]
REV = ns["REV"]

jobs = [
    (os.path.join(REV, "em03_soul_bat_idle_01.png"), "em03_soul_bat_idle_01.png", "em03"),
    (os.path.join(REV, "em03_soul_bat_attack_01.png"), "em03_soul_bat_attack_01.png", "em03"),
    (os.path.join(REV, "em05_plague_beetle_attack_01.png"), "em05_plague_bug_attack_01.png", "em05"),
]
for src_path, name, mid in jobs:
    if os.path.exists(src_path):
        remap(src_path, os.path.join(OUT, name), PALETTES[mid])
    else:
        print("SKIP missing", src_path)
print("B7/B8 REMAP DONE")

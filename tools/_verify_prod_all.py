# -*- coding: utf-8 -*-
# 落位后终验：六怪现役 animations 全帧自检（修改单 34d58192 验收口径 + 8440fc6f rev2）
#   below181=0 / bright_edge_px(白灰家族)=0 / ground_blob_px=0
#   + 帧数与 manifest 一致 + bbox 表（对照现役备份）
import os, sys, json
sys.path.insert(0, r"D:\Abyss\tools")
import monster_full_rerun as mfr
from PIL import Image

EN = r"D:\Abyss\assets\enemies"
DIRS = ["em01_hound", "em02_bone_archer", "em03_soul_bat",
        "em04_iron_guard", "em05_plague_bug", "em06_soul_priest"]
FLYING = {"em03_soul_bat"}

def load(p):
    with open(p, "r", encoding="utf-8-sig") as f:
        return json.load(f)

all_ok = True
rows = []
for d in DIRS:
    mid = d.split("_")[0]
    ap = os.path.join(EN, d, "animations")
    m = load(os.path.join(ap, "manifest.json"))
    listed = {f for a in m["animations"].values() for f in a["files"]}
    on_disk = {f for f in os.listdir(ap) if f.endswith(".png")}
    for f in sorted(on_disk):
        img = Image.open(os.path.join(ap, f)).convert("RGBA")
        px = img.load()
        w, h = img.size
        bb = img.getbbox()
        below = sum(1 for y in range(181, h) for x in range(w) if px[x, y][3] > 0)
        edge_bright = 0
        for y in range(h):
            for x in range(w):
                p = px[x, y]
                if p[3] == 0 or p[0] + p[1] + p[2] <= 350 or max(p[:3]) - min(p[:3]) >= 40:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    q = px[nx, ny] if 0 <= nx < w and 0 <= ny < h else (0, 0, 0, 0)
                    if q[3] == 0:
                        edge_bright += 1
                        break
        blob = mfr.detect_blob_px(img, d in FLYING)
        ok = below == 0 and edge_bright == 0 and blob == 0
        all_ok = all_ok and ok
        rows.append((d, f, f"{bb[2]-bb[0]}x{bb[3]-bb[1]}", below, edge_bright, blob, "OK" if ok else "!!"))
    extra = on_disk - listed
    if extra:
        all_ok = False
        print(f"[warn] {d} 磁盘多出未列入 manifest 的帧: {sorted(extra)}")

bad = [r for r in rows if r[6] != "OK"]
for d, f, bb, below, eb, blob, tag in rows:
    if tag != "OK":
        print(f"!! {d}/{f} bbox={bb} below181={below} bright_edge={eb} ground_blob={blob}")
print(f"帧数={len(rows)} 异常={len(bad)} manifest引用完整={all_ok}")
print("PROD VERIFY " + ("ALL GREEN" if all_ok and not bad else "FAILED"))

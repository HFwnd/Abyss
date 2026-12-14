# -*- coding: utf-8 -*-
"""第三轮：em03 idle 强展翼（dn 0.42）、em06 attack 水平刺（dn 0.80）。"""
import sys, json, time
sys.path.insert(0, r"D:\Abyss\tools")
import monster_full_rerun as mfr

REGEN = [
    ("em03", "idle",
     "hovering in place, both ragged membranous wings spread wide open upward, V shaped wings raised high above back, wing membranes fully stretched, exposed ribs, bright cyan soul glow in chest",
     0.42, 20261354),
    ("em06", "attack",
     "casting a burst forward, wooden staff held horizontally pointing forward, staff thrust level with shoulder pointing at viewer side, lantern flaring bright cyan burst, body leaning forward, chains whipping forward, low wide stance",
     0.80, 20261363),
]

log = []
for mid, name, pos, dn, seed in REGEN:
    mfr.MID = mid
    pdir = mfr.ROOT + "\\" + f"{mid}_preview"
    anchor = pdir + r"\..\\" + f"{mid}_anchor\\anchor_768.png"
    name_b = mfr.comfy_upload(anchor, f"rr_anchor_{mid}_768.png")
    t0 = time.perf_counter()
    pid = mfr.comfy_submit(name_b, pos, seed, dn, f"abyss_full_rerun/{mid}_{name}_r3")
    fn, sub = mfr.comfy_fetch(pid)
    with open(pdir + r"\raw_768\\" + f"{mid}_{name}_raw.png", "wb") as fp:
        fp.write(mfr.comfy_view(fn, sub))
    log.append({"mid": mid, "name": name, "seed": seed, "denoise": dn, "seconds": round(time.perf_counter() - t0, 1)})
    print(f"[gen3] {mid}/{name} seed={seed} dn={dn}")
with open(mfr.ROOT + r"\gen_log_wave3.json", "w", encoding="utf-8") as fp:
    json.dump(log, fp, ensure_ascii=False, indent=2)
print("GEN WAVE3 DONE")

# -*- coding: utf-8 -*-
"""第二轮校准重 gen（目检回环）：姿势张力不足/语义反转/关键元素缺失的 10 帧。
换新 seed（s0+100+idx），dn 上调 + prompt 强化；重 gen 后 run_post 全帧重跑（复用未重 gen 的 raw）。"""
import sys
sys.path.insert(0, r"D:\Abyss\tools")
import monster_full_rerun as mfr

REGEN = {
    "em01": [
        ("tel01", "subtle crouch, body pressed lower, head lowering a little, red eyes slightly brighter", 0.66, 20261331),
        ("tel02", "front body pressed low to the ground, hind legs coiled ready to pounce, head low, red eyes glowing bright", 0.72, 20261332),
        ("tel03", "extremely low crouch flattened to the ground, hind legs fully coiled beneath, head almost touching the ground, red eyes at maximum brightness, clearly about to lunge", 0.78, 20261333),
        ("attack", "lunging bite forward, jaws wide open mid-strike, front claws reaching far forward, body stretched low and far forward mid pounce", 0.76, 20261334),
        ("hurt_01", "flinching backward from a hit, head ducked, body recoiling sideways, ribs twisted, red eyes flaring wide", 0.62, 20261335),
        ("death_01", "dying collapsed on the ground, body lying flat sideways on the ground, legs splayed limp, head on the ground, red eyes dim and fading", 0.70, 20261336),
    ],
    "em02": [
        ("attack", "releasing an arrow, bone bow fully extended forward at release, arms outstretched, body recoiling from the shot, green arrow glow streaking forward", 0.76, 20261341),
    ],
    "em03": [
        ("idle", "hovering in place, both ragged membranous wings spread wide open, exposed ribs, bright cyan soul glow in chest", 0.30, 20261351),
        ("tel03", "wings pulled in tight above back, body leaning far back coiled ready to dive, chest cyan glow at maximum", 0.78, 20261352),
        ("attack", "diving strike downward-forward, wings swept back and folded tight, body lunging far forward-down, jaws open, chest cyan glow flaring", 0.76, 20261353),
    ],
    "em06": [
        ("idle", "floating still, robe hanging straight, wooden staff held vertical at one side, small pale cyan lantern glowing clearly at the staff top, broken chains drifting slowly", 0.30, 20261361),
        ("attack", "casting a burst forward, staff thrust horizontally forward level with shoulder, lantern flaring bright cyan burst at staff tip, body leaning forward, chains whipping forward", 0.76, 20261362),
    ],
}

log = {}
for mid, items in REGEN.items():
    mfr.MID = mid  # comfy_submit 用全局 MID 拼 desc
    c = mfr.CONF[mid]
    pdir = mfr.ROOT + "\\" + f"{mid}_preview"
    rdir = pdir + r"\raw_768"
    anchor = pdir + r"\..\\" + f"{mid}_anchor\\anchor_768.png"
    name_b = mfr.comfy_upload(anchor, f"rr_anchor_{mid}_768.png")
    entries = []
    for name, pos, dn, seed in items:
        t0 = __import__("time").perf_counter()
        pid = mfr.comfy_submit(name_b, pos, seed, dn, f"abyss_full_rerun/{mid}_{name}_r2")
        fn, sub = mfr.comfy_fetch(pid)
        with open(rdir + "\\" + f"{mid}_{name}_raw.png", "wb") as fp:
            fp.write(mfr.comfy_view(fn, sub))
        dt = __import__("time").perf_counter() - t0
        entries.append({"name": name, "seed": seed, "denoise": dn, "seconds": round(dt, 1)})
        print(f"[gen2] {mid}/{name} seed={seed} dn={dn} {dt:.1f}s")
    log[mid] = entries
import json
with open(mfr.ROOT + r"\gen_log_wave2.json", "w", encoding="utf-8") as fp:
    json.dump(log, fp, ensure_ascii=False, indent=2)
print("GEN WAVE2 DONE")

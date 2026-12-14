# -*- coding: utf-8 -*-
# 任务单 ab58956e/024e4fbf：manifest 全量更新（54 帧转正 + em01 换新）
import json, os

EN = "D:\\Abyss\\assets\\enemies"
DIRS = {
    "em01_hound": "hound",
    "em02_bone_archer": "bone_archer",
    "em03_soul_bat": "soul_bat",
    "em04_iron_guard": "iron_guard",
    "em05_plague_bug": "plague_bug",
    "em06_soul_priest": "soul_priest",
}
SHADOW_NOTE = "2026-12-08 shadow-strip 管线（tools/monster_anim_post.py strip_ground_shadow：y181 基线切+贴地带描边剥落）"

def load(p):
    with open(p, "r", encoding="utf-8-sig") as f:  # em02–em06 由 ConvertTo-Json 生成带 BOM
        return json.load(f)

def save(p, d):
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write("\n")

def frames(name, n):
    stem = name.rsplit("_", 1)[0]
    return [f"{name.rsplit('_', 1)[0]}_{i:02d}.png" for i in range(1, n + 1)]

for d, short in DIRS.items():
    ap = os.path.join(EN, d, "animations")
    mp = os.path.join(ap, "manifest.json")
    m = load(mp)
    anim = m["animations"]
    if d == "em01_hound":
        # 换新版 idle/attack + 第二批 move/telegraph；hurt/death 保留 M0 老版素材
        anim["move"] = {"fps": 12, "loop": True, "files": frames("em01_hound_move_x", 6)}
        anim["telegraph"] = {"fps": 10, "loop": False, "files": frames("em01_hound_telegraph_x", 3)}
        m["display_name"] = "深渊猎犬（M1 正式版 v2：炭黑新版 idle/attack + 第二批 move/telegraph）"
        m["source"] = ("ComfyUI waiIllustriousSDXL_v170; idle/attack=em01_new 炭黑重制版; "
                       "move/telegraph=monster_anim_gen_2a.ps1 img2img dn0.55 steps30 cfg6.5 dpmpp_2m/karras "
                       "seed 随机未记录; NN 192x192/16色量化/1px描边#1A1A20/feet_y=181; " + SHADOW_NOTE)
        m["note"] = ("M1 v2：idle/attack 换炭黑新版（老版挪 _review/m1_monsters_v2/em01_m0_backup/）；"
                     "move×6/telegraph×3 第二批转正（deliver 已带怪名直接落位）；"
                     "hurt/death 仍为 M0 老版素材（蓝身旧配色），待补帧单重生成以统一风格。")
    else:
        anim["move"] = {"fps": 12, "loop": True, "files": frames(f"{d}_move_x", 6)}
        anim["telegraph"] = {"fps": 10, "loop": False, "files": frames(f"{d}_telegraph_x", 3)}
        base = m.get("display_name", d)
        if "第二批" not in base:
            m["display_name"] = base + "·第二批已转正"
        src = m.get("source", "ComfyUI waiIllustriousSDXL_v170")
        if "shadow-strip" not in src:
            m["source"] = src + "; 第二批 move/telegraph: monster_anim_gen_2a.ps1 img2img dn0.55 steps30 cfg6.5 "
            "dpmpp_2m/karras seed 随机未记录; " + SHADOW_NOTE
        note = m.get("note", "")
        m["note"] = (note + "；" if note else "") + "2026-12-11 第二批 move×6/telegraph×3 转正落位（shadow-strip 去阴影管线）。"
    save(mp, m)
    # 自查：files 引用的 png 全部存在
    missing = [f for a in m["animations"].values() for f in a["files"] if not os.path.exists(os.path.join(ap, f))]
    total = sum(len(a["files"]) for a in m["animations"].values())
    print(f"{d}: anims={list(m['animations'])} files={total} missing={missing}")
print("MANIFEST UPDATE DONE")

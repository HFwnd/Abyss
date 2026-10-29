#!/usr/bin/env python3
"""Build the animation map for ch01_fei / ch02_ling from the cropped Shaia set.

Run from the project root:
    python tools/build_anim_map.py
"""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CROPPED = ROOT / "art_source" / "derived" / "shaia_192x192"
OUT = ROOT / "art_source" / "derived" / "anim_map.json"

CANVAS = {"w": 192, "h": 192, "feet_y": 181, "sprite_offset": [0, -85]}


def g(folder: str, prefix: str):
    """Return cropped frame paths relative to the cropped root, sorted."""
    files = sorted((CROPPED / folder).glob(prefix + "*.png"))
    if not files:
        raise SystemExit(f"no frames for {folder}/{prefix}")
    return [f"{folder}/{p.name}" for p in files]


def anim(files, fps, loop=False, note=""):
    entry = {"files": files, "fps": fps, "loop": loop}
    if note:
        entry["note"] = note
    return entry


# --- shared core -----------------------------------------------------------
IDLE = g("sprites_common", "common_00_idle_stand_A")
RUN = g("sprites_common", "common_12_run")
JUMP_RISE = [
    "sprites_common/common_21_jump_begin01.png",
    "sprites_common/common_21_jump_up01.png",
    "sprites_common/common_21_jump01.png",
]
JUMP_FALL = g("sprites_common", "common_21_jump_down")
DASH = g("sprites_append", "common_12_guard_dash")
LIGHT_1 = g("sprites_attack", "attack_01_cobination01")
LIGHT_2 = g("sprites_attack", "attack_02_cobination02")
LIGHT_3 = g("sprites_attack", "attack_03_cobination03")
AIR_ATTACK = g("sprites_attack", "attack_21_jump_attack")
HURT = [
    "sprites_damage/damage_01_damage_head.png",
    "sprites_damage/damage_02_damage_body.png",
    "sprites_damage/damage_11_blow_begin01.png",
]
DEATH_PLACEHOLDER = (
    g("sprites_damage", "damage_11_blow_begin")
    + g("sprites_damage", "damage_11_blow_landing_A")
    + ["sprites_damage/damage_11_blow_lying_A01.png"]
)
BLOCK = g("sprites_common", "common_31_guard_stand")
HEAVY = g("sprites_attack", "attack_04_cobination04")
DASH_ATTACK = (
    g("sprites_attack", "attack_06_run_kick_begin")
    + g("sprites_attack", "attack_06_run_kick_0")
    + g("sprites_attack", "attack_06_run_kick_end")
)
ENCHANT = g("special", "special_06_enchant")
MAGIC = (
    ["special/special_07_magic_begin_01.png"]
    + g("special", "special_07_magic_loop")
    + ["special/special_07_magic_end_01.png"]
)
ULTIMATE = g("special", "special_11_Ultimate")
CIRCLE_SLASH = g("special", "special_03_circle_slash")
THROUGH = g("special", "special_05_through")

CORE = {
    "idle": anim(IDLE, 8, True),
    "run": anim(RUN, 12, True),
    "jump_rise": anim(JUMP_RISE, 12, False, "起跳过渡，可在 M0 手感阶段补帧"),
    "jump_fall": anim(JUMP_FALL, 12),
    "dash": anim(DASH, 15, False, "盾冲底图；正式版改为普通冲刺"),
    "light_1": anim(LIGHT_1, 15),
    "light_2": anim(LIGHT_2, 15),
    "light_3": anim(LIGHT_3, 15),
    "air_attack": anim(AIR_ATTACK, 12),
    "hurt": anim(HURT, 12),
    "death": anim(DEATH_PLACEHOLDER, 10, False, "占位：击飞+落地+躺下；需新画 5–8 帧正式死亡"),
    "block": anim(BLOCK, 8, True),
}

FEI = dict(CORE)
FEI.update(
    {
        "heavy": anim(HEAVY, 12),
        "charge_slash": anim(CIRCLE_SLASH, 14),
        "dash_attack": anim(DASH_ATTACK, 15),
        "element_enchant": anim(ENCHANT, 12, False, "附魔循环待定"),
        "element_ray": anim(MAGIC, 12),
        "shield": anim(BLOCK, 8, True, "复用格挡帧；护盾值表现走 VFX 层"),
        "sacrifice_charge": anim(ULTIMATE, 8, False, "占位：蓄力 2 帧，需补帧"),
        "ultimate_enhanced": anim(ULTIMATE, 8, False, "演出层单独做，帧只做身体"),
    }
)
FEI_MISSING = [
    "down_slam",
    "block_counter",
    "perfect_block_counter",
    "element_attack",
    "enchant_cancel",
    "summon_book",
    "fusion_summon",
]

LING = dict(CORE)
LING.update(
    {
        "heavy": anim(HEAVY, 12),
        "dash_attack": anim(DASH_ATTACK, 15),
        "element_enchant": anim(ENCHANT, 12),
        "element_ray": anim(MAGIC, 12),
        "sword_throw": anim(THROUGH, 14, False, "占位：贯穿冲刺帧，投剑需重绘手部"),
        "ultimate_enhanced": anim(ULTIMATE, 8, False, "演出层单独做"),
    }
)
LING.pop("block")
LING_MISSING = [
    "block / block_counter / perfect_block_counter（泠不拥有）",
    "down_slam",
    "element_attack",
    "enchant_cancel",
    "summon_book",
    "fusion_summon",
]

data = {
    "generated_by": "tools/build_anim_map.py",
    "source_set": "Ruin Runners Shaia (picopico256), cropped 192x192",
    "canvas": CANVAS,
    "characters": {
        "ch01_fei": {
            "display_name": "绋",
            "weapon": "greatsword + block",
            "animations": FEI,
            "missing": FEI_MISSING,
        },
        "ch02_ling": {
            "display_name": "泠",
            "weapon": "dual short swords + sword_throw",
            "animations": LING,
            "missing": LING_MISSING,
        },
    },
}

OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")

for name, char in data["characters"].items():
    total = sum(len(a["files"]) for a in char["animations"].values())
    print(f"{name}: {len(char['animations'])} animations, {total} frames, missing {len(char['missing'])}")
print("wrote", OUT)

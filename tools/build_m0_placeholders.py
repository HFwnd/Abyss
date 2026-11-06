#!/usr/bin/env python3
"""把 192 占位帧复制进 res://assets，并生成动画清单。

M0 阶段主角先用 Shaia 裁切帧占位（外观后续替换为绋），敌人先用
skeleton 占位（外观后续替换为深渊猎犬）。所有文件名带 `_placeholder`，
按《美术资源查找规范》§6.2 的 `<前缀>_<ID>_<动作>_<帧号>` 命名。

用法（从项目根运行）：
  python tools/build_m0_placeholders.py
"""
from __future__ import annotations

import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DERIVED = ROOT / "art_source" / "derived"
ASSETS = ROOT / "assets"

FEI_SRC = DERIVED / "shaia"
HOUND_SRC = DERIVED / "skeleton_192x192"

# 主角直接使用 Shaia 原始 256×256 帧（不再裁 192，避免攻击帧剑身被切）。
# 脚底基线：原始 192 裁切框 top=64 + 原 181 = 245；锚点 x：36 + 96 = 132。
FEI_CANVAS = [256, 256]
FEI_FEET_Y = 245
FEI_ANCHOR_X = 132

FEI_CORE = [
    "idle", "run", "jump_rise", "jump_fall", "dash",
    "light_1", "light_2", "light_3", "air_attack", "hurt", "death",
    "heavy", "dash_attack", "block", "crouch", "crouch_attack",
    "knockdown", "getup",
]

# 深渊猎犬占位：从 skeleton 里挑最接近的组
HOUND_MAP = {
    "idle": (["common_01_idle01.png"], 6, True),
    "move": ([f"common_11_walk{i:02d}.png" for i in range(2, 9)], 12, True),
    "telegraph": (["attack_01_sword01.png"], 10, False),
    "attack": ([f"attack_01_sword{i:02d}.png" for i in range(2, 7)], 15, False),
    "hurt": (["damage_01_damage_head.png", "damage_02_damage_body.png"], 12, False),
    "death": (["damage_11_blow_begin01.png", "damage_11_blow_air01.png", "damage_11_blow_landing01.png"], 10, False),
}


def two(n: int) -> str:
    return f"{n:02d}"


def copy_fei() -> None:
    anim_map = json.loads((DERIVED / "anim_map.json").read_text(encoding="utf-8"))
    src_anims = anim_map["characters"]["ch01_fei"]["animations"]
    out_dir = ASSETS / "characters" / "ch01_fei" / "animations"
    out_dir.mkdir(parents=True, exist_ok=True)

    manifest = {
        "character": "ch01_fei",
        "display_name": "绋（M0 占位：Shaia 原始 256）",
        "canvas": FEI_CANVAS,
        "feet_y": FEI_FEET_Y,
        "anchor_x": FEI_ANCHOR_X,
        "source": "Ruin Runners Shaia (picopico256), art_source/derived/shaia",
        "placeholder": True,
        "animations": {},
    }

    for action in FEI_CORE:
        if action in src_anims:
            info = src_anims[action]
            files = info["files"]
            fps = info["fps"]
            loop = bool(info.get("loop"))
        elif action == "down_slam":
            # 缺失动作：先用空中攻击帧占位
            info = src_anims["air_attack"]
            files, fps, loop = info["files"], 12, False
        else:
            continue

        out_files: list[str] = []
        for i, rel in enumerate(files, 1):
            src = FEI_SRC / rel
            if not src.exists():
                raise FileNotFoundError(src)
            name = f"ch01_fei_{action}_{two(i)}_placeholder.png"
            shutil.copy2(src, out_dir / name)
            out_files.append(name)

        manifest["animations"][action] = {"fps": fps, "loop": loop, "files": out_files}

    # down_slam 用 air_attack 的帧复制一份
    if "down_slam" not in manifest["animations"]:
        files, fps, loop = src_anims["air_attack"]["files"], 12, False
        out_files = []
        for i, rel in enumerate(files, 1):
            src = FEI_SRC / rel
            name = f"ch01_fei_down_slam_{two(i)}_placeholder.png"
            shutil.copy2(src, out_dir / name)
            out_files.append(name)
        manifest["animations"]["down_slam"] = {"fps": fps, "loop": loop, "files": out_files}

    (out_dir / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(f"fei: {len(manifest['animations'])} animations -> {out_dir}")


def copy_hound() -> None:
    out_dir = ASSETS / "enemies" / "em01_hound" / "animations"
    out_dir.mkdir(parents=True, exist_ok=True)

    manifest = {
        "character": "em01_hound",
        "display_name": "深渊猎犬（M0 占位：skeleton）",
        "canvas": [192, 192],
        "feet_y": 181,
        "source": "Ruin Runners skeleton (picopico256), art_source/derived/skeleton_192x192",
        "placeholder": True,
        "animations": {},
    }

    for action, (src_names, fps, loop) in HOUND_MAP.items():
        out_files = []
        for i, src_name in enumerate(src_names, 1):
            src = HOUND_SRC / src_name
            if not src.exists():
                raise FileNotFoundError(src)
            name = f"em01_hound_{action}_{two(i)}_placeholder.png"
            shutil.copy2(src, out_dir / name)
            out_files.append(name)
        manifest["animations"][action] = {"fps": fps, "loop": loop, "files": out_files}

    (out_dir / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(f"hound: {len(manifest['animations'])} animations -> {out_dir}")


def main() -> None:
    copy_fei()
    if HOUND_SRC.is_dir():
        copy_hound()
    else:
        print(f"hound: 跳过占位复制（{HOUND_SRC} 不存在；猎犬使用 AI 帧）")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""把 Shaia 占位帧复制进 res://assets，并生成主角动画清单。

M0 阶段主角先用 Shaia 原始 256×256 帧占位（外观后续替换为绋），文件名统一带
`_placeholder`，按《美术资源查找规范》§6.2 的
`<前缀>_<ID>_<动作>_<帧号>` 命名。

敌人不再由本脚本生成：深渊猎犬已改用 ComfyUI AI v01 帧，旧 skeleton
占位帧已清理，避免把废弃素材重新写回 assets。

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


def main() -> None:
    copy_fei()


if __name__ == "__main__":
    main()

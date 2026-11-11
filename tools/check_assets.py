#!/usr/bin/env python3
"""检查 res://assets 的清单一致性与废弃资源。

检查项：
  1. manifest.json 引用的帧文件都存在；
  2. 帧尺寸与 manifest 的 canvas 一致；
  3. assets 下的 PNG 都能在代码 / 场景 / manifest 里找到引用。

备用 VFX（登记表标为「备用」）允许没有运行时引用，列在 ALLOW_UNREFERENCED。

用法（从项目根运行）：
  python tools/check_assets.py

退出码：0 = 通过，1 = 有问题。
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"

# 登记表 KN-0002/0005/0006/0007/0008：备用特效，暂未接入运行时
ALLOW_UNREFERENCED = {
    "kenney_dash_trace.png",
    "kenney_dust.png",
    "kenney_guard_aura.png",
    "kenney_hit_spark.png",
    "kenney_magic_star.png",
}

# 整包导入、按图集使用的外部素材包：不要求每张 PNG 都被文件名引用
ALLOW_UNREFERENCED_DIRS = {
    "assets/ui/pixel_ui_pack_3",
}

PNG_REF = re.compile(r"[A-Za-z0-9_./-]+\.png")


def runtime_references() -> set[str]:
    refs: set[str] = set()
    for folder in ("scripts", "scenes", "data", "autoload"):
        base = ROOT / folder
        if not base.is_dir():
            continue
        for path in base.rglob("*"):
            if path.suffix not in {".gd", ".tscn", ".tres", ".json"}:
                continue
            text = path.read_text(encoding="utf-8", errors="ignore")
            for hit in PNG_REF.findall(text):
                refs.add(Path(hit).name)
    return refs


def check_manifest(path: Path) -> list[str]:
    problems: list[str] = []
    data = json.loads(path.read_text(encoding="utf-8"))
    canvas = tuple(data.get("canvas") or ())
    rel_dir = path.parent.relative_to(ROOT)
    for action, info in data.get("animations", {}).items():
        if "fps" not in info or "loop" not in info:
            problems.append(f"{rel_dir}/{path.name}: {action} 缺少 fps/loop")
        for name in info.get("files", []):
            frame = path.parent / name
            if not frame.exists():
                problems.append(f"{rel_dir}: {action} 引用不存在的帧 {name}")
                continue
            if canvas and Image.open(frame).size != canvas:
                problems.append(
                    f"{rel_dir}/{name}: 尺寸 {Image.open(frame).size} != canvas {canvas}"
                )
    return problems


def main() -> int:
    problems: list[str] = []
    referenced = runtime_references()

    manifests = sorted(ASSETS.rglob("manifest.json"))
    for manifest in manifests:
        referenced.update(
            frame
            for info in json.loads(manifest.read_text(encoding="utf-8"))
            .get("animations", {})
            .values()
            for frame in info.get("files", [])
        )
        problems.extend(check_manifest(manifest))

    for png in sorted(ASSETS.rglob("*.png")):
        rel = str(png.relative_to(ROOT)).replace("\\", "/")
        if any(rel.startswith(d + "/") for d in ALLOW_UNREFERENCED_DIRS):
            continue
        if png.name in referenced or png.name in ALLOW_UNREFERENCED:
            continue
        problems.append(f"未被引用（疑似废弃资源）: {png.relative_to(ROOT)}")

    print(f"manifests: {len(manifests)}")
    print(f"png: {sum(1 for _ in ASSETS.rglob('*.png'))}")
    print(f"problems: {len(problems)}")
    for item in problems:
        print("  -", item)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())

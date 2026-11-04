"""把《AI改造流程_v1.md》要求的 12 张关键帧整理给 ComfyUI。

用法:
    python tools/prepare_ai_keyframes.py

输出:
    1. ComfyUI workflows/ai_rework_keyframes/src_192/    原始 192 帧（未改动）
    2. ComfyUI workflows/ai_rework_keyframes/src_384/    384 帧：2x 最近邻，透明区填中性灰
    3. ComfyUI workflows/ai_rework_keyframes/src_masks/  两种起始遮罩
    4. ComfyUI-Shared/input/                            384 帧与遮罩副本，节点可直接选
"""

from __future__ import annotations

import csv
import shutil
from pathlib import Path

from PIL import Image, ImageFilter

REPO = Path(__file__).resolve().parents[2]
SRC_ROOT = REPO / "art_source" / "derived" / "shaia_192x192"
KEYFRAME_CSV = REPO / "art_source" / "derived" / "ai_keyframes.csv"

COMFY_ROOT = Path(
    r"C:\Users\陆谢枝栓\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI"
)
WORKFLOW_DIR = COMFY_ROOT / "user" / "default" / "workflows" / "ai_rework_keyframes"
# Comfy Desktop 把 input/output 放在 Shared 目录，而不是安装目录下的 input/。
INPUT_DIR = Path(
    r"C:\Users\陆谢枝栓\AppData\Local\Comfy-Desktop\ComfyUI-Shared\input"
)

SRC_DIR = WORKFLOW_DIR / "src_192"
UPSCALE_DIR = WORKFLOW_DIR / "src_384"
MASK_DIR = WORKFLOW_DIR / "src_masks"
PREVIEW_DIR = WORKFLOW_DIR / "_preview"

NEUTRAL_GRAY = (127, 127, 127)

# 自动检测头部会被长发/武器干扰的帧，直接给椭圆参数 (cx, cy, rx, ry)。
HEAD_OVERRIDES = {
    "ch01_fei_hurt_01": (150, 160, 50, 44),
    "ch02_ling_sword_throw_05": (270, 292, 62, 58),
}


def load_tasks() -> list[dict[str, str]]:
    with KEYFRAME_CSV.open("r", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def frame_name(task: dict[str, str]) -> str:
    return f"{task['character']}_{task['animation']}_{task['frame']}"


def to_neutral_gray(image: Image.Image) -> Image.Image:
    """透明区的 RGB 换成中性灰，保留 alpha。

    ComfyUI 的 LoadImage 会把 RGBA 转成 RGB 丢掉 alpha；若透明区还留着原图的
    绿色底，模型会把绿色当成背景画进去。这里只改 RGB，不动 alpha。
    """
    image = image.convert("RGBA")
    pixels = list(image.getdata())
    cleaned = [
        (NEUTRAL_GRAY[0], NEUTRAL_GRAY[1], NEUTRAL_GRAY[2], a) if a == 0 else (r, g, b, a)
        for r, g, b, a in pixels
    ]
    out = Image.new("RGBA", image.size)
    out.putdata(cleaned)
    return out


def detect_head(alpha: Image.Image) -> tuple[float, float, int, int] | None:
    """用腐蚀去掉细剑刃，取最上方的厚实区域当头部中心。"""
    eroded = alpha.filter(ImageFilter.MinFilter(21))
    width, height = eroded.size
    pixels = eroded.load()
    bbox = alpha.getbbox()
    if bbox is None:
        return None

    box_h = bbox[3] - bbox[1]
    radius = max(26, int(0.14 * box_h))
    for y in range(height):
        xs = [x for x in range(width) if pixels[x, y] > 128]
        if xs:
            return sum(xs) / len(xs), y, radius, int(radius * 1.2)
    return None


def build_masks(
    image: Image.Image, name: str
) -> tuple[Image.Image, Image.Image]:
    """返回 (全角色遮罩, 去头部遮罩)。白 = 要重绘。

    去头部遮罩用一个椭圆盖住脸和头发，而不是矩形，避免把发梢或脸切成方块。
    自动检测失败的帧在 HEAD_OVERRIDES 里手写椭圆参数。
    """
    image = image.convert("RGBA")
    alpha = image.getchannel("A").point(lambda value: 255 if value > 0 else 0)
    full = alpha.copy()
    armor = alpha.copy()

    if name in HEAD_OVERRIDES:
        cx, cy, rx, ry = HEAD_OVERRIDES[name]
    else:
        head = detect_head(alpha)
        if head is None:
            return full, armor
        cx, cy, rx, ry = head

    pixels = armor.load()
    width, height = armor.size
    for y in range(height):
        for x in range(width):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                pixels[x, y] = 0

    return full, armor


def save_preview(image: Image.Image, mask: Image.Image, path: Path) -> None:
    overlay = image.convert("RGBA").copy()
    overlay_pixels = overlay.load()
    mask_pixels = mask.load()
    width, height = overlay.size
    for y in range(height):
        for x in range(width):
            if mask_pixels[x, y] > 128:
                overlay_pixels[x, y] = (255, 0, 0, 255)
    overlay.save(path)


def main() -> None:
    for directory in (SRC_DIR, UPSCALE_DIR, MASK_DIR, PREVIEW_DIR, INPUT_DIR):
        directory.mkdir(parents=True, exist_ok=True)

    tasks = load_tasks()
    manifest: list[str] = [
        "# AI 改造关键帧清单",
        "",
        "| 目标帧 | 原始帧 | 遮罩 | 提示词组 | 备注 |",
        "|---|---|---|---|---|",
    ]

    for task in tasks:
        src = SRC_ROOT / task["source"]
        if not src.is_file():
            raise FileNotFoundError(f"缺少原始帧: {src}")

        name = frame_name(task)
        src_copy = SRC_DIR / f"{name}_src.png"
        up_copy = UPSCALE_DIR / f"{name}_src_384.png"
        full_mask_path = MASK_DIR / f"{name}_mask_full.png"
        armor_mask_path = MASK_DIR / f"{name}_mask_armor.png"

        shutil.copy2(src, src_copy)

        with Image.open(src) as image:
            image = image.convert("RGBA")
            if image.size != (192, 192):
                raise ValueError(f"{src} 尺寸为 {image.size}，不是 192x192")

            upscaled = image.resize((384, 384), Image.NEAREST)
            upscaled_clean = to_neutral_gray(upscaled)
            upscaled_clean.save(up_copy)

            full_mask, armor_mask = build_masks(upscaled_clean, name)
            full_mask.save(full_mask_path)
            armor_mask.save(armor_mask_path)
            save_preview(
                upscaled_clean, full_mask, PREVIEW_DIR / f"{name}_mask_full_overlay.png"
            )
            save_preview(
                upscaled_clean, armor_mask, PREVIEW_DIR / f"{name}_mask_armor_overlay.png"
            )

        for path in (up_copy, full_mask_path, armor_mask_path):
            shutil.copy2(path, INPUT_DIR / path.name)

        manifest.append(
            f"| {name} | {task['source']} | {task['mask']} | "
            f"{task['prompt_id']} | {task['notes']} |"
        )

    manifest += [
        "",
        "## 文件说明",
        "",
        "- `src_384/*_src_384.png`：2x 最近邻，透明区 RGB 已换成中性灰，保留 alpha。",
        "- `src_masks/*_mask_full.png`：整角色剪影，白=重绘。",
        "- `src_masks/*_mask_armor.png`：自动椭圆去头部，白=重绘；"
        "发梢、武器穿模处仍要人工修，`_preview/` 有红块预览可对照。",
        "- `ComfyUI-Shared/input/` 里有同名副本，LoadImage 可直接选。",
        "",
        "## ComfyUI 使用",
        "",
        "1. 打开 `AI改造_局部重绘_fei.json` 或 `AI改造_局部重绘_ling.json`。",
        "2. 原始帧 LoadImage 选 `src_384/*_src_384.png`，遮罩 LoadImage 选同名 "
        "`src_masks/*_mask_armor.png`。",
        "3. 想精确控制时，把遮罩 PNG 放进 Aseprite/Photoshop 修改，白=重绘、黑=保留；"
        "也可以换成 `_mask_full.png` 重画整角色。",
        "4. 生成后按《AI改造流程_v1.md》§5 人工清理；工作流已输出 192 的 RGBA 成品。",
        "5. 每帧记录模型版本、提示词、种子、重绘强度与参考图。",
    ]
    (WORKFLOW_DIR / "manifest.md").write_text("\n".join(manifest) + "\n", encoding="utf-8")

    print(f"完成: {len(tasks)} 张关键帧")
    print(f"  原始 192: {SRC_DIR}")
    print(f"  放大 384: {UPSCALE_DIR}")
    print(f"  遮罩: {MASK_DIR}")
    print(f"  ComfyUI input 副本: {INPUT_DIR}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""用本地 ComfyUI 生成 M0 缺失美术：深渊猎犬敌人帧 + 命中特效。

- 模型：waiIllustriousSDXL_v170（ComfyUI 本地）
- 流程：文生图定 idle → 图生图派生 move / attack / telegraph / hurt / death
- 后处理：边界色抠底 → 最大连通域（去掉文字/边框/重复体）→ 翻转朝右 →
          2×2 块化 → 调色板量化 → 落到 192×192 画布脚底 y=181
- 结果写入 res://assets/enemies/em01_hound/animations/，并更新 manifest.json
- 生成参数与提示词记录到 art_source/derived/comfy_m0/generation_log.json

用法：
  python tools/gen_m0_comfy_assets.py             # 猎犬 6 张 + 特效 2 张
  python tools/gen_m0_comfy_assets.py --only hound_idle
  python tools/gen_m0_comfy_assets.py --skip-vfx
"""
from __future__ import annotations

import argparse
import json
import shutil
import time
import urllib.request
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageEnhance

API = "http://127.0.0.1:8188"
CKPT = "waiIllustriousSDXL_v170.safetensors"

ROOT = Path(__file__).resolve().parents[1]
SHARED = Path(r"C:\Users\陆谢枝栓\AppData\Local\Comfy-Desktop\ComfyUI-Shared")
IN_DIR = SHARED / "input"
OUT_DIR = SHARED / "output"

HOUND_DIR = ROOT / "assets" / "enemies" / "em01_hound" / "animations"
VFX_DIR = ROOT / "assets" / "vfx"
BG_DIR = ROOT / "assets" / "environment" / "act1_moss_ruins" / "backgrounds"
WORK_DIR = ROOT / "art_source" / "derived" / "comfy_m0"
LOG_PATH = WORK_DIR / "generation_log.json"
CSV_PATH = ROOT / "docs" / "美术资源登记表.csv"

CANVAS = 192
FEET_Y = 181

HOUND_POS = (
    "one single pixel art side-scroller enemy sprite, abyssal hound, lean quadruped predator, "
    "dark charcoal-blue fur, deep crimson exposed ribs, bone spikes along the spine, glowing red eyes, "
    "long clawed legs, tattered shadow wisps at the paws, full body, side view, facing right, "
    "{pose}, feet on the ground, centered, plain flat warm grey background, "
    "dark fantasy pixel art, clean 1px dark outline, 2px shading blocks, limited palette"
)
HOUND_NEG = (
    "two creatures, multiple creatures, duplicate, second creature, inset, small figure, "
    "character sheet, reference sheet, turnaround, text, letters, title, caption, label, logo, signature, "
    "watermark, border, frame, decorative border, background scenery, gradient, blurry, 3d render, realistic, "
    "perspective, top-down, isometric, extra limbs, extra heads, chibi, cute, rider, armor, human"
)

HOUND_POSES = {
    "idle": "standing on all fours, head low and alert",
    "move": "running fast, legs extended in mid-stride, body low",
    "attack": "lunging forward, jaws wide open, front claws raised",
    "telegraph": "crouched low, ready to pounce, tense, glowing eyes bright",
    "hurt": "recoiling backward, head thrown back, body twisted",
    "death": "collapsed on its side, lying flat on the ground, limp",
}

VFX_PROMPTS = {
    "vfx_hit_spark": (
        "pixel art impact spark effect, bright white core, pale yellow and crimson edges, "
        "sharp four-point star burst, game VFX sprite, centered, plain flat dark grey background, no text",
        512,
        512,
        64,
        8,
    ),
}

LOG: list[dict] = []


# --- ComfyUI API ---------------------------------------------------------

def _post_json(url: str, payload: dict) -> dict:
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"content-type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))


def _get_json(url: str) -> dict:
    with urllib.request.urlopen(url, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))


def generate(
    prefix: str,
    positive: str,
    negative: str,
    seed: int,
    steps: int,
    cfg: float,
    width: int,
    height: int,
    init_name: str | None = None,
    denoise: float = 1.0,
) -> Path:
    wf: dict = {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"text": positive, "clip": ["1", 1]}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"text": negative, "clip": ["1", 1]}},
        "5": {"class_type": "KSampler", "inputs": {
            "model": ["1", 0], "seed": seed, "steps": steps, "cfg": cfg,
            "sampler_name": "dpmpp_2m", "scheduler": "karras",
            "positive": ["2", 0], "negative": ["3", 0],
            "denoise": denoise,
        }},
        "6": {"class_type": "VAEDecode", "inputs": {"samples": ["5", 0], "vae": ["1", 2]}},
        "7": {"class_type": "SaveImage", "inputs": {"images": ["6", 0], "filename_prefix": prefix}},
    }

    if init_name is None:
        wf["4"] = {"class_type": "EmptyLatentImage", "inputs": {
            "width": width, "height": height, "batch_size": 1}}
        wf["5"]["inputs"]["latent_image"] = ["4", 0]
    else:
        wf["8"] = {"class_type": "LoadImage", "inputs": {"image": init_name}}
        wf["9"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["8", 0], "vae": ["1", 2]}}
        wf["5"]["inputs"]["latent_image"] = ["9", 0]

    pid = _post_json(f"{API}/prompt", {"prompt": wf, "client_id": "abyss-m0"})["prompt_id"]
    started = time.time()
    while time.time() - started < 900:
        history = _get_json(f"{API}/history/{pid}")
        entry = history.get(pid)
        if entry:
            status = (entry.get("status") or {}).get("status_str")
            if status == "error":
                raise RuntimeError(f"ComfyUI error: {entry['status'].get('messages')}")
            for output in entry.get("outputs", {}).values():
                for image in output.get("images", []):
                    return OUT_DIR / (image.get("subfolder") or "") / image["filename"]
        time.sleep(1.5)
    raise TimeoutError(f"ComfyUI timeout: {prefix}")


# --- 后处理 ---------------------------------------------------------------

def key_background(image: Image.Image, tolerance: float = 40.0) -> Image.Image:
    """用边界中位色抠底：只清掉与边框连通的背景，不误删角色内部颜色。"""
    rgb = np.array(image.convert("RGB"))
    h, w = rgb.shape[:2]
    border = np.concatenate([rgb[0, :, :], rgb[-1, :, :], rgb[:, 0, :], rgb[:, -1, :]])
    bg = np.median(border.astype(np.float32), axis=0)
    dist = np.linalg.norm(rgb.astype(np.float32) - bg, axis=2)
    candidate = (dist < tolerance).astype(np.uint8)

    num, labels = cv2.connectedComponents(candidate, connectivity=8)
    border_labels = set(labels[0, :].tolist()) | set(labels[-1, :].tolist()) \
        | set(labels[:, 0].tolist()) | set(labels[:, -1].tolist())
    # label 0 是「非背景色」的像素（角色主体），绝不能当成背景清掉。
    border_labels.discard(0)
    background = np.isin(labels, list(border_labels))
    alpha = np.where(background, 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, alpha]), "RGBA")


def keep_largest(image: Image.Image) -> Image.Image:
    arr = np.array(image)
    alpha = (arr[:, :, 3] > 0).astype(np.uint8)
    count, labels, stats, _ = cv2.connectedComponentsWithStats(alpha, connectivity=8)
    if count <= 1:
        return image
    areas = stats[1:, cv2.CC_STAT_AREA]
    main = int(np.argmax(areas)) + 1
    mask = labels == main
    x = stats[main, cv2.CC_STAT_LEFT]
    y = stats[main, cv2.CC_STAT_TOP]
    w = stats[main, cv2.CC_STAT_WIDTH]
    h = stats[main, cv2.CC_STAT_HEIGHT]

    out = arr.copy()
    out[~mask, 3] = 0
    cropped = out[y:y + h, x:x + w]
    return Image.fromarray(cropped, "RGBA")


def fit_sprite(image: Image.Image, max_w: int, max_h: int) -> Image.Image:
    w, h = image.size
    scale = min(max_w / max(1, w), max_h / max(1, h))
    nw = max(2, int(round(w * scale)))
    nh = max(2, int(round(h * scale)))
    half = image.resize((max(1, nw // 2), max(1, nh // 2)), Image.Resampling.BOX)
    return half.resize((nw, nh), Image.Resampling.NEAREST)


def quantize_rgba(image: Image.Image, colors: int) -> Image.Image:
    arr = np.array(image)
    rgb = Image.fromarray(arr[:, :, :3])
    quant = rgb.quantize(colors=colors, method=Image.MEDIANCUT, dither=Image.Dither.NONE)
    return Image.fromarray(
        np.dstack([np.array(quant.convert("RGB")), arr[:, :, 3]]), "RGBA")


def place_on_canvas(image: Image.Image) -> Image.Image:
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    x = (CANVAS - image.width) // 2
    y = FEET_Y - image.height
    canvas.alpha_composite(image, (max(0, x), max(0, y)))
    return canvas


def process_hound(src: Path, action: str) -> Path:
    img = Image.open(src).convert("RGBA")
    img = key_background(img)
    img = keep_largest(img)
    img = img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)  # 模型面向左，统一朝右
    max_w, max_h = (160, 84) if action == "death" else (132, 92)
    img = fit_sprite(img, max_w, max_h)
    img = quantize_rgba(img, 28)
    img = place_on_canvas(img)
    out = HOUND_DIR / f"em01_hound_{action}_01.png"
    img.save(out)
    for entry in LOG:
        if entry.get("id") == f"em01_hound_{action}":
            entry["out"] = str(out.relative_to(ROOT)).replace("\\", "/")
    print(f"hound {action} -> {out}  ({img.size[0]}x{img.size[1]})")
    return out


def process_vfx(src: Path, name: str, size: int, colors: int) -> Path:
    img = Image.open(src).convert("RGBA")
    # 先裁掉模型自带的白色外框，再按边框色抠底；文字是独立连通域，会被 keep_largest 去掉。
    margin = max(1, int(min(img.size) * 0.035))
    img = img.crop((margin, margin, img.width - margin, img.height - margin))
    img = key_background(img)
    img = keep_largest(img)
    # 清掉残留的中性灰网格（只影响 VFX，不碰猎犬的蓝色皮毛）。
    arr = np.array(img)
    rgb = arr[:, :, :3].astype(np.int16)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    grey = (np.abs(r - g) < 14) & (np.abs(g - b) < 18) & (r > 35) & (r < 135)
    arr[grey, 3] = 0
    img = Image.fromarray(arr, "RGBA")
    img = fit_sprite(img, size, size)
    img = quantize_rgba(img, colors)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(img, ((size - img.width) // 2, (size - img.height) // 2))
    VFX_DIR.mkdir(parents=True, exist_ok=True)
    out = VFX_DIR / f"{name}_01.png"
    canvas.save(out)
    for entry in LOG:
        if entry.get("id") == name:
            entry["out"] = str(out.relative_to(ROOT)).replace("\\", "/")
    print(f"vfx {name} -> {out}  ({size}x{size})")
    return out


# --- 主流程 ---------------------------------------------------------------

def gen_hound_idle() -> Path:
    prompt = HOUND_POS.format(pose=HOUND_POSES["idle"])
    src = generate("abyss_m0/hound_idle", prompt, HOUND_NEG, 20261104, 28, 6.0, 768, 768)
    LOG.append({"id": "em01_hound_idle", "model": CKPT, "prompt": prompt, "negative": HOUND_NEG,
                "seed": 20261104, "steps": 28, "cfg": 6.0, "size": [768, 768],
                "mode": "t2i", "raw": str(src), "date": "2026-11-04"})
    return src


def gen_hound_variant(action: str, init_src: Path, denoise: float) -> Path:
    IN_DIR.mkdir(parents=True, exist_ok=True)
    init_name = f"abyss_m0_init_hound.png"
    shutil.copy2(init_src, IN_DIR / init_name)
    prompt = HOUND_POS.format(pose=HOUND_POSES[action])
    src = generate(
        f"abyss_m0/hound_{action}", prompt, HOUND_NEG, 20261104, 26, 5.5, 768, 768,
        init_name=init_name, denoise=denoise,
    )
    LOG.append({"id": f"em01_hound_{action}", "model": CKPT, "prompt": prompt,
                "negative": HOUND_NEG, "seed": 20261104, "steps": 26, "cfg": 5.5,
                "size": [768, 768], "mode": "i2i", "denoise": denoise,
                "init": str(init_src), "raw": str(src), "date": "2026-11-04"})
    return src


def gen_vfx() -> None:
    for name, (prompt, width, height, size, colors) in VFX_PROMPTS.items():
        src = generate(f"abyss_m0/{name}", prompt, "text, watermark, logo, border, two effects, multiple sprites",
                       20261105, 22, 5.5, width, height)
        process_vfx(src, name, size, colors)
        LOG.append({"id": name, "model": CKPT, "prompt": prompt, "seed": 20261105,
                    "steps": 22, "cfg": 5.5, "size": [width, height], "mode": "t2i",
                    "raw": str(src), "date": "2026-11-04"})


BG_PROMPT = (
    "pixel art side-scrolling game background, dark fantasy moss-covered stone ruins, "
    "ancient arches, broken pillars, hanging vines, deep teal and desaturated green palette, "
    "warm dusk light from upper left, atmospheric fog, distant depth, empty scene, 16:9, "
    "clean pixel art, limited palette, no text"
)
BG_NEG = (
    "character, creature, monster, human, animal, text, letters, watermark, logo, UI, hud, "
    "frame, border, bright saturated colors, cartoon, 3d render, photorealistic, blurry"
)


def gen_background() -> None:
    src = generate("abyss_m0/bg_moss_ruins", BG_PROMPT, BG_NEG, 20261106, 28, 6.0, 1024, 576)
    img = Image.open(src).convert("RGB").crop((32, 18, 992, 558))
    img = ImageEnhance.Brightness(img).enhance(0.55)
    img = ImageEnhance.Color(img).enhance(0.72)
    img = Image.blend(img, Image.new("RGB", img.size, (14, 20, 20)), 0.18)
    img = img.resize((1920, 1080), Image.Resampling.NEAREST)
    img = img.quantize(colors=48, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    BG_DIR.mkdir(parents=True, exist_ok=True)
    out = BG_DIR / "m0_bg_v01.png"
    img.save(out)
    LOG.append({"id": "bg_moss_ruins", "model": CKPT, "prompt": BG_PROMPT,
                "negative": BG_NEG, "seed": 20261106, "steps": 28, "cfg": 6.0,
                "size": [1024, 576], "mode": "t2i", "raw": str(src),
                "out": str(out.relative_to(ROOT)).replace("\\", "/"), "date": "2026-11-04"})
    print(f"background -> {out}")


def update_manifest(ai_files: dict[str, str]) -> None:
    path = HOUND_DIR / "manifest.json"
    manifest = json.loads(path.read_text(encoding="utf-8"))
    for action, filename in ai_files.items():
        if action in manifest["animations"]:
            manifest["animations"][action]["files"] = [filename]
            manifest["animations"][action]["fps"] = manifest["animations"][action].get("fps", 10)
    manifest["placeholder"] = False
    manifest["note"] = "M0: idle/move/attack/telegraph/hurt/death 为 ComfyUI AI v01；其余占位待补。"
    manifest["ai_generated"] = True
    path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"manifest updated -> {path}")


def write_log() -> None:
    WORK_DIR.mkdir(parents=True, exist_ok=True)
    existing: list[dict] = []
    if LOG_PATH.exists():
        try:
            existing = json.loads(LOG_PATH.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            existing = []
    current_ids = {item.get("id") for item in LOG}
    existing = [item for item in existing if item.get("id") not in current_ids]
    merged = existing + LOG
    LOG_PATH.write_text(json.dumps(merged, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"log -> {LOG_PATH}")

    rows = []
    for i, item in enumerate(merged, 1):
        ai_params = f"{item.get('model')}; steps={item.get('steps')}; cfg={item.get('cfg')}; seed={item.get('seed')}"
        rows.append(
            f"M0-AI-{item['date'].replace('-', '')}-{i:03d},{item.get('out', '')},敌人 / 特效,{item['id']},AI,"
            f"local ComfyUI,ComfyUI,项目内生成,{item.get('raw', '')},,{item['date']},"
            f"抠底/最大连通域/2×2 块化/调色板量化,M0,{ai_params},,待审"
        )
    header = (
        "asset_id,file_path,category,display_name,source_type,source_url,author,license,"
        "license_url,attribution,acquired_date,modifications,used_in,ai_params,reviewer,status\n"
    )
    CSV_PATH.write_text(header + "\n".join(rows) + "\n", encoding="utf-8")
    print(f"csv -> {CSV_PATH}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--skip-vfx", action="store_true")
    parser.add_argument("--vfx-only", action="store_true")
    parser.add_argument("--background-only", action="store_true")
    args = parser.parse_args()

    HOUND_DIR.mkdir(parents=True, exist_ok=True)

    if args.vfx_only:
        gen_vfx()
        write_log()
        return 0

    if args.background_only:
        gen_background()
        write_log()
        return 0

    ai_files: dict[str, str] = {}

    idle_src = gen_hound_idle()
    ai_files["idle"] = process_hound(idle_src, "idle").name

    variants = {
        "move": 0.62,
        "attack": 0.68,
        "telegraph": 0.60,
        "hurt": 0.64,
        "death": 0.72,
    }
    for action, denoise in variants.items():
        src = gen_hound_variant(action, idle_src, denoise)
        ai_files[action] = process_hound(src, action).name

    if not args.skip_vfx:
        gen_vfx()

    update_manifest(ai_files)
    write_log()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

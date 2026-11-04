#!/usr/bin/env python3
"""Abyss 关键帧 AI 改造一键流水线：生成 → 后处理 → 体检 → 汇总。

对应 docs/AI改造流程_v1.md §1 的工作流，串起三件事：

  1. ComfyUI 局部重绘（SDXL + 灰度遮罩，见 manifest.md 的提示词组）
  2. post_ai_frame.py 的 alpha 回贴 / 2x2 块化 / 联合调色板 / 遮罩内合成
  3. check_ai_frame.py 的七项体检

遮罩策略（与 docs §2「保留未遮罩的脸、姿势、脚底、阴影作锚点」对齐）：
  给定的 `_mask_full/_mask_armor` 实际覆盖了整个角色（含脸），所以用
  make_body_mask.py 从整身遮罩里挖掉头部，得到只改服装/武器的 `_mask_body`。

两遍重绘（docs §3.3「只改武器」）：
  第一遍只改护甲（遮罩 = 护甲遮罩挖头），第二遍只改武器
  （遮罩 = make_weapon_mask.py 从 full & ~armor 反解并向外扩张），
  两遍结果在 384 上合成后再统一后处理，避免两份调色板相加把颜色顶超。
  `ch02_ling_sword_throw_05` 的遮罩本来就只含手+武器（full==armor），
  跳过护甲遍只走武器遍。

用法：
  python tools/gen_ai_keyframes.py                 # 全 12 帧
  python tools/gen_ai_keyframes.py ch01_fei_idle_01
  python tools/gen_ai_keyframes.py --colors 44 --dilate 14
"""
from __future__ import annotations

import argparse
import json
import sys
import time
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import numpy as np
from PIL import Image

import post_ai_frame as post
from check_ai_frame import check_frame

API = "http://127.0.0.1:8188"
CKPT = "waiIllustriousSDXL_v170.safetensors"

ABYSS = Path(r"C:\AAA\GodotLianXi\Abyss")
SHARED = Path(r"C:\Users\陆谢枝栓\AppData\Local\Comfy-Desktop\ComfyUI-Shared")
IN_DIR = SHARED / "input"
OUT_DIR = SHARED / "output"
PREVIEW = ABYSS / "art_source" / "derived" / "ai_preview"
BASE_DIR = ABYSS / "art_source" / "derived" / "shaia_192x192"

_NEG_COMMON = [
    "chibi, 3D render, smooth gradient, anti-aliasing, blurry, extra limbs",
    "changed pose, different camera angle, different character, text, watermark",
    "background scenery, photorealistic, high-detail noise, anime face change",
    "cape, large left shoulder pauldron, oversized shoulder armor, long trailing scarf",
    "tail, animal tail, furry tail, extra tail, tail fin",
]

# 分两遍：armor 只动服装，weapon 只动武器（docs §3.3）
PROMPTS = {
    "fei": {
        "armor": {
            "pos": ", ".join([
                "pixel art game sprite, full-body female warrior, side view facing right",
                "keep the exact same pose, body proportions and silhouette",
                "keep the weapon exactly as it is",
                "the red bikini top and bare midriff are gone",
                "full plate cuirass covering the whole torso, no bare skin, no red bikini, keep a short crimson front tabard",
                "dark fantasy blackened steel plate armor, short crimson front tabard, red cloth upper sleeves, compact shoulder line, leather straps, no cape, no oversized pauldrons",
                "2x2 pixel block grid, crisp 1-pixel outlines, limited palette:",
                "charcoal black, cold steel grey, worn iron, small rust accents",
                "transparent background, clean pixel edges, no anti-aliasing",
            ]),
            "neg": ", ".join(_NEG_COMMON + [
                "red bikini armor, red two-piece top, bare midriff, bare stomach",
                "exposed skin on torso, bikini, swimsuit, thin clothing",
                "red chest, red breastplate, red top, cleavage, cleavage window",
                "bare shoulders, strapless top, halter top, crop top",
                "large left shoulder pauldron, oversized shoulder armor, cape",
                "thin sword, small dagger, round shield, buckler, two weapons",
            ]),
        },
        "combo": {
            "pos": ", ".join([
                "pixel art game sprite, full-body female warrior, side view facing right",
                "keep the exact same pose, body proportions and silhouette",
                "full plate cuirass covering the whole torso, no bare skin, no red bikini, keep a short crimson front tabard",
                "dark fantasy blackened steel plate armor, short crimson front tabard, red cloth upper sleeves, compact shoulder line, leather straps, no cape, no oversized pauldrons",
                "remove the round shield from her arm, no shield",
                "2x2 pixel block grid, crisp 1-pixel outlines, limited palette:",
                "charcoal black, cold steel grey, worn iron, small rust accents",
                "transparent background, clean pixel edges, no anti-aliasing",
            ]),
            "neg": ", ".join(_NEG_COMMON + [
                "red bikini armor, red two-piece top, bare midriff, bare stomach",
                "exposed skin on torso, bikini, swimsuit, thin clothing",
                "large left shoulder pauldron, oversized shoulder armor, cape",
                "round shield, buckler, two weapons",
            ]),
        },
        "weapon": {
            "pos": ", ".join([
                "pixel art game sprite, keep the body, armor and pose unchanged",
                "remove the round shield completely, no shield",
                "only replace the weapon: one massive two-handed greatsword",
                "wide heavy blade held in both hands, pointing along the original sword direction",
                "do not move the hands, do not change the arm silhouette",
                "2x2 pixel block grid, crisp 1-pixel outlines, limited palette:",
                "cold steel grey, charcoal black, worn iron",
                "transparent background, clean pixel edges, no anti-aliasing",
            ]),
            "neg": ", ".join(_NEG_COMMON + [
                "thin sword, small dagger, changed hands, extra arms",
                "large left shoulder pauldron, oversized shoulder armor, cape",
                "round shield, buckler, two weapons",
            ]),
        },
    },
    "ling": {
        "armor": {
            "pos": ", ".join([
                "pixel art game sprite, slim female rogue, side view facing right",
                "keep the exact same pose, body proportions and silhouette",
                "keep the weapon exactly as it is",
                "replace the outfit with a black double-breasted short coat with silver buttons, grey pleated short skirt, thigh-high black boots, white gloves, short cold-blue scarf with two short hanging ends on the chest, no large pauldrons, no cape",
                "2x2 pixel block grid, crisp 1-pixel outlines, limited palette:",
                "cold blue, charcoal, dark leather brown, pale skin",
                "transparent background, clean pixel edges, no anti-aliasing",
            ]),
            "neg": ", ".join(_NEG_COMMON + [
                "greatsword, shield, bulky armor, long scarf, trailing scarf, "
                "scarf tails reaching the waist, large pauldron, cape, long coat, "
                "waist-length hair, thigh-mounted swords, leather armor, trousers",
            ]),
        },
        "weapon": {
            "pos": ", ".join([
                "pixel art game sprite, keep the body, armor and pose unchanged",
                "only replace the weapon: two short swords, one in each hand",
                "matching the original hand positions, cold blue accents",
                "do not move the hands, do not change the arm silhouette",
                "2x2 pixel block grid, crisp 1-pixel outlines, limited palette:",
                "cold blue, steel grey, charcoal",
                "transparent background, clean pixel edges, no anti-aliasing",
            ]),
            "neg": ", ".join(_NEG_COMMON + [
                "greatsword, shield, bulky armor, single blade, long scarf, "
                "trailing scarf, scarf tails reaching the waist, large pauldron, cape",
            ]),
        },
    },
}

# target, 角色, 基线 192 原帧（manifest.md「原始帧」列）, 遮罩策略
#   body = 护甲遍 + 武器遍（护甲遮罩挖头 / full&~armor 扩张）
#   own  = 只走武器遍，直接用它自己的 full 遮罩
#   armor_only = 只走护甲遍（hurt 帧，manifest 明确「遮罩 armor、提示词组 F-BODY」）
FRAMES = [
    ("ch01_fei_idle_01", "fei", "sprites_common/common_00_idle_stand_A01.png", "body"),
    ("ch01_fei_run_01", "fei", "sprites_common/common_12_run01.png", "body"),
    ("ch01_fei_light_1_03", "fei", "sprites_attack/attack_01_cobination0103.png", "body"),
    ("ch01_fei_light_3_04", "fei", "sprites_attack/attack_03_cobination0304.png", "body"),
    ("ch01_fei_hurt_01", "fei", "sprites_damage/damage_01_damage_head.png", "armor_only"),
    ("ch01_fei_block_01", "fei", "sprites_common/common_31_guard_stand01.png", "body"),
    ("ch02_ling_idle_01", "ling", "sprites_common/common_00_idle_stand_A01.png", "body"),
    ("ch02_ling_run_01", "ling", "sprites_common/common_12_run01.png", "body"),
    ("ch02_ling_light_1_03", "ling", "sprites_attack/attack_01_cobination0103.png", "body"),
    ("ch02_ling_light_3_04", "ling", "sprites_attack/attack_03_cobination0304.png", "body"),
    ("ch02_ling_hurt_01", "ling", "sprites_damage/damage_01_damage_head.png", "armor_only"),
    ("ch02_ling_sword_throw_05", "ling", "special/special_05_through05.png", "own"),
]


def build_workflow(img: str, mask: str, pos: str, neg: str, seed: int,
                   denoise: float, steps: int, cfg: float, prefix: str) -> dict:
    return {
        "1": {"class_type": "LoadImage", "inputs": {"image": img}},
        "2": {"class_type": "LoadImage", "inputs": {"image": mask}},
        "3": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"text": pos, "clip": ["3", 1]}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"text": neg, "clip": ["3", 1]}},
        "7": {"class_type": "ImageToMask", "inputs": {"image": ["2", 0], "channel": "red"}},
        # InpaintModelConditioning：把「遮罩 + 原图」作为条件喂给模型（即使 checkpoint 不是
        # inpainting 专用），实测比 SetLatentNoiseMask 更服从遮罩区提示词。
        # 输出 3 个：0=positive, 1=negative, 2=latent。
        "8": {"class_type": "InpaintModelConditioning", "inputs": {
            "positive": ["4", 0], "negative": ["5", 0], "vae": ["3", 2],
            "pixels": ["1", 0], "mask": ["7", 0], "noise_mask": True}},
        "9": {"class_type": "KSampler", "inputs": {
            "model": ["3", 0], "seed": seed, "steps": steps, "cfg": cfg,
            "sampler_name": "dpmpp_2m", "scheduler": "karras",
            "positive": ["8", 0], "negative": ["8", 1],
            "latent_image": ["8", 2], "denoise": denoise}},
        "10": {"class_type": "VAEDecode", "inputs": {"samples": ["9", 0], "vae": ["3", 2]}},
        "11": {"class_type": "ImageCompositeMasked", "inputs": {
            "destination": ["1", 0], "source": ["10", 0],
            "x": 0, "y": 0, "resize_source": False, "mask": ["7", 0]}},
        "12": {"class_type": "SaveImage", "inputs": {"images": ["11", 0], "filename_prefix": prefix}},
    }


def _post_json(url: str, payload: dict) -> dict:
    req = urllib.request.Request(
        url, data=json.dumps(payload).encode("utf-8"),
        headers={"content-type": "application/json"}, method="POST")
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))


def _get_json(url: str) -> dict:
    with urllib.request.urlopen(url, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))


def generate(img: str, mask: str, pos: str, neg: str, seed: int, denoise: float,
             steps: int, cfg: float, prefix: str, timeout: float = 900.0) -> Path:
    wf = build_workflow(img, mask, pos, neg, seed, denoise, steps, cfg, prefix)
    pid = _post_json(f"{API}/prompt", {"prompt": wf, "client_id": "abyss-keyframes"})["prompt_id"]
    t0 = time.time()
    while time.time() - t0 < timeout:
        h = _get_json(f"{API}/history/{pid}")
        e = h.get(pid)
        if e:
            if (e.get("status") or {}).get("status_str") == "error":
                raise RuntimeError(f"ComfyUI 执行出错: {e['status'].get('messages')}")
            if e.get("outputs"):
                for out in e["outputs"].values():
                    for im in out.get("images", []):
                        sub = im.get("subfolder") or ""
                        return OUT_DIR / sub / im["filename"]
        time.sleep(1.5)
    raise TimeoutError(f"等待 ComfyUI 超时 {timeout}s")


def merge_384(src384: Path, passes: list[tuple[Path, Path]], out: Path,
              mask_out: Path) -> Path:
    """把多遍生成结果在 384 上合成一张，同时输出并集遮罩。

    passes: [(生成图, 遮罩图), ...]；只取「遮罩内 且 基线本身不透明」的像素，
    保证新内容不会溢出角色轮廓（最终 alpha 仍取基线）。
    """
    base = np.array(Image.open(src384).convert("RGBA"))
    merged = base.copy()
    union = np.zeros(base.shape[:2], dtype=bool)
    base_opaque = base[..., 3] > 128
    for gen_path, mask_path in passes:
        m = np.array(Image.open(mask_path).convert("L")) > 128
        g = np.array(Image.open(gen_path).convert("RGBA"))
        if g.shape[:2] != merged.shape[:2]:
            g = np.array(Image.fromarray(g).resize(
                (merged.shape[1], merged.shape[0]), Image.NEAREST))
        take = m & base_opaque
        merged[take, :3] = g[take, :3]
        union |= m
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(merged, "RGBA").save(out)
    Image.fromarray((union * 255).astype(np.uint8), "L").save(mask_out)
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("only", nargs="?", help="只跑某一帧")
    ap.add_argument("--denoise", type=float, default=0.85)
    ap.add_argument("--steps", type=int, default=28)
    ap.add_argument("--cfg", type=float, default=6.5)
    ap.add_argument("--seed", type=int, default=20261102)
    ap.add_argument("--head-frac", type=float, default=0.30)
    ap.add_argument("--colors", type=int, default=44, help="生成区新色预算（联合调色板总上限）")
    ap.add_argument("--dilate", type=int, default=14, help="武器遮罩向外扩张像素")
    args = ap.parse_args()

    import make_body_mask
    import make_weapon_mask

    todo = [f for f in FRAMES if not args.only or f[0] == args.only]
    if not todo:
        print("未知帧", args.only)
        return 1

    PREVIEW.mkdir(parents=True, exist_ok=True)
    results = []
    for target, who, rel_base, mask_mode in todo:
        src384 = IN_DIR / f"{target}_src_384.png"
        if not src384.exists():
            print(f"SKIP {target}: 缺 {src384.name}")
            results.append({"target": target, "ok": False, "why": "缺 src_384"})
            continue

        full_mask = IN_DIR / f"{target}_mask_full.png"
        armor_mask = IN_DIR / f"{target}_mask_armor.png"
        passes: list[tuple[Path, Path]] = []
        gens: dict[str, str] = {}
        t0 = time.time()

        try:
            # 一遍版：护甲遮罩（挖掉头部）一次重绘。
            # 武器区用 full & ~armor 反解只有 1232px（mask_armor 本身就盖住整把剑），
            # 两遍方案的第二遍没有可动面积 → 按 docs §7 分工，武器留人工清理。
            if mask_mode == "own":
                body_mask = full_mask           # 该帧遮罩本来就是手+武器
                key = "weapon"
            else:
                body_mask = IN_DIR / f"{target}_mask_body.png"
                make_body_mask.build(src384, armor_mask, body_mask, args.head_frac, 0)
                key = "armor"
            if True:
                p = PROMPTS[who][key]
                g = generate(src384.name, body_mask.name, p["pos"], p["neg"], args.seed,
                             args.denoise, args.steps, args.cfg,
                             f"abyss_keyframes/{target}_{key}")
                passes.append((g, body_mask))
                gens[key] = str(g)
        except Exception as err:  # noqa: BLE001
            print(f"FAIL {target}  生成失败: {err}")
            results.append({"target": target, "ok": False, "why": f"生成失败 {err}"})
            continue
        secs = round(time.time() - t0, 1)

        # 3) 384 合成 → 后处理
        merged384 = IN_DIR / f"{target}_merged_384.png"
        merge_mask = IN_DIR / f"{target}_mask_merge.png"
        merge_384(src384, passes, merged384, merge_mask)

        out192 = PREVIEW / f"{target}_ai.png"
        info = post.process(merged384, src384, out192, args.colors, True, False,
                            merge_mask, None, True)

        # 4) 体检
        res = check_frame(out192, BASE_DIR / rel_base, merge_mask)
        results.append({"target": target, "ok": res["ok"], "secs": secs,
                        "gen": gens, "out": str(out192),
                        "colors": info["colors"], "mask": merge_mask.name,
                        "checks": {c["name"]: c["ok"] for c in res["checks"]},
                        "detail": res.get("detail", {})})
        flag = "PASS" if res["ok"] else "FAIL"
        bad = [c["name"] for c in res["checks"] if not c["ok"]]
        print(f"{flag} {target}  {secs}s  {info['colors']}色  两遍={len(passes)}"
              + (f"  未过: {', '.join(bad)}" if bad else ""))

    rep = PREVIEW / "ai_keyframes_report.json"
    rep.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    ok = sum(1 for r in results if r["ok"])
    print(f"\n汇总 {ok}/{len(results)} 通过  报告 {rep}")
    return 0 if ok == len(results) else 2


if __name__ == "__main__":
    sys.exit(main())

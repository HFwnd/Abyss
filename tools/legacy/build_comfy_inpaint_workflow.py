"""生成 ComfyUI 的「AI 改造 / 局部重绘」工作流（UI JSON）。

用法:
    python tools/build_comfy_inpaint_workflow.py            # 生成绋、泠两份
    python tools/build_comfy_inpaint_workflow.py --validate # 额外提交 API 验证

模型: waiIllustriousSDXL_v170（本机唯一 SDXL checkpoint）
节点: 只用 ComfyUI 0.43.1 自带节点，无自定义节点依赖。
"""

from __future__ import annotations

import argparse
import json
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

COMFY_ROOT = Path(
    r"C:\Users\陆谢枝栓\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI"
)
WORKFLOW_DIR = COMFY_ROOT / "user" / "default" / "workflows"

BASE_PROMPT = (
    "pixel art game sprite, 1girl, solo, full body, side view facing right, "
    "{outfit}, {weapon}, crisp pixel edges, 2x2 pixel blocks, 1-pixel dark outlines, "
    "limited palette: {palette}, plain grey background, no anti-aliasing"
)
BASE_NEGATIVE = (
    "bikini, swimsuit, bare midriff, cape, large left shoulder pauldron, "
    "oversized shoulder armor, asymmetric bulky pauldron, long trailing scarf, "
    "tail, animal tail, furry tail, extra tail, tail fin, "
    "long coat, waist-length hair, thigh-mounted swords, leather armor, trousers, "
    "3d, realistic, photo, blurry, anti-aliasing, "
    "smooth gradient, extra limbs, bad hands, changed pose, different camera angle, "
    "background scenery, text, watermark, chibi"
)

CHARACTERS = {
    "fei": {
        "label": "绋",
        "sprite": "ch01_fei_idle_01_src_384.png",
        "mask": "ch01_fei_idle_01_mask_armor.png",
        "outfit": "dark fantasy blackened steel plate armor, short crimson front tabard, red cloth upper sleeves, compact shoulder line, leather straps, worn metal highlights, no oversized pauldrons, no cape",
        "weapon": "one massive two-handed greatsword",
        "palette": "deep crimson, charcoal black, cold steel grey, warm skin tone",
        "prefix": "ai_rework/ch01_fei_idle",
    },
    "ling": {
        "label": "泠",
        "sprite": "ch02_ling_idle_01_src_384.png",
        "mask": "ch02_ling_idle_01_mask_armor.png",
        "outfit": "black double-breasted short coat with silver buttons, grey pleated short skirt, thigh-high black boots, white gloves, short cold-blue scarf with two short hanging ends on the chest, cold blue accents, no large pauldrons, no cape",
        "weapon": "two short swords, one in each hand",
        "palette": "cold blue, charcoal, dark leather brown, pale skin",
        "prefix": "ai_rework/ch02_ling_idle",
    },
}

NODE_LAYOUT = {
    1: ([-460, 60], [300, 100]),
    2: ([-460, 220], [320, 340]),
    3: ([-80, 220], [300, 130]),
    4: ([-460, 620], [320, 340]),
    5: ([-80, 620], [300, 130]),
    6: ([260, 620], [280, 110]),
    7: ([260, 60], [420, 180]),
    8: ([260, 280], [420, 180]),
    9: ([620, 220], [260, 100]),
    10: ([620, 360], [260, 100]),
    11: ([920, 220], [300, 330]),
    12: ([1260, 220], [220, 80]),
    13: ([1520, 220], [300, 230]),
    14: ([1860, 220], [420, 420]),
    15: ([1860, 700], [300, 130]),
    16: ([1260, 620], [280, 90]),
    17: ([1580, 620], [300, 130]),
    18: ([1920, 620], [280, 110]),
    19: ([2220, 620], [280, 100]),
    20: ([2560, 620], [420, 420]),
    21: ([-460, -260], [460, 300]),
}


def node_specs(character: dict[str, str]) -> dict[int, dict]:
    positive = BASE_PROMPT.format(
        outfit=character["outfit"], weapon=character["weapon"], palette=character["palette"]
    )
    return {
        1: {
            "type": "CheckpointLoaderSimple",
            "title": "模型",
            "widgets": [("ckpt_name", "waiIllustriousSDXL_v170.safetensors")],
            "inputs": [("ckpt_name", "COMBO", "widget")],
            "outputs": ["MODEL", "CLIP", "VAE"],
        },
        2: {
            "type": "LoadImage",
            "title": "原始帧（384）",
            "widgets": [("image", character["sprite"])],
            "ui_widgets": [character["sprite"], "image"],
            "widgets_named": {"image": character["sprite"], "upload": "image"},
            "inputs": [("image", "COMBO", "widget")],
            "outputs": ["IMAGE", "MASK"],
        },
        3: {
            "type": "ImageScale",
            "title": "放大到 1024（最近邻）",
            "widgets": [
                ("upscale_method", "nearest-exact"),
                ("width", 1024),
                ("height", 1024),
                ("crop", "disabled"),
            ],
            "inputs": [
                ("image", "IMAGE", "link"),
                ("upscale_method", "COMBO", "widget"),
                ("width", "INT", "widget"),
                ("height", "INT", "widget"),
                ("crop", "COMBO", "widget"),
            ],
            "outputs": ["IMAGE"],
        },
        4: {
            "type": "LoadImage",
            "title": "遮罩（白=重绘）",
            "widgets": [("image", character["mask"])],
            "ui_widgets": [character["mask"], "image"],
            "widgets_named": {"image": character["mask"], "upload": "image"},
            "inputs": [("image", "COMBO", "widget")],
            "outputs": ["IMAGE", "MASK"],
        },
        5: {
            "type": "ImageScale",
            "title": "遮罩放大到 1024",
            "widgets": [
                ("upscale_method", "nearest-exact"),
                ("width", 1024),
                ("height", 1024),
                ("crop", "disabled"),
            ],
            "inputs": [
                ("image", "IMAGE", "link"),
                ("upscale_method", "COMBO", "widget"),
                ("width", "INT", "widget"),
                ("height", "INT", "widget"),
                ("crop", "COMBO", "widget"),
            ],
            "outputs": ["IMAGE"],
        },
        6: {
            "type": "ImageToMask",
            "title": "取红通道作为遮罩",
            "widgets": [("channel", "red")],
            "inputs": [
                ("image", "IMAGE", "link"),
                ("channel", "COMBO", "widget"),
            ],
            "outputs": ["MASK"],
        },
        7: {
            "type": "CLIPTextEncode",
            "title": "正面提示词",
            "widgets": [("text", positive)],
            "inputs": [
                ("clip", "CLIP", "link"),
                ("text", "STRING", "widget"),
            ],
            "outputs": ["CONDITIONING"],
        },
        8: {
            "type": "CLIPTextEncode",
            "title": "负面提示词",
            "widgets": [("text", BASE_NEGATIVE)],
            "inputs": [
                ("clip", "CLIP", "link"),
                ("text", "STRING", "widget"),
            ],
            "outputs": ["CONDITIONING"],
        },
        9: {
            "type": "VAEEncode",
            "inputs": [("pixels", "IMAGE", "link"), ("vae", "VAE", "link")],
            "outputs": ["LATENT"],
        },
        10: {
            "type": "SetLatentNoiseMask",
            "title": "只噪遮罩区",
            "inputs": [("samples", "LATENT", "link"), ("mask", "MASK", "link")],
            "outputs": ["LATENT"],
        },
        11: {
            "type": "KSampler",
            "title": "采样（denoise 0.65）",
            "seed": 123456789,
            "widgets": [
                ("seed", 123456789),
                ("steps", 30),
                ("cfg", 5.0),
                ("sampler_name", "dpmpp_2m"),
                ("scheduler", "karras"),
                ("denoise", 0.65),
            ],
            "inputs": [
                ("model", "MODEL", "link"),
                ("seed", "INT", "widget"),
                ("steps", "INT", "widget"),
                ("cfg", "FLOAT", "widget"),
                ("sampler_name", "COMBO", "widget"),
                ("scheduler", "COMBO", "widget"),
                ("positive", "CONDITIONING", "link"),
                ("negative", "CONDITIONING", "link"),
                ("latent_image", "LATENT", "link"),
                ("denoise", "FLOAT", "widget"),
            ],
            "outputs": ["LATENT"],
            "control_after_generate": True,
        },
        12: {
            "type": "VAEDecode",
            "inputs": [("samples", "LATENT", "link"), ("vae", "VAE", "link")],
            "outputs": ["IMAGE"],
        },
        13: {
            "type": "ImageCompositeMasked",
            "title": "未遮罩区还原原像素",
            "widgets": [("x", 0), ("y", 0), ("resize_source", False)],
            "inputs": [
                ("destination", "IMAGE", "link"),
                ("source", "IMAGE", "link"),
                ("x", "INT", "widget"),
                ("y", "INT", "widget"),
                ("resize_source", "BOOLEAN", "widget"),
                ("mask", "MASK", "link"),
            ],
            "outputs": ["IMAGE"],
        },
        14: {
            "type": "SaveImage",
            "title": "预览 1024",
            "widgets": [("filename_prefix", character["prefix"] + "_1024")],
            "inputs": [
                ("images", "IMAGE", "link"),
                ("filename_prefix", "STRING", "widget"),
            ],
            "outputs": [],
        },
        15: {
            "type": "ImageScale",
            "title": "缩回 192（最近邻）",
            "widgets": [
                ("upscale_method", "nearest-exact"),
                ("width", 192),
                ("height", 192),
                ("crop", "disabled"),
            ],
            "inputs": [
                ("image", "IMAGE", "link"),
                ("upscale_method", "COMBO", "widget"),
                ("width", "INT", "widget"),
                ("height", "INT", "widget"),
                ("crop", "COMBO", "widget"),
            ],
            "outputs": ["IMAGE"],
        },
        16: {
            "type": "MaskToImage",
            "title": "原始 alpha",
            "inputs": [("mask", "MASK", "link")],
            "outputs": ["IMAGE"],
        },
        17: {
            "type": "ImageScale",
            "widgets": [
                ("upscale_method", "nearest-exact"),
                ("width", 192),
                ("height", 192),
                ("crop", "disabled"),
            ],
            "inputs": [
                ("image", "IMAGE", "link"),
                ("upscale_method", "COMBO", "widget"),
                ("width", "INT", "widget"),
                ("height", "INT", "widget"),
                ("crop", "COMBO", "widget"),
            ],
            "outputs": ["IMAGE"],
        },
        18: {
            "type": "ImageToMask",
            "title": "alpha 转遮罩",
            "widgets": [("channel", "red")],
            "inputs": [
                ("image", "IMAGE", "link"),
                ("channel", "COMBO", "widget"),
            ],
            "outputs": ["MASK"],
        },
        19: {
            "type": "JoinImageWithAlpha",
            "title": "还原透明通道",
            "inputs": [("image", "IMAGE", "link"), ("alpha", "MASK", "link")],
            "outputs": ["IMAGE"],
        },
        20: {
            "type": "SaveImage",
            "title": "成品 192（RGBA）",
            "widgets": [("filename_prefix", character["prefix"] + "_192")],
            "inputs": [
                ("images", "IMAGE", "link"),
                ("filename_prefix", "STRING", "widget"),
            ],
            "outputs": [],
        },
        21: {
            "type": "MarkdownNote",
            "title": "使用说明",
            "widgets": [(
                "text",
                "## 使用步骤\n\n"
                "1. **原始帧** 选 `ai_rework_keyframes/src_384/` 里的 `_src_384.png`。\n"
                "2. **遮罩** 选同名 `_mask_armor.png`；白=重绘、黑=保留。"
                "需要精确控制就用 Aseprite/Photoshop 改这张 PNG，或换成 `_mask_full.png`。\n"
                "3. **denoise** 0.55–0.75：低=改动小、保留原像素；高=重画更狠。\n"
                "4. 先跑 `idle` 定风格，确认后再换 `run / light_1 / light_3 / hurt` 等帧。\n"
                "5. 输出 `_192` 是 RGBA；再按《AI改造流程_v1.md》§5 人工清理。\n\n"
                "> 本机只有 `waiIllustriousSDXL` 这个二次元底模，不是专用像素模型，"
                "生成结果一定需要人工修描边与手部。",
            )],
            "inputs": [],
            "outputs": [],
        },
    }


EDGES = [
    (1, 0, 11, "model", "MODEL"),
    (1, 1, 7, "clip", "CLIP"),
    (1, 1, 8, "clip", "CLIP"),
    (1, 2, 9, "vae", "VAE"),
    (1, 2, 12, "vae", "VAE"),
    (2, 0, 3, "image", "IMAGE"),
    (3, 0, 9, "pixels", "IMAGE"),
    (3, 0, 13, "destination", "IMAGE"),
    (4, 0, 5, "image", "IMAGE"),
    (5, 0, 6, "image", "IMAGE"),
    (6, 0, 10, "mask", "MASK"),
    (6, 0, 13, "mask", "MASK"),
    (7, 0, 11, "positive", "CONDITIONING"),
    (8, 0, 11, "negative", "CONDITIONING"),
    (9, 0, 10, "samples", "LATENT"),
    (10, 0, 11, "latent_image", "LATENT"),
    (11, 0, 12, "samples", "LATENT"),
    (12, 0, 13, "source", "IMAGE"),
    (13, 0, 14, "images", "IMAGE"),
    (13, 0, 15, "image", "IMAGE"),
    (2, 1, 16, "mask", "MASK"),
    (16, 0, 17, "image", "IMAGE"),
    (17, 0, 18, "image", "IMAGE"),
    (15, 0, 19, "image", "IMAGE"),
    (18, 0, 19, "alpha", "MASK"),
    (19, 0, 20, "images", "IMAGE"),
]


def build(character: dict[str, str]) -> tuple[dict, dict]:
    specs = node_specs(character)
    nodes = []
    links = []
    link_id = 0

    for node_id in sorted(specs):
        spec = specs[node_id]
        position, size = NODE_LAYOUT[node_id]
        ui_inputs = []
        for name, type_name, kind in spec["inputs"]:
            entry = {"name": name, "type": type_name}
            if kind == "widget":
                entry["widget"] = {"name": name}
                entry["link"] = None
            else:
                entry["link"] = None
            ui_inputs.append(entry)

        node = {
            "id": node_id,
            "type": spec["type"],
            "pos": position,
            "size": size,
            "flags": {},
            "order": 0,
            "mode": 0,
            "inputs": ui_inputs,
            "outputs": [
                {"name": type_name, "type": type_name, "links": []}
                for type_name in spec["outputs"]
            ],
            "properties": {"Node name for S&R": spec["type"]},
        }
        if "title" in spec:
            node["title"] = spec["title"]
        if "widgets" in spec:
            widget_values = [value for _, value in spec["widgets"]]
            if spec.get("control_after_generate"):
                # KSampler 的 seed 后紧跟 control_after_generate
                widget_values.insert(1, "randomize")
            node["widgets_values"] = spec.get("ui_widgets", widget_values)
            if spec.get("widgets_named"):
                node["widgets_values_named"] = spec["widgets_named"]
        else:
            node["widgets_values"] = []
        nodes.append(node)

    node_map = {node["id"]: node for node in nodes}

    for src_id, src_slot, dst_id, dst_name, type_name in EDGES:
        link_id += 1
        dst_node = node_map[dst_id]
        target_index = next(
            index for index, entry in enumerate(dst_node["inputs"]) if entry["name"] == dst_name
        )
        dst_node["inputs"][target_index]["link"] = link_id
        src_node = node_map[src_id]
        src_node["outputs"][src_slot]["links"].append(link_id)
        links.append([link_id, src_id, src_slot, dst_id, target_index, type_name])

    # 填 order：按节点创建顺序即可，后端按连线执行。
    for index, node in enumerate(nodes):
        node["order"] = index

    workflow = {
        "id": str(uuid.uuid4()),
        "revision": 0,
        "last_node_id": max(specs),
        "last_link_id": link_id,
        "nodes": nodes,
        "links": links,
        "groups": [],
        "config": {},
        "extra": {
            "ds": {"scale": 0.65, "offset": [640, 360]},
            "frontendVersion": "1.57.4",
        },
        "version": 0.4,
    }
    return workflow, specs


def to_api_prompt(specs: dict[int, dict]) -> dict:
    api: dict[str, dict] = {}
    connected = {(dst_id, name) for _, _, dst_id, name, _ in EDGES}
    widget_lookup: dict[tuple[int, str], object] = {}
    for node_id, spec in specs.items():
        for name, value in spec.get("widgets", []):
            widget_lookup[(node_id, name)] = value

    for node_id, spec in specs.items():
        if spec["type"] == "MarkdownNote":
            continue
        inputs = {}
        for name, _type_name, kind in spec["inputs"]:
            if kind == "widget":
                inputs[name] = widget_lookup[(node_id, name)]
            else:
                source = next(
                    (
                        (src_id, src_slot)
                        for src_id, src_slot, dst_id, dst_name, _ in EDGES
                        if dst_id == node_id and dst_name == name
                    ),
                    None,
                )
                if source is not None:
                    inputs[name] = [str(source[0]), source[1]]
        api[str(node_id)] = {"class_type": spec["type"], "inputs": inputs}
    return api


def validate(workflow_name: str, api: dict) -> None:
    request = urllib.request.Request(
        "http://127.0.0.1:8188/prompt",
        data=json.dumps({"prompt": api, "client_id": str(uuid.uuid4())}).encode(),
        headers={"Content-Type": "application/json"},
    )
    try:
        result = json.load(urllib.request.urlopen(request, timeout=30))
    except urllib.error.HTTPError as error:
        print(error.read().decode("utf-8", errors="replace"))
        raise
    prompt_id = result["prompt_id"]
    print(f"  已提交验证: {workflow_name} ({prompt_id})")
    for _ in range(180):
        time.sleep(2)
        history = json.load(
            urllib.request.urlopen(f"http://127.0.0.1:8188/history/{prompt_id}", timeout=10)
        )
        if prompt_id in history:
            status = history[prompt_id].get("status", {}).get("status_str")
            print(f"  验证结果: {status}")
            if status != "success":
                messages = history[prompt_id].get("status", {}).get("messages")
                print(json.dumps(messages, ensure_ascii=False)[:2000])
            return
    print("  验证超时")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--validate", action="store_true", help="提交到本机 ComfyUI 验证")
    args = parser.parse_args()

    WORKFLOW_DIR.mkdir(parents=True, exist_ok=True)
    for key, character in CHARACTERS.items():
        workflow, specs = build(character)
        path = WORKFLOW_DIR / f"AI改造_局部重绘_{key}.json"
        path.write_text(
            json.dumps(workflow, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        print(f"已生成: {path}")
        if args.validate:
            validate(character["label"], to_api_prompt(specs))


if __name__ == "__main__":
    main()

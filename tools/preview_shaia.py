#!/usr/bin/env python3
"""Build contact sheets and GIF previews from the cropped Shaia set."""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw

GROUPS = [
    ("idle", "sprites_common", "common_00_idle_stand_A"),
    ("run", "sprites_common", "common_12_run"),
    ("jump", "sprites_common", "common_21_jump"),
    ("guard", "sprites_common", "common_31_guard_stand"),
    ("attack_1", "sprites_attack", "attack_01_cobination01"),
    ("attack_2", "sprites_attack", "attack_02_cobination02"),
    ("attack_3", "sprites_attack", "attack_03_cobination03"),
    ("hurt", "sprites_damage", "damage_01_damage"),
]


def frames_for(root: Path, folder: str, prefix: str):
    return sorted((root / folder).glob(prefix + "*.png"))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", required=True, type=Path)
    parser.add_argument("--dst", required=True, type=Path)
    args = parser.parse_args()

    src = args.src.resolve()
    dst = args.dst.resolve()
    dst.mkdir(parents=True, exist_ok=True)

    # Contact sheet: one row per action, fixed canvas so baselines line up.
    cell_w, cell_h, gap, label_w = 192, 192, 4, 72
    rows = []
    for label, folder, prefix in GROUPS:
        frames = frames_for(src, folder, prefix)
        if frames:
            rows.append((label, frames))
    width = label_w + max(len(f) for _, f in rows) * (cell_w + gap)
    height = len(rows) * (cell_h + gap) + 8
    sheet = Image.new("RGBA", (width, height), (34, 34, 40, 255))
    draw = ImageDraw.Draw(sheet)
    for r, (label, frames) in enumerate(rows):
        y = 4 + r * (cell_h + gap)
        draw.text((6, y + 8), label, fill=(230, 230, 230, 255))
        for c, frame in enumerate(frames):
            img = Image.open(frame).convert("RGBA")
            sheet.alpha_composite(img, (label_w + c * (cell_w + gap), y))
    sheet.save(dst / "_contact_sheet_core.png")

    # GIF previews: idle, run, attack_1, guard.
    for label, folder, prefix in GROUPS:
        if label not in {"idle", "run", "attack_1", "guard"}:
            continue
        frames = frames_for(src, folder, prefix)
        if not frames:
            continue
        imgs = [Image.open(f).convert("RGBA") for f in frames]
        # GIF has no alpha blending against the dark editor bg; flatten it.
        flat = []
        for img in imgs:
            bg = Image.new("RGBA", img.size, (34, 34, 40, 255))
            bg.alpha_composite(img)
            flat.append(bg.convert("P", palette=Image.ADAPTIVE, colors=255))
        flat[0].save(
            dst / f"_{label}.gif",
            save_all=True,
            append_images=flat[1:],
            duration=90,
            loop=0,
            disposal=2,
        )

    print("wrote", dst)


if __name__ == "__main__":
    main()

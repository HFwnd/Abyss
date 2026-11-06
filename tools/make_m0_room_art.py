#!/usr/bin/env python3
"""生成 M0 房间的结构化占位图：32×32 地块 + 960×540 背景。

这些是几何/结构素材（TileSet、背景底板），先程序化占位；
正式的苔绿残垣背景与地块后续用 ComfyUI 出概念图后精修替换。
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
ENV = ROOT / "assets" / "environment" / "act1_moss_ruins"
TILES = ENV / "tiles"
BG = ENV / "backgrounds"

TILE = 32

STONE_DARK = (24, 26, 30, 255)
STONE_MID = (56, 58, 68, 255)
STONE_LIGHT = (104, 112, 124, 255)
MOSS_DARK = (44, 62, 40, 255)
MOSS = (96, 138, 74, 255)
MOSS_LIGHT = (132, 176, 96, 255)
EDGE = (10, 9, 14, 255)


def make_tiles() -> Image.Image:
    sheet = Image.new("RGBA", (TILE * 4, TILE), (0, 0, 0, 0))

    # 0 地面填充：深石 + 苔点
    tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    for y in range(TILE):
        for x in range(TILE):
            c = STONE_DARK if (x // 8 + y // 8) % 2 == 0 else STONE_MID
            d.point((x, y), c)
    for x, y in [(4, 6), (9, 17), (21, 11), (26, 24), (14, 27)]:
        d.rectangle([x, y, x + 1, y + 1], fill=MOSS_DARK)
    sheet.paste(tile, (0, 0))

    # 1 地面顶层：苔绿顶边 + 石身
    tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    for y in range(TILE):
        for x in range(TILE):
            d.point((x, y), STONE_DARK if y > 8 else STONE_MID)
    d.rectangle([0, 0, TILE - 1, 5], fill=MOSS)
    d.rectangle([0, 0, TILE - 1, 1], fill=MOSS_LIGHT)
    d.rectangle([0, 6, TILE - 1, 7], fill=MOSS_DARK)
    d.line([0, 8, TILE - 1, 8], fill=EDGE)
    for x in range(0, TILE, 7):
        d.line([x, 9, x + 3, 12], fill=STONE_MID)
    sheet.paste(tile, (TILE, 0))

    # 2 单向平台：上表层 14 px，其余透明
    tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    d.rectangle([0, 0, TILE - 1, 3], fill=MOSS)
    d.rectangle([0, 0, TILE - 1, 1], fill=MOSS_LIGHT)
    d.rectangle([0, 4, TILE - 1, 10], fill=STONE_MID)
    d.rectangle([0, 11, TILE - 1, 12], fill=STONE_DARK)
    d.line([0, 13, TILE - 1, 13], fill=EDGE)
    sheet.paste(tile, (TILE * 2, 0))

    # 3 墙体：砖缝
    tile = Image.new("RGBA", (TILE, TILE), STONE_DARK)
    d = ImageDraw.Draw(tile)
    for y in range(0, TILE, 8):
        d.line([0, y, TILE - 1, y], fill=EDGE)
        offset = 0 if (y // 8) % 2 == 0 else 16
        for x in range(offset, TILE, 16):
            d.line([x, y, x, y + 7], fill=EDGE)
    sheet.paste(tile, (TILE * 3, 0))

    return sheet


def make_background() -> Image.Image:
    w, h = 1600, 540
    img = Image.new("RGB", (w, h), (18, 16, 24))
    d = ImageDraw.Draw(img)

    # 纵向渐变：上方更暗
    for y in range(h):
        t = y / h
        c = (
            int(14 + 10 * t),
            int(13 + 9 * t),
            int(20 + 10 * t),
        )
        d.line([0, y, w, y], fill=c)

    # 远景残柱
    for i, x in enumerate(range(40, w, 120)):
        top = 90 + (i * 37) % 120
        d.rectangle([x, top, x + 26, h - 40], fill=(26, 27, 33))
        d.rectangle([x - 6, top, x + 32, top + 8], fill=(34, 36, 43))
    # 中景拱门
    for x1 in (180, 540, 900, 1260):
        d.arc([x1, 120, x1 + 240, 420], 180, 360, fill=(38, 41, 46), width=18)
    # 地面雾
    for y in range(h - 90, h):
        d.line([0, y, w, y], fill=(36, 44, 38))
    # 苔点
    for i in range(420):
        x = (i * 97) % w
        y = (i * 61) % (h - 120) + 60
        d.point((x, y), fill=(41, 56, 37))

    return img.resize((3200, 1080), Image.Resampling.NEAREST)


def main() -> None:
    TILES.mkdir(parents=True, exist_ok=True)
    BG.mkdir(parents=True, exist_ok=True)
    make_tiles().save(TILES / "m0_tiles_placeholder.png")
    make_background().save(BG / "m0_bg_placeholder.png")
    print("tiles ->", TILES / "m0_tiles_placeholder.png")
    print("bg    ->", BG / "m0_bg_placeholder.png")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""生成 M0 房间的 32×32 结构化占位地块。

背景已换成 ComfyUI 生成的 `m0_bg_v01.png`，旧的程序化背景占位
（`m0_bg_placeholder.png`）已清理；本脚本只负责 TileSet 占位图，
等正式 TileSet 到位后再替换。
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
ENV = ROOT / "assets" / "environment" / "act1_moss_ruins"
TILES = ENV / "tiles"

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


def main() -> None:
    TILES.mkdir(parents=True, exist_ok=True)
    make_tiles().save(TILES / "m0_tiles_placeholder.png")
    print("tiles ->", TILES / "m0_tiles_placeholder.png")


if __name__ == "__main__":
    main()

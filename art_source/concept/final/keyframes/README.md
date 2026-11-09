# 主角关键帧候选

| 文件 | 尺度 | 用途 |
|---|---|---|
| `ch01_fei_idle_side_256.png` | 人物总高约 196 px | 概念尺度细节参考，不直接进游戏 |
| `ch01_fei_idle_ingame_256.png` | 人物总高约 130 px | 自动 2px：概念图降采样，目标总高 128 px |
| `ch01_fei_idle_moss_256.png` | 人物总高约 128 px | **MOSS 原生像素候选（更清晰）**，带 1px 红血槽；脚底 y=245 |
| `ch02_ling_idle_side_256.png` | 人物总高约 185 px | 概念尺度细节参考，不直接进游戏 |
| `ch02_ling_idle_ingame_256.png` | 人物总高约 121 px | 自动 2px：概念图降采样，目标总高 120 px |
| `ch02_ling_idle_moss_256.png` | 人物总高约 120 px | **MOSS 原生像素候选（更清晰）**；脚底 y=245 |

## 方法

### 自动 2px（概念图降采样）

```bash
python tools/build_2px_keyframe.py \
    art_source/concept/final/ch01_fei_concept_side_256.png \
    art_source/concept/final/keyframes/ch01_fei_idle_ingame_256.png \
    --head-box 108,44,170,100 --target-height 128

python tools/build_2px_keyframe.py \
    art_source/concept/final/ch02_ling_concept_side_256.png \
    art_source/concept/final/keyframes/ch02_ling_idle_ingame_256.png \
    --head-box 108,56,154,96 --target-height 120
```

- 全图量化到 32 色；身体与武器按 2×2 众数降采样，头部矩形保留 1px 细节。
- alpha 按阈值 128 二值化，不留半透明缩放糊边；像素边缘在游戏内是硬的。
- 概念三视图的人物本体 192 / 184 px 是**细节稿尺度**，不是游戏内 1:1；游戏内按总高 128 / 120 px 生成，与碰撞盒 56×88、视觉尺寸 96×128 对齐。
- 自动 2px 只作关键帧候选；边界、零星像素与动作帧仍需手绘清理。
- 两人对照表：`../review/idle_keyframes_fei_ling_256.png`。

### MOSS 原生像素候选（更清晰）

```bash
python tools/build_moss_sprite.py <raw.png> \
    art_source/concept/final/keyframes/ch01_fei_idle_moss_256.png \
    --target-height 128 --red-fuller
```

- 来源：MOSS-Image-SFT + 8-step DMD LoRA 256×256 文生图，选中的 raw 为 `abyss_fei_v2_00004_.png` / `abyss_ling_v1_00004_.png`。
- 处理：边界抠底 → 最大连通域 → 按目标总高缩放并压 2px 块 → 32 色量化 + alpha 二值化 → 脚底/锚点对齐。
- 比概念图降采样的自动 2px 清楚得多，接近 Shaia 的原生像素密度；但仍不是手绘正式帧。
- 对照表：`../review/idle_keyframes_auto_vs_moss.png`。
- 生成参数与完整提示词见 `docs/AI形象生成记录_v1.md` §11。

## 下一步

1. 确认 idle 关键帧：优先评审 `ch01_fei_idle_moss_256.png` / `ch02_ling_idle_moss_256.png`。
2. 按 `art_source/derived/anim_map.json` 的 Shaia 姿势，逐组补 run / light_1 / light_3 / hurt / block 等 12 张关键帧。
3. 关键帧通过后再批量重绘全套帧；替换前游戏内继续用 Shaia 占位。

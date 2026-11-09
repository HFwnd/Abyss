# 主角关键帧候选

| 文件 | 尺度 | 用途 |
|---|---|---|
| `ch01_fei_idle_side_256.png` | 人物总高约 196 px | 概念尺度细节参考，不直接进游戏 |
| `ch01_fei_idle_ingame_256.png` | 人物总高约 130 px | 游戏内尺度候选，目标总高 128 px；脚底最低像素 y=246，锚点 x=132 |
| `ch02_ling_idle_side_256.png` | 人物总高约 185 px | 概念尺度细节参考，不直接进游戏 |
| `ch02_ling_idle_ingame_256.png` | 人物总高约 121 px | 游戏内尺度候选，目标总高 120 px；脚底最低像素 y=245，锚点 x=132 |

## 方法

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

## 下一步

1. 确认 idle 关键帧的头部/脚底/轮廓。
2. 按 `art_source/derived/anim_map.json` 的 Shaia 姿势，逐组补 run / light_1 / light_3 / hurt / block 等 12 张关键帧。
3. 关键帧通过后再批量重绘全套帧；替换前游戏内继续用 Shaia 占位。

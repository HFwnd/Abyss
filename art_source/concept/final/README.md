# 主角概念定稿（256 × 256）

| 项 | 内容 |
|---|---|
| 日期 | 2026-11-06 |
| 来源 | Qwen-Image 2.1 文生图 + Qwen-Image-Edit 转面；32 色清理 |
| 规格 | 画布 256 × 256；人物本体高 绋 192 px / 泠 184 px（概念细节稿尺度，非游戏内 1:1）；脚底 y=245；锚点 x=132；透明 RGBA |
| 色数 | 30–32 色 |
| 状态 | 概念/基线稿；已出 idle 2px 关键帧候选（`keyframes/`），尚不是最终逐帧素材 |

## 文件

| 角色 | 视图 | 文件 |
|---|---|---|
| 绋 | 侧面 | `ch01_fei_concept_side_256.png` |
| 绋 | 侧面（五官精修） | `ch01_fei_concept_side_refined_256.png` |
| 绋 | 正面 | `ch01_fei_concept_front_256.png` |
| 绋 | 正面（五官精修） | `ch01_fei_concept_front_refined_256.png` |
| 绋 | 背面 | `ch01_fei_concept_back_256.png` |
| 泠 | 侧面 | `ch02_ling_concept_side_256.png` |
| 泠 | 侧面（五官精修） | `ch02_ling_concept_side_refined_256.png` |
| 泠 | 正面 | `ch02_ling_concept_front_256.png` |
| 泠 | 正面（五官精修） | `ch02_ling_concept_front_refined_256.png` |
| 泠 | 背面 | `ch02_ling_concept_back_256.png` |

## 审阅表

- `review/turnaround_fei_256_clean.png`
- `review/turnaround_ling_256_clean.png`
- `review/concept_sheet_256_clean.png`
- `review/height_compare_256_clean.png`
- `review/idle_keyframe_compare_256.png`（绋：概念 / 2px 全尺寸 / 2px 游戏内 / Shaia 占位）
- `review/idle_keyframes_fei_ling_256.png`（绋 / 泠双人关键帧对照）
- `review/idle_keyframes_auto_vs_moss.png`（自动 2px / MOSS 原生像素 / Shaia 对照）
- `review/refined_face_compare.png`（绋：原版 / 精修五官 / 直接缩小 nearest / lanczos）
- `review/refined_face_compare_ling.png`（泠：原版 / 精修五官 / 直接缩小 nearest / lanczos）
- `review/direct_vs_moss.png`（绋：精修立绘 / 直接缩小 / MOSS 2px / Shaia）
- `review/direct_vs_moss_ling.png`（泠：精修立绘 / 直接缩小 / MOSS 2px / Shaia）
- `review/refined_face_compare_front.png`（绋 / 泠：原版正面 / 精修正面）
- `review/in_game_scale_compare.png`（房间内 1:1 尺度：Shaia / 绋 direct / 泠 direct / 绋 MOSS）

## 关键帧候选

| 文件 | 说明 |
|---|---|
| `keyframes/ch01_fei_idle_side_256.png` | 绋 2px 全尺寸细节参考，不直接进游戏 |
| `keyframes/ch01_fei_idle_ingame_256.png` | 绋自动 2px 游戏内候选：目标总高 128 px |
| `keyframes/ch01_fei_idle_direct_256.png` | **绋精修五官后直接缩小（nearest，1px 像素）**，当前首选 |
| `keyframes/ch01_fei_idle_direct_rim_256.png` | 绋直接缩小 + 方向性 rim，暗背景可读性版 |
| `keyframes/ch01_fei_idle_moss_256.png` | 绋 MOSS 原生像素候选；2px 块，单格偏大，作对照 |
| `keyframes/ch02_ling_idle_side_256.png` | 泠 2px 全尺寸细节参考，不直接进游戏 |
| `keyframes/ch02_ling_idle_ingame_256.png` | 泠自动 2px 游戏内候选：目标总高 120 px |
| `keyframes/ch02_ling_idle_direct_256.png` | **泠精修五官后直接缩小（nearest，1px 像素）**，当前首选 |
| `keyframes/ch02_ling_idle_direct_rim_256.png` | 泠直接缩小 + 方向性 rim，暗背景可读性版 |
| `keyframes/ch02_ling_idle_moss_256.png` | 泠 MOSS 原生像素候选；2px 块，单格偏大，作对照 |

- 生成工具：`tools/build_2px_keyframe.py`（概念降采样）、`tools/build_direct_keyframe.py`（直接缩小）与 `tools/build_moss_sprite.py`（MOSS 原生像素）；方法与限制见 `keyframes/README.md`。
- 关键帧 alpha 已按阈值 128 二值化，避免游戏内半透明边缘发糊。
- 直接缩小保留 1px 像素，比 MOSS 的 2px 块更细；首选 `ch01_fei_idle_direct_256.png` / `ch02_ling_idle_direct_256.png`。
- 暗背景可读性用 `_direct_rim_256.png`（上/左浅、下/右深 1px 轮廓），1:1 对照见 `review/in_game_scale_compare.png`。
- **尺度结论**：概念图人物 192 / 184 px 只用于细节参考；游戏内关键帧按总高 128 / 120 px 生成，与碰撞盒 56×88、视觉尺寸 96×128 对齐，否则会比 Shaia 占位高约 60%。

## 说明

- 生成参数、种子与提示词见 `../generation_manifest.csv`。
- 缩放与落点见 `../port_256_manifest.csv`。
- 脸、眼睛、嘴保留；绋 / 泠侧面五官已精修，正面 / 背面待同法处理。
- 泠的围巾偏亮，正式像素帧要压回 `#3F7FA3`，青色只留围巾端点和眼睛。
- 这些 PNG 通过 `.gitignore` 的定向例外入库；其他 `art_source` 第三方素材仍不入库。

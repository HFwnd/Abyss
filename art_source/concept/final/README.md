# 主角概念定稿（256 × 256）

| 项 | 内容 |
|---|---|
| 日期 | 2026-11-06 |
| 来源 | Qwen-Image 2.1 文生图 + Qwen-Image-Edit 转面；32 色清理 |
| 规格 | 画布 256 × 256；人物本体高 绋 192 px / 泠 184 px；脚底 y=245；锚点 x=132；透明 RGBA |
| 色数 | 30–32 色 |
| 状态 | 概念/基线稿，不是最终 2px 块逐帧素材 |

## 文件

| 角色 | 视图 | 文件 |
|---|---|---|
| 绋 | 侧面 | `ch01_fei_concept_side_256.png` |
| 绋 | 正面 | `ch01_fei_concept_front_256.png` |
| 绋 | 背面 | `ch01_fei_concept_back_256.png` |
| 泠 | 侧面 | `ch02_ling_concept_side_256.png` |
| 泠 | 正面 | `ch02_ling_concept_front_256.png` |
| 泠 | 背面 | `ch02_ling_concept_back_256.png` |

## 审阅表

- `review/turnaround_fei_256_clean.png`
- `review/turnaround_ling_256_clean.png`
- `review/concept_sheet_256_clean.png`
- `review/height_compare_256_clean.png`

## 说明

- 生成参数、种子与提示词见 `../generation_manifest.csv`。
- 缩放与落点见 `../port_256_manifest.csv`。
- 脸、眼睛、嘴保留；尚未按 2 px 块手绘，也没有逐帧动作。
- 泠的围巾偏亮，正式像素帧要压回 `#3F7FA3`，青色只留围巾端点和眼睛。
- 这些 PNG 通过 `.gitignore` 的定向例外入库；其他 `art_source` 第三方素材仍不入库。

# AI 形象生成记录 v1

| 项 | 内容 |
|---|---|
| 日期 | 2026-11-04 |
| 工具 | 本地 ComfyUI 0.43.1 + Qwen-Image 2.1（int8） |
| 输入依据 | `docs/AI形象提示词_v1.md`；`docs/主角形象设定_v1.md` |
| 产出 | 绋 / 泠 各 3 张侧面候选 + 2 张正面候选 + 1 张背面；选定 6 张组成三视图 |
| 机器记录 | `art_source/concept/generation_manifest.csv`（含种子、提示词、参考图） |
| 状态 | 生成完成，未替换旧基线；风格方向待拍板 |

---

## 0. 为什么用 Qwen-Image 2.1

本地可用模型里：

- `waiIllustriousSDXL_v170.safetensors`：SDXL 动漫底模，出图快，但像素风和暗色重甲的控制力弱于 Qwen-Image。
- `anima-base-v1.0` / `moss_image_sft`：偏动漫插画，适合二次元角色，但对「巨剑、重甲、像素颗粒」的约束不如 Qwen-Image 稳。
- `qwen_image_2.1_int8_convrot`：对英文长提示词、颜色、构图和「保持同一角色」的编辑指令服从度最好；本轮先跑通，效果达到可用。

最终参数：

```
UNET      qwen_image_2.1_int8_convrot.safetensors
CLIP      qwen3vl_8b_int8_convrot.safetensors（type=qwen_image）
VAE       qwen_image_2.1_vae_bf16.safetensors
Cache     QwenImage21Cache（device=auto, dtype=default）
采样      euler / simple, 25 steps, cfg 1.0, denoise 1.0
尺寸      896 × 1344（2:3）
```

文生图用 `EmptyLatentImage`；转正面 / 背面用 Qwen-Image-Edit 的参考图输入，参考图固定为选定的侧面图，保证发型、甲型、配色和武器不变。

---

## 1. 选定结果

### 绋 · v02

| 视图 | 文件 | 种子 | 说明 |
|---|---|---|---|
| 侧面（基准） | `art_source/concept/concept_fei_v02_qwen_03.png` | 41003 | 纯侧视，高盘发髻、宽肩、深灰钢甲、红腰带、巨剑低垂；剪影最干净 |
| 正面 | `art_source/concept/concept_fei_front_b.png` | 51003 | 右手握剑垂在身体右侧，避免剑挡在身体正前方 |
| 背面 | `art_source/concept/concept_fei_back.png` | 51002 | 背面发髻、红腰带垂片、巨剑位置保持一致 |

三视图合成：`art_source/concept/turnaround_fei_v02.png`

### 泠 · v01

| 视图 | 文件 | 种子 | 说明 |
|---|---|---|---|
| 侧面（基准） | `art_source/concept/concept_ling_v01_qwen_03.png` | 42003 | 齐耳蓝黑短发、冷蓝短围巾两条短尾、双短剑在腰后交叉 |
| 正面 | `art_source/concept/concept_ling_front_b.png` | 52003 | 双剑在左右腰侧各露一个剑柄，避免全挂在一侧 |
| 背面 | `art_source/concept/concept_ling_back.png` | 52002 | 双剑交叉在腰后清晰可见，围巾绕颈 |

三视图合成：`art_source/concept/turnaround_ling_v01.png`

候选总览：`art_source/concept/concept_candidates_v1.png`

---

## 2. 与旧基线的关系

旧文件未覆盖：

- `art_source/concept/front_fei_v01.png`：黑白红极简块面风的正面图，来自之前的生成 / 编辑流程。
- `art_source/concept/front_ling_v01.png`、`weapon_fei_v01.png`、`weapon_ling_v01.png`：同一流程拆出的正 / 背面与武器层。
- 原先的 `concept_fei_v01.png` 在写作时已不在目录里（并行流程可能移走或替换），同源正视图保留在 `front_fei_v01.png`，所以旧风格仍有据可查。

本轮 v02 / v01 是**另一套风格**：完整暗色奇幻像素立绘，保留 2 px 块和 1 px 描边，但比旧基线多了金属明暗与甲片层次。两套都留着，等拍板后再决定哪套进 `主角形象设定_v1.md` 的基线。

差异点：

| 项 | 旧基线 v01 | 本轮 Qwen v02 / v01 |
|---|---|---|
| 画面 | 黑白 + 红，纯色块 | 深灰钢甲 + 暗红，带金属明暗 |
| 绋的红色 | 前摆 + 袖 + 剑刃大面积 | 腰带 + 剑身血槽，红色面积更小 |
| 泠的围巾 | 单块蓝色三角 | 绕颈一圈 + 两条短尾 |
| 泠的双剑 | 大腿外侧挂载 | 腰后交叉 |
| 用途 | 像素拆件、快速改色 | 形象定稿、三视图、参考板 |

---

## 3. 观察到的问题

1. **Qwen-Image 2.1 的侧视图偏 3/4**：绋的候选 01 / 02 带一点正面角度，候选 03 最接近纯侧视。如果后续要严格侧视，需要在提示词里加强 `pure side profile`，或直接用参考图编辑。
2. **正面 / 背面的一致性靠参考图**：转面会轻微改变甲片分块和剑的长度，三视图不是像素级严格对齐，只能作为造型参考，不能直接当逐帧素材。
3. **泠的双剑位置最不稳定**：正面候选 A 把双剑都放在左侧，候选 B 才做到左右各露一个剑柄；背面最稳。后续做像素帧时以背面和侧面为准。
4. **泠的围巾偏亮**：正面 / 背面的蓝色比设定的 `#3F7FA3` 更饱和，进像素阶段要压回色板。
5. **绋的剑刃红色偏宽**：目前像一条红色刃带，设定要的是「一条红色血槽线」；进像素阶段要收窄。
6. **两人都带了一点 3/4 视角的鼻子阴影**：像素阶段只保留眼睛和嘴，鼻子阴影要去掉。

---

## 4. 下一步

1. 拍板风格：旧基线（黑白红极简）还是本轮 Qwen 像素立绘；或者以本轮为准，旧基线只留作拆件参考。
2. 若本轮通过，把选定图写进 `主角形象设定_v1.md` 的基线，并更新色板核对。
3. 已完成一次 192 × 192 侧视快速检查：`check_fei_side_192.png`、`check_ling_side_192.png`，4× 预览见 `readability_192_check.png`。绋的发髻、红腰带、巨剑可读；泠的围巾可读，但双剑在 192 下偏细，正式像素帧要把剑身加粗 1–2 px。
4. 通过后再进 `tools/gen_ai_keyframes.py` 的逐帧改造；当前这 6 张只解决「长什么样」，不解决「怎么动」。

---

## 5. 复现方式

- 文生图：ComfyUI 节点组合见 `generation_manifest.csv` 的 `method=text-to-image` 行；模型、种子、提示词、负向都在表里。
- 转面：`method=edit` 行，`reference` 列是参考图；使用 `TextEncodeQwenImage21` 的 `images.image_1` 输入，KSampler 的 latent 直接接编码器的第 3 个输出。
- 所有输出保存在 `art_source/concept/`；PNG 被 `.gitignore` 排除，只留本机，`generation_manifest.csv` 可提交。

---

## 6. 384 × 384 画布修订（2026-11-04 追加，已废弃）

> 本节 384 版本已于 2026-11-07 清理删除，只保留规格与决策记录，不再作为交付物。

用户修正规格：**画布 384 × 384，人物本体高 192 px，泠比绋矮一点**。已按此重排选定三视图，不重新生成。

### 6.1 尺寸规则

| 项 | 绋 | 泠 |
|---|---|---|
| 画布 | 384 × 384 | 384 × 384 |
| 人物本体高 | 192 px（含发髻） | 184 px（含头发） |
| 脚底基线 | y = 362（底部留 22 px） | y = 362 |
| 水平中心 | 身体中心 x = 192 | 身体中心 x = 192 |
| 背景 | 透明 RGBA | 透明 RGBA |
| 武器 | 允许伸出 192 px 人物框，但须留在 384 画布内 | 同左 |

说明：

- 「人物高」按头顶到脚底测量，含发髻 / 头发；不含伸出体外的武器。
- 武器不强制塞进 192 × 192，因为绋的巨剑横跨范围本来就大于人物本体；只要完整落在 384 画布内即可。
- 重采样从 896 × 1344 / 832 × 1248 的概念图用 LANCZOS 缩到目标高度；这不是最终像素网格重绘，正式 384 帧仍需按 2 px 块重新对齐。

### 6.2 输出文件

| 角色 | 视图 | 文件 |
|---|---|---|
| 绋 | 侧面 | `art_source/concept/concept_fei_v02_qwen_03_384.png` |
| 绋 | 正面 | `art_source/concept/concept_fei_front_b_384.png` |
| 绋 | 背面 | `art_source/concept/concept_fei_back_384.png` |
| 泠 | 侧面 | `art_source/concept/concept_ling_v01_qwen_03_384.png` |
| 泠 | 正面 | `art_source/concept/concept_ling_front_b_384.png` |
| 泠 | 背面 | `art_source/concept/concept_ling_back_384.png` |

对照表：

- 绋：`art_source/concept/turnaround_fei_v02_384.png`
- 泠：`art_source/concept/turnaround_ling_v01_384.png`
- 同基线身高对比：`art_source/concept/height_compare_384.png`

### 6.3 待同步

全局文档当前已由并行 M0 实测改成「主角 256 × 256、敌人 192 × 192」，与本次生成用的 384 × 384 画布不是同一套口径。本次只改生成图与本文，没有改全局规格；是否把主角正式帧统一成 384 × 384，需要再确认，避免和并行编辑冲突。

---

## 7. 256 × 256 画布最终修订（2026-11-05）

用户决定：**画布用全局文档的 256 × 256**，不再用 384。人物大小沿用上一轮：绋 192 px、泠 184 px。

### 7.1 最终规则

| 项 | 绋 | 泠 |
|---|---|---|
| 画布 | 256 × 256 | 256 × 256 |
| 人物本体高 | 192 px（含发髻） | 184 px（含头发） |
| 脚底基线 | y = 245（底部留 11 px） | y = 245 |
| 水平锚点 | x = 132（与 Shaia 276 帧一致） | x = 132 |
| 背景 | 透明 RGBA | 透明 RGBA |

武器允许伸出人物本体框，但必须完整落在 256 画布内。实测内容框：绋最大 117 × 198，泠 67 × 185，底边最高到 y=251，未出画布。

### 7.2 最终文件

| 角色 | 视图 | 文件 |
|---|---|---|
| 绋 | 侧面 | `art_source/concept/final/ch01_fei_concept_side_256.png` |
| 绋 | 正面 | `art_source/concept/final/ch01_fei_concept_front_256.png` |
| 绋 | 背面 | `art_source/concept/final/ch01_fei_concept_back_256.png` |
| 泠 | 侧面 | `art_source/concept/final/ch02_ling_concept_side_256.png` |
| 泠 | 正面 | `art_source/concept/final/ch02_ling_concept_front_256.png` |
| 泠 | 背面 | `art_source/concept/final/ch02_ling_concept_back_256.png` |

对照表：

- 绋：`art_source/concept/final/review/turnaround_fei_256_clean.png`
- 泠：`art_source/concept/final/review/turnaround_ling_256_clean.png`
- 同基线身高对比：`art_source/concept/final/review/height_compare_256_clean.png`
- 两人六视图总览：`art_source/concept/final/review/concept_sheet_256_clean.png`
- 落点参数：`art_source/concept/port_256_manifest.csv`

### 7.3 说明

- §6 的 384 × 384 版本已随清理删除，只保留规格记录；最终以 §7 / §8 的 256 定稿为准。
- 384 与 256 的差别只在画布和落点，人物本体缩放一致，都是 LANCZOS 从概念图降采样。
- 正式像素帧仍需按 2 px 块重画；这一版是尺寸、基线和锚点对齐稿。

### 7.4 2px 块化试稿

- 试稿文件已在 2026-11-07 清理中删除，方法留档（256→128→24 色→2× NEAREST）。
- 方法：256 → 128（LANCZOS）→ 24 色量化 → 2× NEAREST，得到 2 px 块。
- 结论：甲片、红腰带、巨剑和围巾的色块成立；但脸部和眼睛被压糊，泠的脸甚至糊成一块。只能作方向验证，不能当正式帧。正式 256 像素帧需要保留头部细节，或按 2 px 块手绘。

---

## 8. 256 × 256 · 32 色清理稿（2026-11-06）

在 §7 的 256 落点稿基础上做颜色清理，不改尺寸、不改基线、不降分辨率。

### 8.1 方法

- 对不透明区域做 32 色 MEDIANCUT 量化，`dither=NONE`。
- 保留原 alpha 通道，不做 2 px 块化（块化会压糊脸，见 §7.4）。
- 这一步只减少色阶、压掉重采样噪点；不是最终 2 px 手绘。

### 8.2 文件

| 角色 | 视图 | 清理稿 |
|---|---|---|
| 绋 | 侧面 | `art_source/concept/final/ch01_fei_concept_side_256.png` |
| 绋 | 正面 | `art_source/concept/final/ch01_fei_concept_front_256.png` |
| 绋 | 背面 | `art_source/concept/final/ch01_fei_concept_back_256.png` |
| 泠 | 侧面 | `art_source/concept/final/ch02_ling_concept_side_256.png` |
| 泠 | 正面 | `art_source/concept/final/ch02_ling_concept_front_256.png` |
| 泠 | 背面 | `art_source/concept/final/ch02_ling_concept_back_256.png` |

对照表：

- 绋：`art_source/concept/final/review/turnaround_fei_256_clean.png`
- 泠：`art_source/concept/final/review/turnaround_ling_256_clean.png`
- 两人六视图：`art_source/concept/final/review/concept_sheet_256_clean.png`

### 8.3 结果与限制

- 脸部、眼睛、嘴保留下来，没有像 2 px 块化那样糊掉。
- 绋的头发和红布比原图更接近设定色板；泠的围巾略偏亮，正式帧要压回 `#3F7FA3`，青色只留围巾端点和眼睛。
- 仍然是 256 分辨率下的连续像素，不是严格 2 px 块；正式帧还需按 2 px 块手绘、清理零星像素，并补 1 px 外描边。

---

## 9. 2px 关键帧试作（2026-11-09）

工具：`tools/build_2px_keyframe.py`。输入 `final/ch01_fei_concept_side_256.png` / `ch02_ling_concept_side_256.png`，先按 32 色量化并把 alpha 二值化，身体与武器 2×2 众数降采样，头部矩形保留 1px 细节，最后把脚底最低像素对齐回原图。

> 2026-11-09 修正：初版关键帧保留了 LANCZOS 缩放产生的 237 级半透明 alpha，游戏内边缘发糊；现改为 alpha 阈值 128 二值化，边缘不再半透明。

| 文件 | 尺度 | 用途 |
|---|---|---|
| `art_source/concept/final/keyframes/ch01_fei_idle_side_256.png` | 人物总高约 196 px | 绋 2px 全尺寸细节参考 |
| `art_source/concept/final/keyframes/ch01_fei_idle_ingame_256.png` | 人物总高约 130 px | 绋游戏内尺度候选 |
| `art_source/concept/final/keyframes/ch02_ling_idle_side_256.png` | 人物总高约 185 px | 泠 2px 全尺寸细节参考 |
| `art_source/concept/final/keyframes/ch02_ling_idle_ingame_256.png` | 人物总高约 121 px | 泠游戏内尺度候选 |
| `art_source/concept/final/review/idle_keyframe_compare_256.png` | — | 绋：概念 / 全尺寸 / 游戏内 / Shaia 对照 |
| `art_source/concept/final/review/idle_keyframes_fei_ling_256.png` | — | 绋 / 泠双人关键帧对照 |

关键结论：

- **概念图人体 192 / 184 px 是细节稿尺度，不是游戏内 1:1**。M0 主角占位内容高约 122 px，碰撞盒 56 × 88、视觉尺寸 96 × 128；游戏内关键帧按总高 128 / 120 px 生成后约 130 / 121 px，与占位尺度接近。
- 全尺寸 196 / 185 px 版本只保留作细节参考；直接进游戏会比 Shaia 高约 60%。
- 自动 2px 仍只作关键帧候选，边界、零星像素和动作帧需要手绘清理；本轮未替换游戏内占位。

---

## 10. ComfyUI 环境探测（2026-11-09）

- 地址：`127.0.0.1:8188`，ComfyUI 0.43.1，队列空闲。
- 可用模型：
  - checkpoint：`waiIllustriousSDXL_v170.safetensors`；
  - diffusion：`anima-base-v1.0.safetensors`、`krea2_turbo_nvfp4.safetensors`、`moss_image_sft_int8_convrot.safetensors`；
  - LoRA：`moss_image/MOSS-Image-SFT-8steps-DMD_latest.safetensors`；
  - 文本编码器：`qwen3.5_9b_int8_convrot`、`qwen3vl_4b_fp8_scaled`、`qwen_3_06b_base`；
  - VAE：`flux2-vae.safetensors`、`qwen_image_vae.safetensors`。
- 缺失：
  - `qwen_image_2.1_int8_convrot.safetensors`：旧 Qwen-Image 2.1 生成流程无法复现；
  - `moss_image_edit_lora_rank_64_bf16.safetensors`：MOSS-Image-Edit 模板所需的编辑 LoRA 未安装。
- 试跑结果：
  - MOSS-Image-SFT + 8-step DMD，256 × 256 文生图，约 14 s 成功；
  - MOSS-Image-Edit（无 edit LoRA）256 × 256，约 4–10 s 成功，但脸型 / 发型会漂移，只能当姿势与构图草稿，不能直接当绋 / 泠正式帧。
- 结论：要生成「同角色不同姿势」的可用关键帧，需要补 `moss_image_edit_lora_rank_64_bf16.safetensors` 或恢复 Qwen-Image 2.1 UNET。

---

## 11. MOSS 原生像素关键帧候选（2026-11-09）

概念图降采样的自动 2px 在游戏内偏糊；改用 MOSS-Image 直接生成原生像素风单帧，再按游戏尺度处理。

### 11.1 生成参数

| 项 | 值 |
|---|---|
| 模型 | `moss_image_sft_int8_convrot.safetensors` + `MOSS-Image-SFT-8steps-DMD_latest`（强度 0.7） |
| CLIP / VAE | `qwen3.5_9b_int8_convrot`（type=`moss_image`）/ `flux2-vae.safetensors` |
| 采样 | 8 steps、CFG 1、euler、sgm_uniform、shift 5 |
| 尺寸 / 种子 | 256 × 256，seed 20261109，batch 8 |
| 选中 raw | 绋 `abyss_fei_v2_00004_.png`；泠 `abyss_ling_v1_00004_.png` |

绋提示词要点：单角色、全身、女性骑士、深赤褐高盘发髻、深钢甲白边、红腰带、巨剑低垂、纯侧视朝右、平坦深灰底、2px 块、1px 描边。负向排除多角色/角色表/Q 版/3D/盾/披风/剑横在身前等。

泠提示词要点：单角色、全身、短发女盗、齐耳蓝黑发、深蓝皮甲、白手套、冷蓝短围巾两条短尾、腰后双短剑、纯侧视朝右、2px 块、1px 描边。负向排除巨剑/盾/披风/长发等。

### 11.2 处理与产出

工具：`tools/build_moss_sprite.py`。边界抠底 → 最大连通域 → 按目标总高缩放并压 2px 块 → 32 色量化 + alpha 二值化 → 脚底最低像素对齐 y=245、腿部质心对齐 x=132。绋额外沿剑刃最大亮色连通域画 1px 红血槽。

| 角色 | 文件 | 目标总高 | 说明 |
|---|---|---|---|
| 绋 | `art_source/concept/final/keyframes/ch01_fei_idle_moss_256.png` | 128 px | 原生像素候选，32 色，带红血槽 |
| 泠 | `art_source/concept/final/keyframes/ch02_ling_idle_moss_256.png` | 120 px | 原生像素候选，30 色 |

对照表：`art_source/concept/final/review/idle_keyframes_auto_vs_moss.png`（自动 2px / MOSS / Shaia）。

### 11.3 限制

- MOSS 生成的是「相近造型」，脸型和剑的细节不等于概念定稿；可作游戏内清晰占位/关键帧候选，不能直接当最终手绘帧。
- 绋的剑由模型生成银刃，已补红血槽；与设定「黑刃红芯」仍有差异，正式帧需按概念图重画。
- 同 seed 换姿势（run 试跑 4 张）会出现发色 / 发型 / 甲色漂移，无法做同一套连贯动画；要做全套动作关键帧，仍需 MOSS edit LoRA 或手绘。
- 本轮未替换游戏内 Shaia 占位，等评审后再接 manifest。

---

## 12. 五官精修 + 直接缩小（2026-11-10）

MOSS 的 2px 块单格偏大；改为先精修 256 概念图的五官，再直接缩到游戏尺度（不做 2px 块化）。

### 12.1 精修内容

只改 `ch01_fei_concept_side_256.png` 的头部像素，生成 `ch01_fei_concept_side_refined_256.png`：

| 部位 | 坐标（256 画布） | 颜色 | 说明 |
|---|---|---|---|
| 眉 | y=70，x=140–144 | `#58201A` | 与眼睛留 2px 皮肤间隔 |
| 眼 | y=73–74，x=141–144 | `#1E1414` | 窄杏仁形；`x=143,y=73` 加 `#EBE1D7` 高光 |
| 鼻影 | x=146，y=79–81 | `#AC7A60` | 右侧 1px 竖影 |
| 嘴 | y=84，x=140–143 | `#78463C` | 1px 线；`y=85` 加下唇浅色 |
| 颊影 | x=137，y=78–84 | `#C49272` | 脸颊/下颌 1px 暗部 |

泠侧面对应修改 `ch02_ling_concept_side_256.png` → `ch02_ling_concept_side_refined_256.png`：

| 部位 | 坐标（256 画布） | 颜色 | 说明 |
|---|---|---|---|
| 刘海暗边 | y=75，x=136–142 | `#0A0E18` | 压暗刘海与皮肤交界 |
| 眉 | y=76，x=139–142 | `#1E2432` | 藏在高光下 |
| 眼 | y=77–79，x=139–142 | `#161C2A` | 深蓝轮廓；`x=140,y=78` 蓝虹膜、`x=141,y=77` 白高光 |
| 鼻影 / 鼻翼 | x=143，y=81–84；`x=142,y=84` | `#BE9174` / `#785046` | 侧脸鼻梁与鼻翼 |
| 嘴 | y=86，x=139–142 | `#805248` | 1px；`y=87` 下唇浅色 |
| 颊影 | x=136，y=80–87 | `#C4987A` | 侧脸暗部 |

正面：

- 绋 `ch01_fei_concept_front_256.png` → `ch01_fei_concept_front_refined_256.png`：加左右眉（y=73）、两眼（y=75–76，红虹膜 + 白高光）、鼻影（x=139,y=80–82）、嘴（y=85–86）与颊影。
- 泠 `ch02_ling_concept_front_256.png` → `ch02_ling_concept_front_refined_256.png`：刘海下加暗边（y=75）、眉（y=76）、一只可见眼（y=78–79，蓝虹膜 + 白高光）、鼻影（x=137,y=82–84）、嘴（y=86–87）与颊影。
- 正面对照表：`art_source/concept/final/review/refined_face_compare_front.png`。

### 12.2 直接缩小

工具：`tools/build_direct_keyframe.py`。整张 256 概念图按脚底/锚点缩到人物总高 128 px，不压 2px 块；alpha 阈值 128 二值化，32 色量化。

| 输出 | 文件 | 说明 |
|---|---|---|
| 绋精修概念 | `art_source/concept/final/ch01_fei_concept_side_refined_256.png` | 五官精修后的 256 立绘 |
| 绋游戏内候选 | `art_source/concept/final/keyframes/ch01_fei_idle_direct_256.png` | nearest 直接缩小，1px 像素 |
| 绋 rim 版 | `art_source/concept/final/keyframes/ch01_fei_idle_direct_rim_256.png` | 方向性 rim（上/左浅、下/右深），暗背景可读性 |
| 泠精修概念 | `art_source/concept/final/ch02_ling_concept_side_refined_256.png` | 五官精修后的 256 立绘 |
| 泠游戏内候选 | `art_source/concept/final/keyframes/ch02_ling_idle_direct_256.png` | nearest 直接缩小，1px 像素 |
| 泠 rim 版 | `art_source/concept/final/keyframes/ch02_ling_idle_direct_rim_256.png` | 方向性 rim，暗背景可读性 |

重采样对比：`nearest` 最保五官（眼/眉/嘴仍可读）；`lanczos` 更软，脸会糊；`box` 居中。对照表：`refined_face_compare.png` / `refined_face_compare_ling.png`、`direct_vs_moss.png` / `direct_vs_moss_ling.png`。1:1 房间对照：`in_game_scale_compare.png`（direct 与 rim 版并排）。

### 12.3 结论与限制

- 直接缩小保留 1px 像素，单格比 MOSS 2px 小；五官比原版直接缩小清楚。
- 暗背景下深色盔甲容易和背景糊在一起；`--rim` 的方向性 1px 轮廓在 1:1 下可读性明显更好，但会多一圈浅色边。
- 256 画布上脸只有约 9–14 px 宽，五官仍只能做到 1–2 px；要更精细需在更高分辨率立绘上精修后再缩小，或手绘正式帧。
- 绋 / 泠侧、正面已精修；背面无五官；未替换游戏内占位。

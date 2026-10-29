# AI 辅助改造流程 v1

| 项 | 内容 |
|---|---|
| 日期 | 2026-10-28 |
| 适用 | 绋、泠的服装/武器/配色改造；后续同尺度敌人补件 |
| 底图 | `art_source/derived/shaia_192x192/`（1:1、Shaia 像素尺度、192 × 192） |
| 原则 | AI 只做「局部重绘与变体」，骨架、姿势、轴心、帧序必须保持；人工清理后才能登记 |

> 本流程不指定具体商业模型。无论用哪个工具，都必须按规范 §7.3 记录模型版本、提示词、种子、生成日期与后处理步骤。

---

## 1. 工作流

```
裁切对齐（已完成）
  → 选关键帧（idle / run / light_1 / hurt / block）
  → 手工遮罩（服装、武器、头发）
  → 图生图 / 局部重绘（固定参考图 + 固定种子）
  → 人工修形（手、武器握持、轮廓、对称）
  → 降采样回 192、2×2 颗粒检查、调色板锁定
  → 与相邻帧比对（抖动、亮度、脚底基线）
  → 登记 → 导入 Godot → SpriteFrames
```

**不要一次性生成全套。** 先做 5 张关键帧定风格，确认后再批量；否则 120 帧会全部返工。

---

## 2. 输入准备

1. 从 `shaia_192x192` 复制目标帧到工作目录，**不要覆盖原图**。
2. 放大到 **384 × 384（2× 最近邻）** 再交给模型，避免模型把 1–2 px 的细节抹平或糊边。
3. 遮罩范围：
   - 服装：躯干、腿部、肩甲、披风；
   - 武器：剑身、盾牌、手部握持区；
   - 头发/肤色：仅在需要改标志色时遮罩。
4. 保留未遮罩的脸、姿势、脚底、阴影，作为模型的对齐锚点。

---

## 3. 提示词模板

### 3.1 绋（大剑 + 重甲）

**正向**

```
pixel art game sprite, full-body female warrior, side view facing right,
keep the exact same pose, body proportions and silhouette,
replace the bikini armor with dark fantasy blackened steel plate armor,
tattered deep-crimson cloak, leather straps, worn metal highlights,
same hand position, replace the thin sword and round shield with one massive two-handed greatsword,
2x2 pixel block grid, crisp 1-pixel outlines, limited palette:
deep crimson, charcoal black, cold steel grey, warm skin tone,
transparent background, clean pixel edges, no anti-aliasing
```

**负向**

```
chibi, 3D render, smooth gradient, anti-aliasing, blurry, extra limbs,
changed pose, different camera angle, different character, text, watermark,
background scenery, photorealistic, high-detail noise, anime face change
```

### 3.2 泠（双短剑 + 轻甲）

**正向**

```
pixel art game sprite, slim female rogue, side view facing right,
keep the exact same pose, body proportions and silhouette,
replace the outfit with dark leather armor, short shoulder cape, cloth wraps,
two short swords, one in each hand, cold blue accents,
2x2 pixel block grid, crisp outlines, limited palette:
cold blue, charcoal, dark leather brown, pale skin,
transparent background, clean pixel edges
```

**负向** 同绋，另外加 `greatsword, shield, bulky armor`。

### 3.3 只改武器时

```
keep the body, armor and pose unchanged, only replace the weapon:
[绋] one massive two-handed greatsword, blade pointing along the original sword direction
[泠] two short swords, matching the original hand positions
do not move the hands, do not change the arm silhouette
```

---

## 4. 一致性与参数

| 项 | 要求 |
|---|---|
| 参考图 | 同一角色的第一张通过帧作为后续所有帧的 reference |
| 种子 | 同一动作组固定种子；换动作时才换 |
| 重绘强度 | 只改遮罩区；未遮罩区保持 100% 原像素 |
| 分辨率 | 384 × 384 生成 → 0.5 最近邻回到 192 |
| 调色板 | 固定 24–32 色；绋红/泠蓝为高光色，不新增高饱和大色块 |
| 描边 | 统一 1 px 深色描边（在 192 画布上） |
| 光源 | 默认左上；金属高光方向不得逐帧漂移 |
| 颗粒 | 回到 192 后检查内容区 2×2 同色块比例；Shaia 基线中位数 0.339（0.264–0.594），低于 0.26 视为细节过碎，退回重做。不要追求 90%+，那会把 1 px 描边抹掉 |

---

## 5. 人工清理清单（每帧）

- [ ] 手指数量、握持位置正确；大剑/双短剑没有穿手。
- [ ] 轮廓与相邻帧连续，没有突然变胖/变瘦。
- [ ] 脚底仍在 y = 181（192 画布），没有上下漂移。
- [ ] 没有 AI 伪影：多余线条、模糊边、渐变、半透明脏点。
- [ ] 像素尺度与参考帧一致：2 px 块为主、描边/高光保留 1 px 细节；没有大面积的 1 px 噪点。
- [ ] 调色板与角色主色一致；没有偏色。
- [ ] 层：角色帧不烘入受击白闪、元素光、残影。

---

## 6. 登记字段（每件素材）

沿用规范 §7.4，AI 素材必须额外写：

| 字段 | 示例 |
|---|---|
| `source_type` | AI |
| `ai_params` | 工具/模型 + 版本；提示词摘要；种子；重绘强度；参考图 |
| `modifications` | 服装替换、大剑替换、调色、2×2 颗粒修复、脚底对齐 |
| `reviewer` | 人工审核人 |
| `status` | 待审 / 通过 / 弃用 |

---

## 7. 分工

- **AI 工具侧**：生成遮罩区变体、按动作组批量出图。
- **人工侧**：遮罩、修手、修武器、轮廓与调色、逐帧比对。
- **我这边**：生成每帧提示词与遮罩清单；写脚本检查尺寸、脚底基线、2×2 颗粒比例、调色板偏差；把通过的帧组装成 `SpriteFrames` 草案。

> 当前环境没有本地图像生成服务（ComfyUI 未运行），所以生成这一步需要主人在本机或外部工具完成；我可以把提示词、遮罩清单和检查脚本准备好。

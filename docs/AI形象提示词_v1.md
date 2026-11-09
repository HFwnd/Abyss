# 主角 AI 形象提示词 v1（文生图）

| 项 | 内容 |
|---|---|
| 日期 | 2026-11-02 |
| 用途 | **文生图定形象**，再按 §1.6 / §6 做图生图精修；不做逐帧改造 |
| 依据 | `docs/主角形象设定_v1.md`（简化版） |
| 修订 | 2026-11-03：绋发型锁定为高盘发髻 + 长侧刘海；绋不加左肩大肩甲；泠围巾改为短款两条；补角色专属负向；绋立绘基线采用 concept_fei_v01 并补精修提示词；新增正视图/武器基线提示词（§6）。2026-11-04：动画画布统一 192 × 192；外观基线改为新生成正视图 `front_fei_v01` / `front_ling_v01`。2026-11-09：外观基线改为 `art_source/concept/final/` 的 256 概念定稿，本文件 §1–§6 的旧输入图路径转为历史记录 |
| 输出 | 概念立绘、正视图、三视图、像素全身像、武器图各一组；通过后再进入逐帧改造 |

> 这一版只回答「长什么样」。等形象定稿，才把同一套外观写进逐帧改造提示词。

---

## 0. 共用风格后缀

每条正向提示词末尾都加上（视角、姿态、背景由各条单独指定）：

```
dark fantasy pixel art, full body,
clean 1px dark outline, 2px shading blocks, limited palette,
no text, no watermark, no extra props
```

> 三视图用横向画布，像素像用透明背景；不要把 `side view`、`neutral standing pose`、`dark grey background` 写进共用后缀。

共用负向：

```
chibi, super-deformed, 3D render, realistic, photorealistic, smooth gradient,
anti-aliasing, blurry, painterly, anime moe, extra limbs, floating weapons,
tail, animal tail, furry tail, extra tail, tail fin,
cape, oversized pauldrons, long trailing scarf, asymmetric oversized armor,
changed pose, multiple characters, text, watermark, logo, background scenery,
high-detail noise, glowing VFX, motion blur
```

> 两人均为人类：不画尾巴、兽耳、角、翅膀。负向里已固定 `tail / animal tail / tail fin`。

---

## 1. 绋（Fei）

> 外观基线：`art_source/concept/front_fei_v01.png`（2026-11-04 起）；`concept_fei_v01.png` 当前不在仓库，如需立绘另行补出。精修时以正视图为参考，保持高盘发髻、黑钢甲白高光、红色前摆、巨剑红核；胸前徽记正视图未出现，1.2/1.3 默认不画，若要保留按 1.3 前的说明加回。不要重新设计。

### 1.1 形象锚点（生成时逐条核对）

- 高个、宽肩；肩宽约身高的 38%
- 深赤褐长发，后上方高盘发髻；侧分长刘海，两缕鬓发垂到下颌至颈侧；额侧一缕散落发丝。不做马尾、不做披散长发
- 黑钢胸甲 + 腿甲，白色高光边，整块大色块，无花纹；双肩紧凑护肩，左侧不做大肩甲
- 红色上臂布；白色高领
- 胸前无十字徽记（已决定去掉）
- 红色前摆从腰间垂到小腿中段
- 红色前摆是主要记忆点；不加大披风
- 盔甲轮廓参考《守望先锋》「斩仇」；参考只用于人工核对，不写进提示词
- 一把宽刃巨剑，黑刃红芯，红色圆形护手宝石，护手两端红菱形
- 面部只画眼睛和嘴，深红瞳，无疤痕、无纹身
- 人类体型，不画尾巴、兽耳、角或翅膀
- 色板：`#141014` / `#1A1A1E` / `#2A2A32` / `#555B66` / `#D9DDE3` / `#A8323A` / `#7A2E28` / `#E3B48C`

### 1.2 概念立绘（2:3）

```
full-body character concept, mature female greatsword knight, tall and broad-shouldered,
long dark auburn hair tied in a high bun, side-swept long bangs,
two face-framing locks reaching the jaw and neck, one loose strand at the temple,
calm confident red eyes, plain facial features,
blackened steel cuirass and leg armor with white edge highlights and large flat color blocks,
compact shoulder line, no oversized shoulder pauldrons, red cloth upper sleeves, white high collar,
long crimson front tabard hanging from the waist to the shins,
massive wide-bladed two-handed greatsword with a red core and a red gem in the guard,
standing upright with the greatsword planted vertically, tip on the ground, one hand on the pommel,
dark fantasy pixel art, full body, side view facing right, neutral standing pose,
clean 1px dark outline, 2px shading blocks,
limited palette: black #1A1A1E, steel #555B66, white highlight #D9DDE3, crimson #A8323A,
skin #E3B48C, hair #7A2E28, outline #141014,
flat dark grey background, no text, no watermark, no extra props
```

> 胸前不画十字徽记（已决定去掉）；精修旧图时用负向 `chest emblem, white cross emblem` 抹掉。

### 1.3 三视图（正面 / 侧面 / 背面）

```
character turnaround sheet, same mature female greatsword knight,
front view, side view, back view, three full-body figures in a row,
long dark auburn hair in a high bun, side-swept long bangs, two face-framing locks,
red eyes,
blackened steel cuirass and leg armor with white edge highlights,
compact shoulder line, no oversized pauldrons, red cloth upper sleeves, white high collar,
long crimson front tabard, massive wide-bladed greatsword with red core and red gem,
identical proportions and colors in all three views,
dark fantasy pixel art, clean 1px outline, 2px shading blocks,
limited palette: black, steel grey, white highlight, crimson, warm skin, dark auburn hair,
flat light grey background, no text, no labels
```

### 1.4 像素全身像（1:1 方图）

```
single full-body pixel art sprite, mature female greatsword knight,
tall broad silhouette, long dark auburn hair in a high bun,
side-swept long bangs, two face-framing locks, red eyes,
blackened steel armor with white edge highlights,
compact shoulder line, no oversized pauldrons, red cloth upper sleeves, white high collar,
short crimson front tabard to the knees,
oversized wide-bladed greatsword with red core and red gem,
side view facing right, standing idle pose, feet visible,
192x192 game sprite proportions, 1px outline, 2px shading,
limited palette, transparent background, no shadow, no text
```

> 1.4 是像素帧版：不画胸前徽记，前摆收到膝盖；立绘/三视图也不画徽记。

### 1.5 绋专属负向

```
loose long hair, hair down, twin tails, ponytail, large left shoulder pauldron,
oversized shoulder armor, asymmetric bulky pauldron, cape, scarf, bare midriff,
bikini armor, round shield, thin sword, tail, animal tail, furry tail, extra tail,
tail fin
```

> 生成时用「共用负向 + 绋专属负向」。参考作品只用于人工核对，不写进提示词。

### 1.6 立绘精修（图生图）

输入：`art_source/concept/concept_fei_v01.png`，重绘强度 0.35–0.55；用图生图或局部重绘，不要文生图重掷。

**正向**

```
refine the existing character concept, keep the exact same character design, pose and proportions,
same high bun hairstyle with side-swept bangs and face-framing locks,
same blackened steel armor with white edge highlights,
same long crimson front tabard, same massive greatsword with red core and red gem,
clean up hands and sword grip, crisp flat edges, limited palette,
transparent background, full body, no border, no frame
```

**负向（共用 + 绋专属 + 以下追加）**

```
redesign, changed hairstyle, changed armor, chest emblem, white cross emblem,
missing red tabard, decorative frame, border, background scenery,
extra tail, animal tail, large left pauldron, cape, long trailing scarf
```

> 当前文件已去装饰边框；精修优先项为去灰底/真透明、修手、压左肩、统一前摆长度，不改角色设计。输入图有胸前徽记时，用负向 `chest emblem, white cross emblem` 抹掉。

---

## 2. 泠（Ling）

> 正视图基线：`art_source/concept/front_ling_v01.png`；武器基线：`art_source/concept/weapon_ling_v01.png`。精修时保持短外套、蓝围巾；双剑按定稿改到腰后交叉，不要改回长袍。

### 2.1 形象锚点

- 比绋矮半头、窄肩；肩宽约身高的 30%
- 齐肩蓝黑短发，发尾略碎，右侧一缕略长；蓝色发带；不做马尾、不做披散长发
- 黑色双排扣短外套（银扣、腰带）+ 灰黑百褶短裙 + 过膝长靴；白色手套；无大护肩
- 冷蓝短围巾，绕颈一圈，两条短尾垂到胸前（参考《蔚蓝档案》砂狼白子；参考只用于人工核对，不写进提示词）
- 一长一短两把直刃短剑，黑刃蓝边、蓝色护手，腰后交叉
- 面部只画眼睛和嘴，蓝眼，无印记、无纹身
- 色板：`#0B0F16` / `#0E131C` / `#1E2A3C` / `#3F7FA3` / `#79D0E6` / `#22303F` / `#EAC2A4`

### 2.2 概念立绘（2:3）

```
full-body character concept, young female dual-blade rogue, short and slim,
narrow shoulders, shoulder-length navy-black hair with one slightly longer side lock,
blue headband, calm tense blue eyes, plain facial features,
black double-breasted short coat with silver buttons and a belt,
grey pleated short skirt, thigh-high black boots, white gloves, no large pauldrons,
short cold-blue scarf wrapped once around the neck, two short hanging ends on the chest,
two short swords, one long one short, black straight blades with cold-blue edges and blue guards,
crossed at the lower back,
light agile stance, dark fantasy pixel art, full body, side view facing right,
neutral standing pose, clean 1px dark outline, 2px shading blocks,
limited palette: black #0B0F16, navy #1E2A3C, cold blue #3F7FA3, cyan accent #79D0E6,
pale skin #EAC2A4, hair #22303F, outline #0E131C,
flat dark grey background, no text, no watermark, no extra props
```

### 2.3 三视图

```
character turnaround sheet, same young female dual-blade rogue,
front view, side view, back view, three full-body figures in a row,
shoulder-length navy-black hair, blue headband, blue eyes,
black double-breasted short coat with silver buttons and a belt,
grey pleated short skirt, thigh-high black boots, white gloves, no large pauldrons,
short cold-blue scarf wrapped once around the neck, two short hanging ends on the chest,
two short swords, one long one short, black straight blades with cold-blue edges, crossed at the lower back,
identical proportions and colors in all three views,
dark fantasy pixel art, clean 1px outline, 2px shading blocks,
limited palette: black, navy, cold blue, cyan accent, pale skin,
flat light grey background, no text, no labels
```

### 2.4 像素全身像（1:1 方图）

```
single full-body pixel art sprite, young female dual-blade rogue,
slim short silhouette, shoulder-length navy-black hair, blue headband,
black double-breasted short coat with silver buttons, grey pleated skirt,
thigh-high black boots, white gloves, no large pauldrons,
short cold-blue scarf wrapped once around the neck, two short hanging ends on the chest,
two short swords one long one short, black straight blades with cold-blue edges, crossed at the lower back,
side view facing right, standing idle pose, feet visible,
192x192 game sprite proportions, 1px outline, 2px shading,
limited palette, transparent background, no shadow, no text
```

### 2.5 泠专属负向

```
long scarf, trailing scarf, scarf tails reaching the waist, large pauldron,
bulky shoulder armor, cape, greatsword, shield, single blade, bare midriff,
waist-length hair, long coat, floor-length coat, thigh-mounted swords,
leather armor, trousers, curved blades
```

> 生成时用「共用负向 + 泠专属负向」。参考作品只用于人工核对，不写进提示词。

---

## 3. 参数建议

| 项 | 建议 |
|---|---|
| 立绘 | 1024 × 1536 或 896 × 1344，2:3；单角色，全身入画；也可用 1024 × 1024 对齐现有基线 |
| 三视图 | 1536 × 1024 或 1792 × 1024，横向；三个全身像横排 |
| 像素全身像 | 768 × 768 或 512 × 512；生成后最近邻降到 192 × 192 检查 |
| 背景 | 立绘深灰；三视图浅灰；像素图透明（若模型不支持透明，用纯品红再抠） |
| 种子 | 每个角色固定一个种子做迭代；换动作/服装分支时再换 |
| 模型 | 选像素风 LoRA 或支持 pixel art 的模型；不要用写实模型硬转 |
| 批次 | 每个提示词先出 4 张，选 1 张定稿，再出三视图 |
| 负向组合 | 共用负向 + 角色专属负向；参考作品名称不写进提示词 |

---

## 4. 定稿检查

- [ ] 绋：高盘发髻、宽肩、红色前摆、巨剑，四个锚点全在。
- [ ] 绋：红色前摆、上臂红布、巨剑红芯三处红色关系清楚；胸前徽记按定稿决定去留。
- [ ] 绋：左肩没有大肩甲，肩线左右基本对称。
- [ ] 绋：白色高领、红色上臂布没有漏画。
- [ ] 绋的发髻在 192 比例下仍能读出，鬓发没有糊成一片。
- [ ] 泠：齐肩蓝黑发、窄肩、蓝围巾、双短剑，四个锚点全在。
- [ ] 泠：黑双排扣短外套、灰百褶裙、过膝靴、白手套、蓝发带齐全。
- [ ] 泠：围巾是短款两条，尾端不过胸口中线。
- [ ] 两人并排时，剪影和主色能一眼区分。
- [ ] 没有多余装饰、花纹、疤痕、纹身、发光特效。
- [ ] 像素图降到 192 后，眼睛仍有 2–3 px，嘴 1 px。
- [ ] 色板没有明显偏离上面的十六进制值。

---

## 5. 产出命名

```
art_source/concept/concept_fei_v01.png
art_source/concept/concept_ling_v01.png
art_source/concept/front_fei_v01.png
art_source/concept/front_ling_v01.png
art_source/concept/weapon_fei_v01.png
art_source/concept/weapon_ling_v01.png
art_source/concept/turnaround_fei_v01.png
art_source/concept/turnaround_ling_v01.png
art_source/concept/sprite_fei_v01.png
art_source/concept/sprite_ling_v01.png
```

每一版保留，不覆盖；定稿版本号写入 `美术资源登记表.csv`。

> 2026-11-04 起 `front_fei_v01.png` / `front_ling_v01.png` 为当前外观基线；`concept_fei_v01.png` 暂缺，立绘需要时按本文件重新生成。

---

## 6. 正视图与武器基线的精修提示词

四张基线图在 `art_source/concept/`。全部用图生图/局部重绘，重绘强度 0.35–0.55，不要文生图重掷；背景统一去灰底，输出透明 PNG。

### 6.1 绋正视图

输入：`front_fei_v01.png`

**正向**

```
refine the existing front-view character concept, keep the exact same design and proportions,
high bun hairstyle with side-swept bangs and face-framing locks, red eyes,
blackened steel armor with white edge highlights, white high collar,
compact shoulder pauldrons, red cloth upper sleeves, long crimson front tabard,
clean up armor edges and hands, crisp flat colors, transparent background,
full body, front view, no border, no frame
```

**负向（共用 + 绋专属 + 追加）**

```
redesign, changed hairstyle, changed armor, chest emblem, white cross emblem,
missing red tabard, extra tail, animal tail, large left pauldron, cape, long trailing scarf,
background, frame, border, text, watermark
```

> 胸前十字徽记已决定去掉；输入图若有，负向加 `chest emblem, white cross emblem`。

### 6.2 泠正视图

输入：`front_ling_v01.png`

**正向**

```
refine the existing front-view character concept, keep the exact same design and proportions,
shoulder-length navy-black hair with blue headband, blue eyes,
black double-breasted short coat with silver buttons and a belt,
grey pleated short skirt, thigh-high black boots, white gloves, no large pauldrons,
short cold-blue scarf wrapped once around the neck, two short hanging ends on the chest,
two straight short swords crossed at the lower back,
clean up coat buttons and hands, crisp flat colors, transparent background,
full body, front view, no border, no frame
```

**负向（共用 + 泠专属 + 追加）**

```
redesign, changed hairstyle, waist-length hair, long coat, floor-length coat,
large pauldron, bulky shoulder armor, cape, greatsword, shield, single blade,
thigh-mounted swords, curved blades, extra tail, animal tail,
background, frame, border, text, watermark
```

> 围巾两条短尾在正视图不明显，精修时补出；双剑已定腰后交叉，精修时把大腿剑挂移到腰后并拉直刃线。

### 6.3 绋武器

输入：`weapon_fei_v01.png`

**正向**

```
refine the existing greatsword concept, keep the exact same design and proportions,
black blade with red core, red circular guard gem, red diamond accents, black grip,
clean up guard and grip symmetry, crisp flat edges, transparent background,
single weapon only, no character, no border, no frame
```

**负向**

```
redesign, changed blade shape, thin sword, round shield, extra weapons,
character, hands, background, frame, border, text, watermark
```

> 目标剑长 108 px；保持红芯与护手红宝石。

### 6.4 泠武器

输入：`weapon_ling_v01.png`

**正向**

```
refine the existing dual short sword concept, keep the exact same design and proportions,
two short swords, one long one short, black straight blades with cold-blue edges and blue guards,
black grips, clean up blade curvature and guard symmetry, crisp flat edges,
transparent background, two weapons only, no character, no border, no frame
```

**负向**

```
redesign, greatsword, shield, single sword, extra weapons, curved blade, character, hands,
background, frame, border, text, watermark
```

> 目标 58 / 50 px；双直刃定稿，按 `weapon_ling_v01.png` 的蓝边与护手；精修时把刃线拉直。

### 6.5 共同注意

- 四张图当前 alpha 246–255，去灰底后必须输出真透明 PNG。
- 不要用文生图重掷；以现有图为参考做局部重绘。
- 每张图记录模型、提示词、种子、重绘强度与人工修改。

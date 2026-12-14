# 全量重跑批（2026-12-11，开工声明 0eddeecb）：B+ 链 = B 链（768 整数 4x + 调色板锁定 + 描边隔离）
#   + rev2 前置①边缘带去亮色（8440fc6f）②主板微调 em01 #2D393D→#2B2B33
#   + 修改单 34d58192 底部贴地色块清除（ground_blob_strip）
# EM04 先行：仅出 em04_iron_guard 全套帧到 _review，现役 assets 只读。
# 用法: python monster_full_rerun.py gen|post|oldstrip|compare|verify|shots|all [--mid em04]
import os, sys, json, time
import urllib.request, urllib.parse
import uuid
from collections import Counter, deque
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, r"D:\Abyss\tools")
import monster_anim_post as mp

FEET = 181            # 脚线基线（主体底边 y=180）
BAND = 12             # 贴地条带高度：脚线上 0..12px（修改单 34d58192 起步试参）
BAND_TOP = FEET - BAND  # y=169

COMFY = "http://127.0.0.1:8188"
CKPT = "waiIllustriousSDXL_v170.safetensors"
ROOT = r"D:\Abyss\assets\enemies\_review\m1_full_rerun"
PROD = r"D:\Abyss\assets\enemies"

# ---------- 逐怪配置（desc/moves/tels 与 monster_anim_gen_2a.ps1 :28-83 逐字一致） ----------
PREFIX = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset"
NEG = "multiple creatures, two creatures, sprite sheet, split view, text, letters, labels, lines, divider, human, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark, bright saturated colors, plastic highlight, pure black body, white highlights, no ground shadow, no ground crack, no ground line"
IDLE_POS = "standing idle, heavy planted stance, tower shield held forward covering body, ember cracks softly glowing"
ATK_POS = "tower shield bashing forward low, shield face slammed ahead, body lunging far forward into the strike, front knee bent deep"

CONF = {
    "em04": {
        "dir": "em04_iron_guard",
        "desc": "heavily armored shell guardian, weathered brown rust iron armor, copper brown and dark olive metal plates, massive rectangular tower shield made of rusted brown iron covering the front of body, short heavy legs, ember glowing cracks in armor seams",
        "moves": ["heavy march, left leg planting forward, tower shield swaying slightly, body upright",
                  "heavy march, right leg planting forward, tower shield swaying slightly the other way",
                  "heavy march, weight sinking low on planted legs, body one step lower",
                  "heavy march mid-step, weight shifting between legs, shield steady"],
        "tels": ["tower shield raised slightly forward, body sinking a little, ember cracks glowing a bit brighter",
                 "tower shield raised firmly forward braced, body sunk lower, ember cracks glowing bright",
                 "tower shield fully braced forward, body sunk very low behind it, ember cracks at maximum brightness, about to bash"],
        "idle_dn": 0.20, "move_dn": 0.55, "tel_dns": [0.58, 0.64, 0.72], "atk_dn": 0.70,
        # tel/atk dn 上调：0.55-0.65 时锚定把 braced/smash 姿势拉回 idle（首殷新 attack≈idle，
        # 现役 attack 是大张力盾击）；0.7 级别才出得来姿势张力
        "seed0": 20261221,  # idle=20261221, move01..04=20261222..25, tel01..03=20261226..28, attack=20261229
        "no_outline": False, "flying": False,
        "halo_absorb": 140,  # bg↔暗影反锯齿壳吸收阈值（实测：本体色距 bg 全部≥140）
        "f_scale": 0.94,     # 重绘漂移补偿（首轮 bbox 101 vs 现役 95）
    },
    # ---- 2026-12-14 全量重跑批（开工声明 39040a9a）：五怪 ----
    # idle_pos/atk_pos 为自拟（ps1 无此四类，EM04 先例口径）；moves/tels 逐字抄 ps1 :28-83
    "em01": {"dir": "em01_hound",
         "desc": "gaunt demonic hound, emaciated ribcage, bone spikes on spine, charcoal black fur, glowing red eyes only",
         "moves": ["four-legged run cycle mid-stride, left foreleg and right hindleg reaching forward, body slightly bobbing",
                   "four-legged run cycle mid-stride, right foreleg and left hindleg reaching forward, body slightly bobbing",
                   "four-legged gallop mid-bound, all four legs gathered under the body, back slightly arched",
                   "four-legged gallop full extension, front legs stretched far forward, hind legs stretched far back"],
         "tels": ["subtle crouch, head lowering a little, red eyes slightly brighter",
                  "front body pressed low to the ground, hind legs coiled ready to pounce, red eyes glowing bright",
                  "extremely low crouch, hind legs fully coiled beneath, red eyes at maximum brightness, clearly about to lunge"],
         "idle_pos": "standing idle on all fours, low prowling stance, ribs showing, bone spikes raised, red eyes glowing softly",
         "atk_pos": "lunging bite forward, jaws open mid-strike, body stretched low and far forward, claws out",
         "idle_dn": 0.20, "move_dn": 0.55, "tel_dns": [0.58, 0.64, 0.72], "atk_dn": 0.70,
         "seed0": 20261231,
         "no_outline": False, "flying": False, "halo_absorb": 140, "f_scale": 1.0,
         # em01 补帧单：hurt/death 换掉 M0 蓝身旧帧（manifest hurt fps12 / death fps10 各 1 帧）
         "extra": [("hurt_01", "flinching backward from a hit, head ducked low, body recoiling, red eyes flaring wide", 0.55, 20261240),
                   ("death_01", "collapsing dying on the ground, body crumpled sideways low on the ground, legs splayed limp, red eyes dim and fading", 0.62, 20261241)]},
    "em02": {"dir": "em02_bone_archer",
         "desc": "undead skeletal archer, dark olive hooded tattered cloak, bone bow, bone arrow quiver on back, faint green soul flame in eye sockets",
         "moves": ["sidestep shuffling walk, left leg stepping forward, hood and quiver swaying slightly",
                   "sidestep shuffling walk, right leg stepping forward, hood and quiver swaying the other way",
                   "mid-step weight shift, knees bent, cloak swinging forward",
                   "mid-step weight shift, knees straightened, cloak swinging back"],
         "tels": ["drawing bone bow halfway, body leaning slightly back, arrowhead faint green glow",
                  "bone bow almost fully drawn, body leaning back, arrowhead glowing green",
                  "bone bow fully drawn to cheek, body leaning far back, arrowhead glowing bright green, tensed ready to release"],
         "idle_pos": "standing idle, bone bow held low at one side, hooded cloak hanging still, faint green eye glow",
         "atk_pos": "releasing an arrow, bone bow fully extended forward at release, body recoiling from the shot, green arrow glow streaking",
         "idle_dn": 0.20, "move_dn": 0.55, "tel_dns": [0.58, 0.64, 0.72], "atk_dn": 0.70,
         "seed0": 20261251,
         "no_outline": False, "flying": False, "halo_absorb": 140, "f_scale": 1.0},
    "em03": {"dir": "em03_soul_bat",
         "desc": "giant soul bat, ragged membranous wings, exposed ribs, dark violet body, cyan soul glow in chest",
         "moves": ["hovering flight, both wings raised high above back mid-upstroke",
                   "hovering flight, both wings angled downward mid-downstroke",
                   "hovering flight, both wings lowered below body at end of downstroke, body slightly higher",
                   "hovering flight, wings horizontal mid transition, body level"],
         "tels": ["wings beginning to raise and pull in, body leaning back slightly, chest cyan glow a little stronger",
                  "wings raised and pulled in tight, body leaning back clearly, chest cyan glow strong",
                  "wings pulled in tight above back, body leaning far back coiled, chest cyan glow at maximum, clearly about to dive"],
         "idle_pos": "hovering in place, ragged wings mid flutter, exposed ribs showing, chest cyan soul glow soft",
         "atk_pos": "diving strike downward, wings swept back and folded, body lunging forward-down, chest cyan glow flaring",
         "idle_dn": 0.20, "move_dn": 0.55, "tel_dns": [0.58, 0.64, 0.72], "atk_dn": 0.70,
         "seed0": 20261271,
         "no_outline": True, "flying": True, "halo_absorb": 140, "f_scale": 1.0},
    "em05": {"dir": "em05_plague_bug",
         "desc": "bloated plague beetle, olive green carapace, translucent lime pustules on back, small stubby legs, dripping fluid",
         "moves": ["fast scuttling crawl, left legs gathered under body, carapace rocking left",
                   "fast scuttling crawl, right legs gathered under body, carapace rocking right",
                   "scuttling crawl stretched pose, front legs reaching forward, body low",
                   "scuttling crawl compressed pose, legs tucked, body bounced up slightly"],
         "tels": ["body swelling slightly larger than idle, back carapace showing small glowing cracks",
                  "body clearly swollen and rounder, back carapace cracks glowing bright lime",
                  "body heavily swollen near bursting, carapace fissures wide and glowing, clearly about to explode"],
         "idle_pos": "standing idle, bloated carapace still, pustules gently pulsing, stubby legs planted",
         "atk_pos": "lunging bite forward, jaws open mid-strike, body rearing up, pustules jolted",
         "idle_dn": 0.20, "move_dn": 0.55, "tel_dns": [0.58, 0.64, 0.72], "atk_dn": 0.70,
         "seed0": 20261291,
         "no_outline": False, "flying": False, "halo_absorb": 140, "f_scale": 1.0},
    "em06": {"dir": "em06_soul_priest",
         "desc": "floating hooded soul priest, dark violet indigo robe, hood with shadowed empty face, broken chains drifting around, slender wooden staff with one small pale cyan lantern glowing softly at the top, no legs, robe tapers to mist",
         "moves": ["floating glide forward, robe hem and broken chains trailing back, swaying left",
                   "floating glide forward, robe hem and broken chains trailing back, swaying right",
                   "floating glide, robe hem lifted higher as if pushed by wind, body slightly higher",
                   "floating glide, robe hem settling lower, body slightly lower"],
         "tels": ["staff raised to shoulder height, lantern flame growing a little, robe hem beginning to lift",
                  "staff raised high overhead, lantern flame large and bright, robe hem lifted upward",
                  "staff thrust to maximum height, lantern flame at largest, robe hem fully lifted, clearly casting"],
         "idle_pos": "floating still, robe hanging straight, staff held vertical at one side, lantern glow soft, chains drifting slowly",
         "atk_pos": "casting a burst forward, staff thrust forward level, lantern flaring bright, chains whipping forward",
         "idle_dn": 0.20, "move_dn": 0.55, "tel_dns": [0.58, 0.64, 0.72], "atk_dn": 0.70,
         "seed0": 20261311,
         "no_outline": False, "flying": False, "halo_absorb": 140, "f_scale": 1.0},
}

# rev2 前置②：主板微调（8440fc6f）。提取色落在锚点色的 manhattan 邻域内时吸附到微调色。
TWEAK = {"em01": [((0x2D, 0x39, 0x3D), (0x2B, 0x2B, 0x33), 20)]}


def frame_plan(mid):
    """帧表：(帧名, 正向追加, denoise, seed)。idle/move/telegraph/attack 与现役 anim 清单一一对应。"""
    c = CONF[mid]
    s = c["seed0"]
    plan = [("idle", c.get("idle_pos", IDLE_POS), c["idle_dn"], s)]
    for i, pos in enumerate(c["moves"], 1):
        plan.append((f"move{i:02d}", pos, c["move_dn"], s + i))
    for i, pos in enumerate(c["tels"], 1):
        plan.append((f"tel{i:02d}", pos, c["tel_dns"][i - 1], s + 4 + i))
    plan.append(("attack", c.get("atk_pos", ATK_POS), c["atk_dn"], s + 8))
    plan += c.get("extra", [])  # em01 补帧：hurt_01/death_01（名字即落盘名）
    return plan


# ---------- ComfyUI API（与 pixel_ab_experiment 同构） ----------

def comfy_upload(path, name):
    b = uuid.uuid4().hex[:16]
    with open(path, "rb") as f:
        data = f.read()
    body = (
        f"--{b}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{name}\"\r\n"
        f"Content-Type: image/png\r\n\r\n"
    ).encode() + data + (
        f"\r\n--{b}\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n--{b}--\r\n"
    ).encode()
    req = urllib.request.Request(f"{COMFY}/upload/image", data=body,
                                 headers={"Content-Type": f"multipart/form-data; boundary={b}"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)["name"]


def comfy_submit(image_name, pos, seed, dn, prefix):
    wf = {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"text": f"{PREFIX} , {CONF[MID]['desc']} , {pos}", "clip": ["1", 1]}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"text": NEG, "clip": ["1", 1]}},
        "4": {"class_type": "LoadImage", "inputs": {"image": image_name}},
        "5": {"class_type": "VAEEncode", "inputs": {"pixels": ["4", 0], "vae": ["1", 2]}},
        "6": {"class_type": "KSampler", "inputs": {
            "seed": seed, "steps": 30, "cfg": 6.5, "sampler_name": "dpmpp_2m", "scheduler": "karras",
            "denoise": dn, "model": ["1", 0], "positive": ["2", 0], "negative": ["3", 0],
            "latent_image": ["5", 0]}},
        "7": {"class_type": "VAEDecode", "inputs": {"samples": ["6", 0], "vae": ["1", 2]}},
        "8": {"class_type": "SaveImage", "inputs": {"filename_prefix": prefix, "images": ["7", 0]}},
    }
    body = json.dumps({"prompt": wf}).encode()
    req = urllib.request.Request(f"{COMFY}/prompt", data=body,
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)["prompt_id"]


def comfy_fetch(pid, timeout_s=600):
    deadline = time.time() + timeout_s
    while time.time() < deadline:
        time.sleep(5)
        with urllib.request.urlopen(f"{COMFY}/history/{pid}", timeout=30) as r:
            h = json.load(r)
        e = h.get(pid)
        if not e:
            continue
        st = e.get("status", {})
        if st.get("status_str") == "error":
            raise RuntimeError(f"comfy error: {pid}")
        outs = e.get("outputs") or {}
        imgs = []
        for v in outs.values():
            imgs += [i for i in (v.get("images") or []) if i.get("type") == "output"]
        if imgs and st.get("status_str") == "success":
            return imgs[0]["filename"], imgs[0].get("subfolder", "")
    raise RuntimeError(f"comfy timeout: {pid}")


def comfy_view(filename, subfolder):
    q = urllib.parse.urlencode({"filename": filename, "subfolder": subfolder, "type": "output"})
    with urllib.request.urlopen(f"{COMFY}/view?{q}", timeout=60) as r:
        return r.read()


# ---------- 锚定底图（768 整数链） ----------

def build_anchor(mid):
    c = CONF[mid]
    base_raw = mp.CFG[mid]["base_raw"]
    prod_idle = Image.open(os.path.join(PROD, c["dir"], "animations", f"{mid}_{c['dir'].split('_', 1)[1]}_idle_01.png")).convert("RGBA")
    pb = prod_idle.getbbox()
    pw, ph = pb[2] - pb[0], pb[3] - pb[1]
    base = Image.open(base_raw).convert("RGBA")
    keyed = mp.key_cc(base_raw)
    bb = keyed.getbbox()
    bw, bh = bb[2] - bb[0], bb[3] - bb[1]
    f = min(pw * 4 / bw, ph * 4 / bh)
    f *= c.get("f_scale", 1.0)  # img2img 重绘漂移补偿：首轮实测胖 6%（101 vs 95），缩锚重生成
    nw, nh = round(base.width * f), round(base.height * f)
    rs = base.resize((nw, nh), Image.LANCZOS)
    corners = [base.getpixel(p)[:3] for p in ((2, 2), (base.width - 3, 2), (2, base.height - 3), (base.width - 3, base.height - 3))]
    corners.sort(key=lambda v: sum(v))
    bg = corners[1]
    canvas = Image.new("RGBA", (768, 768), (*bg, 255))
    if nw > 768 or nh > 768:
        x0, y0 = (nw - 768) // 2, (nh - 768) // 2
        canvas = rs.crop((x0, y0, x0 + 768, y0 + 768))
    else:
        canvas.alpha_composite(rs, ((768 - nw) // 2, (768 - nh) // 2))
    adir = os.path.join(ROOT, f"{mid}_anchor")
    os.makedirs(adir, exist_ok=True)
    dst = os.path.join(adir, "anchor_768.png")
    canvas.convert("RGB").save(dst)
    meta = {"base_raw": base_raw, "f": round(f, 6), "resized": [nw, nh],
            "pad_mode": "crop" if (nw > 768 or nh > 768) else "center-pad",
            "bg": list(bg), "prod_idle_bbox": [pw, ph]}
    with open(os.path.join(adir, "anchor_meta.json"), "w", encoding="utf-8") as fp:
        json.dump(meta, fp, ensure_ascii=False, indent=2)
    print(f"[anchor] f={meta['f']} {meta['pad_mode']}")
    return dst


# ---------- 主板锁定（8440fc6f 教训：现役验收板抄写 ∪ 提取新增色） ----------

def build_palette(mid, idle_keyed_down):
    """主板 = 现役 P[mid] 色板抄写（排除描边色参与聚类）∪ 新增色提取。
    新增色来自 idle 键帧降采样图的频次统计，与已有色 manhattan<12 合并；em01 按 rev2 微调吸附。"""
    base = [cc for cc, _ in mp.P[mid]]
    cnt = Counter(p[:3] for p in idle_keyed_down.getdata() if p[3] > 0 and p[:3] != mp.OUTLINE)
    pal = list(base)
    for c, _n in cnt.most_common():
        if len(pal) >= 16:
            break
        # em01 微调吸附（rev2 前置②）
        for src, dst, rad in TWEAK.get(mid, []):
            if abs(c[0]-src[0]) + abs(c[1]-src[1]) + abs(c[2]-src[2]) <= rad:
                c = dst
        if any(abs(c[0]-m[0]) + abs(c[1]-m[1]) + abs(c[2]-m[2]) < 12 for m in pal):
            continue
        pal.append(c)
    return pal


def remap_locked(img, pal):
    # 纯最近邻映射到锁定主板（无 budget）；描边色不参与候选（描边隔离）
    cols = [c for c in pal if c != mp.OUTLINE]
    px = img.load()
    w, h = img.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            best, bd = cols[0], 10 ** 9
            for c in cols:
                d = (r - c[0]) ** 2 + (g - c[1]) ** 2 + (b - c[2]) ** 2
                if d < bd:
                    bd, best = d, c
            op[x, y] = (*best, 255)
    return out


# ---------- key_cc + halo 吸收（34d58192 根因治理） ----------

def key_cc_halo(path, absorb_d):
    """mp.key_cc 同构 + halo 吸收：与已并背景像素 4 邻相接、色距 <absorb_d 的过渡壳并入背景。
    治理 bg↔暗影间的反锯齿/JPEG 伪影壳（remap 后挤进灰槽成 mound 灰斑）。
    阈值须按各怪 raw 实测：本体色距 bg 全部 ≥absorb_d 才安全（em04 实测 140）。
    absorb_d=None 时退化为普通 key_cc。"""
    img = Image.open(path).convert("RGBA")
    px = img.load()
    w, h = img.size
    from collections import Counter
    c = Counter()
    for i in range(0, w, 8):
        c[px[i, 0]] += 1; c[px[i, h - 1]] += 1
    for j in range(0, h, 8):
        c[px[0, j]] += 1; c[px[w - 1, j]] += 1
    bg = c.most_common(1)[0][0]
    def d_bg(p):
        return abs(p[0] - bg[0]) + abs(p[1] - bg[1]) + abs(p[2] - bg[2])
    def is_bg(p):
        return d_bg(p) < 60
    mask = bytearray(w * h)
    dq = deque()
    for i in range(w):
        for j in (0, h - 1):
            if is_bg(px[i, j]) and not mask[j * w + i]:
                mask[j * w + i] = 1; dq.append((i, j))
    for j in range(h):
        for i in (0, w - 1):
            if is_bg(px[i, j]) and not mask[j * w + i]:
                mask[j * w + i] = 1; dq.append((i, j))
    while dq:
        x, y = dq.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not mask[ny * w + nx] and is_bg(px[nx, ny]):
                mask[ny * w + nx] = 1; dq.append((nx, ny))
    if absorb_d:
        # halo 吸收：从已并背景 BFS 外扩，吃掉色距 <absorb_d 的过渡壳（本体饱和色挡住 BFS）
        dq2 = deque((x, y) for y in range(h) for x in range(w) if mask[y * w + x])
        while dq2:
            x, y = dq2.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and not mask[ny * w + nx] and d_bg(px[nx, ny]) < absorb_d:
                    mask[ny * w + nx] = 1; dq2.append((nx, ny))
    # 二次清扫：封闭内部背景区（同 mp.key_cc）
    inner_seen = bytearray(w * h)
    for sy in range(h):
        for sx in range(w):
            i = sy * w + sx
            if inner_seen[i] or mask[i] or not is_bg(px[sx, sy]):
                continue
            comp = [i]; inner_seen[i] = 1
            q2 = deque([(sx, sy)])
            touch_edge = (sx == 0 or sx == w - 1 or sy == 0 or sy == h - 1)
            sr = sg = sb = 0
            while q2:
                x, y = q2.popleft()
                p = px[x, y]
                sr += p[0]; sg += p[1]; sb += p[2]
                if x == 0 or x == w - 1 or y == 0 or y == h - 1:
                    touch_edge = True
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    j = ny * w + nx
                    if 0 <= nx < w and 0 <= ny < h and not inner_seen[j] and not mask[j] and is_bg(px[nx, ny]):
                        inner_seen[j] = 1; comp.append(j); q2.append((nx, ny))
            if touch_edge or not comp:
                continue
            n = len(comp)
            if abs(sr / n - bg[0]) + abs(sg / n - bg[1]) + abs(sb / n - bg[2]) < 40:
                for i in comp:
                    mask[i] = 1
    # largest CC of non-bg
    seen = bytearray(w * h)
    best = []
    for sy in range(h):
        for sx in range(w):
            i = sy * w + sx
            if seen[i] or mask[i]:
                continue
            comp = [i]; seen[i] = 1; dq = deque([(sx, sy)])
            while dq:
                x, y = dq.popleft()
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    j = ny * w + nx
                    if 0 <= nx < w and 0 <= ny < h and not seen[j] and not mask[j]:
                        seen[j] = 1; comp.append(j); dq.append((nx, ny))
            if len(comp) > len(best):
                best = comp
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for i in best:
        x, y = i % w, i // w
        op[x, y] = px[x, y]
    return out


# ---------- rev2 前置①：边缘带去亮色（白边清除） ----------

def bright_edge_press(img, pal):
    """与透明相邻的 1px 不透明内缘，RGB 和 >350 且低饱和（max-min<40，白灰家族）视为逆光白边
    → 压深为该怪主板最深体色。饱和亮色（如 em04 橙 #ED880D 和值 386）不受影响；
    身体内部高光不受影响；幂等。返回压深像素数。"""
    body = [c for c in pal if c != mp.OUTLINE]
    dark = min(body, key=lambda c: c[0] + c[1] + c[2])
    px = img.load()
    w, h = img.size
    killed = []
    for y in range(h):
        for x in range(w):
            c = px[x, y]
            if c[3] == 0 or c[0] + c[1] + c[2] <= 350 or max(c[:3]) - min(c[:3]) >= 40:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                q = px[nx, ny] if 0 <= nx < w and 0 <= ny < h else (0, 0, 0, 0)
                if q[3] == 0:
                    killed.append((x, y))
                    break
            else:
                continue
            px[x, y] = (*dark, 255)
    return len(killed)


# ---------- 修改单 34d58192：底部贴地色块清除 ----------

def _body_usage_above_band(px, w):
    """带外（y<BAND_TOP）各颜色用量，用于区分『肢体真色』与『贴地附属物异色』。"""
    cnt = Counter()
    for y in range(BAND_TOP):
        for x in range(w):
            c = px[x, y]
            if c[3] > 0 and c[:3] != mp.OUTLINE:
                cnt[c[:3]] += 1
    return cnt


def detect_blob_px(canvas, flying):
    """按 ground_blob_strip 同判据统计残留贴地色块像素数（验收指标 ground_blob_px）。"""
    px = canvas.load()
    w, h = canvas.size
    usage = _body_usage_above_band(px, w)
    n = 0
    # ② 逐列描边堆叠 ≥2
    for x in range(w):
        body_ys = [y for y in range(BAND_TOP, FEET) if px[x, y][3] > 0 and px[x, y][:3] != mp.OUTLINE]
        if not body_ys:
            continue
        yb = max(body_ys)
        stack = [y for y in range(yb + 1, FEET) if px[x, y][3] > 0 and px[x, y][:3] == mp.OUTLINE]
        if len(stack) >= 2:
            n += len(stack) - 1 if stack[0] == yb + 1 else len(stack)
    # ③ 悬空描边像素（上溯 3px 无身体色）
    for y in range(BAND_TOP, FEET):
        for x in range(w):
            if px[x, y][3] > 0 and px[x, y][:3] == mp.OUTLINE:
                up_body = any(0 <= y - k and px[x, y - k][3] > 0 and px[x, y - k][:3] != mp.OUTLINE for k in (1, 2, 3))
                if not up_body:
                    n += 1
    if not flying:
        # ④ 脚线两行非描边连续 run ≥20（平直贴地质量）
        for y in (FEET - 2, FEET - 1):
            run = 0
            for x in range(w):
                if px[x, y][3] > 0 and px[x, y][:3] != mp.OUTLINE:
                    run += 1
                    if run >= 20:
                        n += 1
                else:
                    run = 0
        # ⑤ 带内异色亮斑簇 ≥15（簇主色带外用量 <3）
        seen = set()
        for y in range(BAND_TOP, FEET):
            for x in range(w):
                c = px[x, y]
                if (x, y) in seen or c[3] == 0 or c[:3] == mp.OUTLINE or c[0] + c[1] + c[2] < 400:
                    continue
                comp = [(x, y)]
                seen.add((x, y))
                q = deque([(x, y)])
                while q:
                    cx, cy = q.popleft()
                    for dx, dy in ((1, 0), (-1, 0), (0, -1), (0, 1)):
                        nx, ny = cx + dx, cy + dy
                        if BAND_TOP <= ny < FEET and 0 <= nx < w and (nx, ny) not in seen:
                            nc = px[nx, ny]
                            if nc[3] > 0 and nc[:3] != mp.OUTLINE and nc[0] + nc[1] + nc[2] >= 400:
                                seen.add((nx, ny))
                                comp.append((nx, ny))
                                q.append((nx, ny))
                main = Counter(px[p_][:3] for p_ in comp).most_common(1)[0][0]
                if len(comp) >= 15 and usage.get(main, 0) < 3:
                    n += len(comp)
        # ⑥ 带内灰簇 ≥8（与 ground_blob_strip ⑥ 同判据：溅射灰迹）
        seen6 = set()
        for y in range(BAND_TOP, FEET):
            for x in range(w):
                c = px[x, y]
                if (x, y) in seen6 or c[3] == 0 or c[:3] == mp.OUTLINE:
                    continue
                s = c[0] + c[1] + c[2]
                if s < 150 or s >= 400 or max(c[:3]) - min(c[:3]) >= 25:
                    continue
                comp = [(x, y)]
                seen6.add((x, y))
                q = deque([(x, y)])
                while q:
                    cx, cy = q.popleft()
                    for dx, dy in ((1, 0), (-1, 0), (0, -1), (0, 1)):
                        nx, ny = cx + dx, cy + dy
                        if BAND_TOP <= ny < FEET and 0 <= nx < w and (nx, ny) not in seen6:
                            nc = px[nx, ny]
                            ns = nc[0] + nc[1] + nc[2]
                            if nc[3] > 0 and nc[:3] != mp.OUTLINE and 150 <= ns < 400 and max(nc[:3]) - min(nc[:3]) < 25:
                                seen6.add((nx, ny))
                                comp.append((nx, ny))
                                q.append((nx, ny))
                if len(comp) >= 8:
                    n += len(comp)
    else:
        # 飞行怪：带内亮色簇 ≥6 = 辉光池（翼尖暗色体色豁免）
        seen = set()
        for y in range(BAND_TOP, FEET):
            for x in range(w):
                c = px[x, y]
                if (x, y) in seen or c[3] == 0 or c[:3] == mp.OUTLINE or c[0] + c[1] + c[2] < 400:
                    continue
                comp = [(x, y)]
                seen.add((x, y))
                q = deque([(x, y)])
                while q:
                    cx, cy = q.popleft()
                    for dx, dy in ((1, 0), (-1, 0), (0, -1), (0, 1)):
                        nx, ny = cx + dx, cy + dy
                        if BAND_TOP <= ny < FEET and 0 <= nx < w and (nx, ny) not in seen:
                            nc = px[nx, ny]
                            if nc[3] > 0 and nc[:3] != mp.OUTLINE and nc[0] + nc[1] + nc[2] >= 400:
                                seen.add((nx, ny))
                                comp.append((nx, ny))
                                q.append((nx, ny))
                if len(comp) >= 6:
                    n += len(comp)
    return n


def ground_blob_strip(canvas, flying):
    """修改单 34d58192：脚线上 0..12px 条带内贴地附属物清除。幂等可重跑。
    ② 逐列：最底身体像素以下的描边堆叠 ≥2 → 保留首个（部件自身 1px 底描边），其余剥除（拖带主刀）；
    ③ 带内描边像素上溯 3px 无身体色 → 剥（左右侧延/悬空拖带，配 cleanup 清残）；
    ④ 脚线两行非描边连续 run ≥20 → 删（平直贴地质量：阴影土堆/拖带底）；
    ⑤ 带内异色亮斑簇 ≥15 且簇主色带外用量 <3 → 删（土堆/光池：色相与肢体真色可区分）；
    ⑥ 带内灰簇（max-min<25 且 150≤sum<400）≥8px → 删（gen 重画地面溅射灰迹；本体灰部件在带外）；
    飞行怪 ①：带内亮色簇 ≥6 → 删（辉光池；翼尖暗色体色豁免）。
    返回删除像素数。"""
    px = canvas.load()
    w, h = canvas.size
    removed = 0
    if flying:
        seen = set()
        for y in range(BAND_TOP, FEET):
            for x in range(w):
                c = px[x, y]
                if (x, y) in seen or c[3] == 0 or c[:3] == mp.OUTLINE or c[0] + c[1] + c[2] < 400:
                    continue
                comp = [(x, y)]
                seen.add((x, y))
                q = deque([(x, y)])
                while q:
                    cx, cy = q.popleft()
                    for dx, dy in ((1, 0), (-1, 0), (0, -1), (0, 1)):
                        nx, ny = cx + dx, cy + dy
                        if BAND_TOP <= ny < FEET and 0 <= nx < w and (nx, ny) not in seen:
                            nc = px[nx, ny]
                            if nc[3] > 0 and nc[:3] != mp.OUTLINE and nc[0] + nc[1] + nc[2] >= 400:
                                seen.add((nx, ny))
                                comp.append((nx, ny))
                                q.append((nx, ny))
                if len(comp) >= 6:
                    for gx, gy in comp:
                        px[gx, gy] = (0, 0, 0, 0)
                    removed += len(comp)
        return removed
    # ② 逐列描边堆叠
    for x in range(w):
        body_ys = [y for y in range(BAND_TOP, FEET) if px[x, y][3] > 0 and px[x, y][:3] != mp.OUTLINE]
        if not body_ys:
            continue
        yb = max(body_ys)
        stack = [y for y in range(yb + 1, FEET) if px[x, y][3] > 0 and px[x, y][:3] == mp.OUTLINE]
        if len(stack) >= 2:
            kill = stack[1:] if stack[0] == yb + 1 else stack
            for y in kill:
                px[x, y] = (0, 0, 0, 0)
            removed += len(kill)
    # ③ 悬空描边像素
    for y in range(BAND_TOP, FEET):
        for x in range(w):
            c = px[x, y]
            if c[3] == 0 or c[:3] != mp.OUTLINE:
                continue
            up_body = any(y - k >= 0 and px[x, y - k][3] > 0 and px[x, y - k][:3] != mp.OUTLINE for k in (1, 2, 3))
            if not up_body:
                px[x, y] = (0, 0, 0, 0)
                removed += 1
    # ④ 脚线两行平直贴地质量
    for y in (FEET - 2, FEET - 1):
        run_start = None
        for x in range(w + 1):
            ok = x < w and px[x, y][3] > 0 and px[x, y][:3] != mp.OUTLINE
            if ok and run_start is None:
                run_start = x
            elif not ok and run_start is not None:
                if x - run_start >= 20:
                    for gx in range(run_start, x):
                        px[gx, y] = (0, 0, 0, 0)
                    removed += x - run_start
                run_start = None
    # ⑤ 带内异色亮斑簇
    usage = _body_usage_above_band(px, w)
    seen = set()
    for y in range(BAND_TOP, FEET):
        for x in range(w):
            c = px[x, y]
            if (x, y) in seen or c[3] == 0 or c[:3] == mp.OUTLINE or c[0] + c[1] + c[2] < 400:
                continue
            comp = [(x, y)]
            seen.add((x, y))
            q = deque([(x, y)])
            while q:
                cx, cy = q.popleft()
                for dx, dy in ((1, 0), (-1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if BAND_TOP <= ny < FEET and 0 <= nx < w and (nx, ny) not in seen:
                        nc = px[nx, ny]
                        if nc[3] > 0 and nc[:3] != mp.OUTLINE and nc[0] + nc[1] + nc[2] >= 400:
                            seen.add((nx, ny))
                            comp.append((nx, ny))
                            q.append((nx, ny))
            main = Counter(px[p_][:3] for p_ in comp).most_common(1)[0][0]
            if len(comp) >= 15 and usage.get(main, 0) < 3:
                for gx, gy in comp:
                    px[gx, gy] = (0, 0, 0, 0)
                removed += len(comp)
    # ⑥ 带内灰簇（gen 重画的地面溅射灰迹：非描边非亮色，remap 后成 #8C8F94/#5E6268 类
    #    低饱和中灰。本体灰部件（盾面/膝甲）在带外，带内灰=溅射残余）≥8px 连通 → 删
    seen6 = set()
    for y in range(BAND_TOP, FEET):
        for x in range(w):
            c = px[x, y]
            if (x, y) in seen6 or c[3] == 0 or c[:3] == mp.OUTLINE:
                continue
            s = c[0] + c[1] + c[2]
            if s < 150 or s >= 400 or max(c[:3]) - min(c[:3]) >= 25:
                continue
            comp = [(x, y)]
            seen6.add((x, y))
            q = deque([(x, y)])
            while q:
                cx, cy = q.popleft()
                for dx, dy in ((1, 0), (-1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if BAND_TOP <= ny < FEET and 0 <= nx < w and (nx, ny) not in seen6:
                        nc = px[nx, ny]
                        ns = nc[0] + nc[1] + nc[2]
                        if nc[3] > 0 and nc[:3] != mp.OUTLINE and 150 <= ns < 400 and max(nc[:3]) - min(nc[:3]) < 25:
                            seen6.add((nx, ny))
                            comp.append((nx, ny))
                            q.append((nx, ny))
            if len(comp) >= 8:
                for gx, gy in comp:
                    px[gx, gy] = (0, 0, 0, 0)
                removed += len(comp)
    return removed


def re_anchor(canvas):
    """贴地重锚：带内清理后底边若高于 y=180（脚线），整体下移让 sprite 底边落回 180。
    游戏内 CharacterBody2D 物理落底，视觉上底边即脚位；散点垃圾被剥后脚尖随之落线。
    仅非飞行怪使用。返回下移量。"""
    px = canvas.load()
    w, h = canvas.size
    bottom = max((y for y in range(h) for x in range(w) if px[x, y][3] > 0), default=None)
    if bottom is None or bottom >= 180:
        return 0
    shift = 180 - bottom
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(canvas, (0, shift))
    canvas.paste(out, (0, 0))
    return shift


def blob_chain(canvas, flying):
    """strip → blob → cleanup → strip → blob → 重锚 → 双层补剥 幂等收尾链。
    cleanup 膨胀桥接后补剥；re_anchor 位移会把带外描边挪进带内（位移与否都要补剥，
    em05/em02 实测一轮补剥清不完 >3px 悬垂链，故补剥直接给双层 strip+blob）。"""
    n1 = mp.strip_ground_shadow(canvas, flying)
    n2 = ground_blob_strip(canvas, flying)
    mp.cleanup_small_cc(canvas, flying)
    n3 = mp.strip_ground_shadow(canvas, flying)
    n4 = ground_blob_strip(canvas, flying)
    shift = 0
    if not flying:
        shift = re_anchor(canvas)
    n5 = mp.strip_ground_shadow(canvas, flying)
    n6 = ground_blob_strip(canvas, flying)
    if shift:
        mp.strip_ground_shadow(canvas, flying)
        ground_blob_strip(canvas, flying)
    return n1 + n2 + n3 + n4 + n5 + n6


# ---------- gen / post / 装配 ----------

SEQ = [1, 2, 3, 4, 3, 2]
BOB = [0, -1, -2, -1, 0, -1]


def assemble_move(frame_map, outdir, mid):
    c = CONF[mid]
    for i, seq in enumerate(SEQ, 1):
        canvas = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        canvas.alpha_composite(frame_map[seq], (0, BOB[i - 1]))
        canvas.save(os.path.join(outdir, f"{mid}_{c['dir'].split('_', 1)[1]}_move_{i:02d}.png"))


def run_gen(mid):
    c = CONF[mid]
    pdir = os.path.join(ROOT, f"{mid}_preview")
    rdir = os.path.join(pdir, "raw_768")
    os.makedirs(rdir, exist_ok=True)
    anchor = build_anchor(mid)
    name_b = comfy_upload(anchor, f"rr_anchor_{mid}_768.png")
    log = {"model": CKPT, "steps": 30, "cfg": 6.5, "sampler": "dpmpp_2m", "scheduler": "karras",
           "anchor": anchor, "frames": []}
    for name, pos, dn, seed in frame_plan(mid):
        t0 = time.perf_counter()
        pid = comfy_submit(name_b, pos, seed, dn, f"abyss_full_rerun/{mid}_{name}")
        fn, sub = comfy_fetch(pid)
        dst = os.path.join(rdir, f"{mid}_{name}_raw.png")
        with open(dst, "wb") as fp:
            fp.write(comfy_view(fn, sub))
        dt = time.perf_counter() - t0
        log["frames"].append({"name": name, "seed": seed, "denoise": dn, "seconds": round(dt, 1), "file": dst})
        print(f"[gen] {mid}/{name} seed={seed} dn={dn} {dt:.1f}s")
    with open(os.path.join(pdir, "gen_log.json"), "w", encoding="utf-8") as fp:
        json.dump(log, fp, ensure_ascii=False, indent=2)
    print("GEN DONE")


def run_post(mid):
    c = CONF[mid]
    pdir = os.path.join(ROOT, f"{mid}_preview")
    rdir = os.path.join(pdir, "raw_768")
    os.makedirs(pdir, exist_ok=True)
    # 主板锁定（8440fc6f 教训）：直接抄写现役验收板 P[mid]（含 budget），不重新聚类提取。
    # budget 限量是现役观感的来源（em04 金盾被压成灰面+橙描边即靠 budget 0.05）。
    pal_pal = mp.P[mid]
    pal = [cc for cc, _b in pal_pal]
    with open(os.path.join(pdir, "palette_locked.json"), "w", encoding="utf-8") as fp:
        json.dump({"base": "P[%s] 现役验收板抄写（含 budget）" % mid,
                   "colors": [list(cc) for cc in pal],
                   "hex": ["#%02X%02X%02X" % cc for cc in pal]}, fp, ensure_ascii=False, indent=2)
    print(f"[palette] P[{mid}] {len(pal)} 色: " + " ".join("#%02X%02X%02X" % cc for cc in pal))
    moves = {}
    stats = []
    for name, _pos, _dn, _seed in frame_plan(mid):
        keyed = key_cc_halo(os.path.join(rdir, f"{mid}_{name}_raw.png"), c.get("halo_absorb"))
        if mid in mp.BRIGHTEN:
            # 与 mp.process_frame :341 同口径：remap 前整体提亮（em06 现役观感来源）
            fbr = mp.BRIGHTEN[mid]
            kp = keyed.load()
            for yy in range(keyed.height):
                for xx in range(keyed.width):
                    p = kp[xx, yy]
                    if p[3]:
                        kp[xx, yy] = (min(255, int(p[0] * fbr)), min(255, int(p[1] * fbr)), min(255, int(p[2] * fbr)), p[3])
        img = mp.remap(keyed.resize((192, 192), Image.NEAREST), pal_pal, exclude_outline=True)  # 整数 4x + 现役板 budget remap
        n_press = bright_edge_press(img, pal)                              # rev2 白边清除（白灰家族）
        if not c["no_outline"]:
            mp.add_outline(img)                                            # 统一重描边 1px（描边隔离）
        bb = img.getbbox()
        fw, fh = bb[2] - bb[0], bb[3] - bb[1]
        crop = img.crop(bb)
        if fh > 181:
            nw2 = max(1, fw * 181 // fh)
            crop = crop.resize((nw2, 181), Image.NEAREST)
            fw, fh = nw2, 181
            print(f"[warn] {name} 高度超 181，兜底缩放 -> {fw}x{fh}")
        canvas = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        canvas.alpha_composite(crop, (96 - fw // 2, 180 - fh))
        n_blob = blob_chain(canvas, c["flying"])
        n_press += bright_edge_press(canvas, pal)  # 收尾补压：cleanup 膨胀桥接像素产生于首轮 press 之后
        n_blob += blob_chain(canvas, c["flying"])  # 再收一轮：脚趾悬垂描边链 >3px 时一轮清不净（em02 实测 44/38/48px 残留）
        n_press += bright_edge_press(canvas, pal)  # 桥接像素若为白灰家族再补压
        stats.append({"frame": name, "bbox": [fw, fh], "edge_press": n_press, "blob_removed": n_blob})
        print(f"[post] {name} bbox={fw}x{fh} press={n_press} blob={n_blob}")
        if name == "idle":
            canvas.save(os.path.join(pdir, f"{mid}_{c['dir'].split('_', 1)[1]}_idle_01.png"))
        elif name.startswith("move"):
            moves[int(name[4:])] = canvas
        elif name.startswith("tel"):
            canvas.save(os.path.join(pdir, f"{mid}_{c['dir'].split('_', 1)[1]}_telegraph_{int(name[3:]):02d}.png"))
        elif name == "attack":
            canvas.save(os.path.join(pdir, f"{mid}_{c['dir'].split('_', 1)[1]}_attack_01.png"))
        elif name.startswith(("hurt", "death")):  # em01 补帧：hurt_01/death_01
            canvas.save(os.path.join(pdir, f"{mid}_{c['dir'].split('_', 1)[1]}_{name}.png"))
    assemble_move(moves, pdir, mid)
    with open(os.path.join(pdir, "post_stats.json"), "w", encoding="utf-8") as fp:
        json.dump({"palette_hex": ["#%02X%02X%02X" % cc for cc in pal], "frames": stats},
                  fp, ensure_ascii=False, indent=2)
    print("POST DONE")


def run_oldstrip(mid):
    """现役 deliver 帧复刻『只加规则』对照：strip+blob+cleanup+strip+blob，落 old_treated/。
    注意：旧帧无法回溯 raw，halo 吸收与白边压深均不适用（那两项在 B+ 新链 run_post 里）；
    旧帧的 mound 灰斑本体只能靠新帧替换根治，此处仅演示带内规则效果。"""
    c = CONF[mid]
    src = os.path.join(PROD, c["dir"], "animations")
    dst = os.path.join(ROOT, f"{mid}_preview", "old_treated")
    os.makedirs(dst, exist_ok=True)
    for f in sorted(os.listdir(src)):
        if not f.endswith(".png"):
            continue
        img = Image.open(os.path.join(src, f)).convert("RGBA")
        canvas = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        canvas.alpha_composite(img)
        blob_chain(canvas, c["flying"])
        canvas.save(os.path.join(dst, f))
        print("[oldstrip]", f)
    print("OLDSTRIP DONE")


# ---------- 对比图 ----------

def _font():
    try:
        return ImageFont.truetype("msyh.ttc", 15), ImageFont.truetype("msyh.ttc", 18)
    except Exception:
        return ImageFont.load_default(), ImageFont.load_default()


def _cell(img192, scale, label, fsmall, crop_bottom=None):
    s = scale
    src = img192 if crop_bottom is None else img192.crop((0, crop_bottom, 192, 192))
    cw, chh = src.size
    cell = Image.new("RGB", (cw * s + 8, chh * s + 24), (24, 27, 27))
    big = src.resize((cw * s, chh * s), Image.NEAREST)
    cell.paste(big, (4, 22), big)
    d = ImageDraw.Draw(cell)
    feet_y = (181 - (crop_bottom or 0)) * s
    d.line([(4, 22 + feet_y), (4 + cw * s, 22 + feet_y)], fill=(120, 130, 130), width=1)
    d.text((6, 3), label, fill=(190, 195, 185), font=fsmall)
    return cell


def run_compare(mid):
    c = CONF[mid]
    pdir = os.path.join(ROOT, f"{mid}_preview")
    fsmall, fbig = _font()
    old = Image.open(os.path.join(PROD, c["dir"], "animations", f"{mid}_{c['dir'].split('_', 1)[1]}_idle_01.png")).convert("RGBA")
    oldt = Image.open(os.path.join(pdir, "old_treated", f"{mid}_{c['dir'].split('_', 1)[1]}_idle_01.png")).convert("RGBA")
    new = Image.open(os.path.join(pdir, f"{mid}_{c['dir'].split('_', 1)[1]}_idle_01.png")).convert("RGBA")
    # 图1：idle 底部 36px 条带 4× 三联（现役 / 现役+规则 / 新管线）
    cells = [_cell(old, 4, "现役 idle（修改单证据状态）", fsmall, crop_bottom=145),
             _cell(oldt, 4, "现役 + 贴地色块清除规则", fsmall, crop_bottom=145),
             _cell(new, 4, "新管线 B+（整数链+锁板+白边+规则）", fsmall, crop_bottom=145)]
    W = sum(cl.width for cl in cells) + 16 * 4
    H = max(cl.height for cl in cells) + 52
    sheet = Image.new("RGB", (W, H), (16, 18, 18))
    d = ImageDraw.Draw(sheet)
    d.text((12, 8), f"{mid} idle 底部对比（4×，feet=y181 基线）— 修改单 34d58192 / rev2 8440fc6f", fill=(210, 215, 205), font=fbig)
    x = 16
    for cl in cells:
        sheet.paste(cl, (x, 44))
        x += cl.width + 16
    sheet.save(os.path.join(pdir, "compare_idle_bottom_4x.png"))
    # 图2：idle 整帧 1× 三联
    cells = [_cell(old, 1, "现役 idle", fsmall), _cell(oldt, 1, "现役+规则", fsmall), _cell(new, 1, "新管线 B+", fsmall)]
    W = sum(cl.width for cl in cells) + 16 * 4
    sheet = Image.new("RGB", (W, max(cl.height for cl in cells) + 52), (16, 18, 18))
    d = ImageDraw.Draw(sheet)
    d.text((12, 8), f"{mid} idle 整帧对比（1×）", fill=(210, 215, 205), font=fbig)
    x = 16
    for cl in cells:
        sheet.paste(cl, (x, 44))
        x += cl.width + 16
    sheet.save(os.path.join(pdir, "compare_idle_1x.png"))
    # 图3：move 六帧 1×（现役 / 新管线 两行）
    rows = []
    for tag, base in (("现役 move", os.path.join(PROD, c["dir"], "animations")),
                      ("新管线 move", pdir)):
        cells = [_cell(Image.open(os.path.join(base, f"{mid}_{c['dir'].split('_', 1)[1]}_move_{i:02d}.png")).convert("RGBA"),
                       1, f"{tag}_{i:02d}", fsmall) for i in range(1, 7)]
        rows.append(cells)
    W = max(sum(cl.width for cl in r) + 16 * 7 for r in rows)
    H = sum(max(cl.height for cl in r) for r in rows) + 16 * 3 + 52
    sheet = Image.new("RGB", (W, H), (16, 18, 18))
    d = ImageDraw.Draw(sheet)
    d.text((12, 8), f"{mid} move×6 对比（1×，SEQ {SEQ} + BOB {BOB}）", fill=(210, 215, 205), font=fbig)
    y = 44
    for r in rows:
        x = 16
        for cl in r:
            sheet.paste(cl, (x, y))
            x += cl.width + 16
        y += max(cl.height for cl in r) + 16
    sheet.save(os.path.join(pdir, "compare_move_1x.png"))
    # 图4：telegraph+attack 1×（现役 / 新管线 两行）
    rows = []
    for tag, base in (("现役", os.path.join(PROD, c["dir"], "animations")), ("新管线", pdir)):
        names = [f"{mid}_{c['dir'].split('_', 1)[1]}_telegraph_{i:02d}.png" for i in (1, 2, 3)] + \
                [f"{mid}_{c['dir'].split('_', 1)[1]}_attack_01.png"]
        cells = [_cell(Image.open(os.path.join(base, n)).convert("RGBA"), 1,
                       ("现役" if tag == "现役" else "新") + n.split(c['dir'].split('_', 1)[1])[1][:-4], fsmall)
                 for n in names]
        rows.append(cells)
    W = max(sum(cl.width for cl in r) + 16 * 5 for r in rows)
    H = sum(max(cl.height for cl in r) for r in rows) + 16 * 3 + 52
    sheet = Image.new("RGB", (W, H), (16, 18, 18))
    d = ImageDraw.Draw(sheet)
    d.text((12, 8), f"{mid} telegraph×3 + attack 对比（1×）", fill=(210, 215, 205), font=fbig)
    y = 44
    for r in rows:
        x = 16
        for cl in r:
            sheet.paste(cl, (x, y))
            x += cl.width + 16
        y += max(cl.height for cl in r) + 16
    sheet.save(os.path.join(pdir, "compare_tel_attack_1x.png"))
    # 图5（有 extra 帧时）：hurt/death 新旧对照（em01 蓝身断层换新验证）
    if c.get("extra"):
        short = c["dir"].split("_", 1)[1]
        rows = []
        for tag, base in (("现役(M0蓝身)", os.path.join(PROD, c["dir"], "animations")), ("新管线 B+", pdir)):
            names = [f"{mid}_{short}_hurt_01.png", f"{mid}_{short}_death_01.png"]
            cells = [_cell(Image.open(os.path.join(base, n)).convert("RGBA"), 1,
                           tag + n.split(short)[1][:-4], fsmall) for n in names]
            rows.append(cells)
        W = max(sum(cl.width for cl in r) + 16 * 3 for r in rows)
        H = sum(max(cl.height for cl in r) for r in rows) + 16 * 3 + 52
        sheet = Image.new("RGB", (W, H), (16, 18, 18))
        d = ImageDraw.Draw(sheet)
        d.text((12, 8), f"{mid} hurt/death 新旧对照（1×，蓝身断层换新）", fill=(210, 215, 205), font=fbig)
        y = 44
        for r in rows:
            x = 16
            for cl in r:
                sheet.paste(cl, (x, y))
                x += cl.width + 16
            y += max(cl.height for cl in r) + 16
        sheet.save(os.path.join(pdir, "compare_hurt_death_1x.png"))
    print("COMPARE DONE")


# ---------- verify ----------

def hist_of(img):
    cnt = Counter(p[:3] for p in img.getdata() if p[3] > 0)
    total = sum(cnt.values())
    return {c: n / total for c, n in cnt.items()}


def tvdist(h1, h2):
    keys = set(h1) | set(h2)
    return sum(abs(h1.get(k, 0) - h2.get(k, 0)) for k in keys) / 2


def run_verify(mid, subdir=None):
    c = CONF[mid]
    pdir = os.path.join(ROOT, f"{mid}_preview")
    scandir = os.path.join(pdir, subdir) if subdir else pdir
    res = {"mid": mid, "date": "2026-12-14", "chain": "B+ (768整数链+锁板+描边隔离+白边清除+贴地色块清除)",
           "scanned": os.path.relpath(scandir, ROOT)}
    frames = {}
    frame_prefix = f"{mid}_{c['dir'].split('_', 1)[1]}_"  # 只扫帧文件，跳过 compare/quick 等辅助图
    for f in sorted(os.listdir(scandir)):
        if not f.endswith(".png") or not f.startswith(frame_prefix):
            continue
        img = Image.open(os.path.join(scandir, f)).convert("RGBA")
        px = img.load()
        w, h = img.size
        bb = img.getbbox()
        below = sum(1 for y in range(181, h) for x in range(w) if px[x, y][3] > 0)
        # bright_edge_px：与透明相邻的不透明像素中「白灰家族」（RGB 和>350 且 max-min<40）者（rev2 验收口径，
        # 饱和亮色如 em04 橙不算白边）
        edge_bright = 0
        for y in range(h):
            for x in range(w):
                p = px[x, y]
                if p[3] == 0 or p[0] + p[1] + p[2] <= 350 or max(p[:3]) - min(p[:3]) >= 40:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    q = px[nx, ny] if 0 <= nx < w and 0 <= ny < h else (0, 0, 0, 0)
                    if q[3] == 0:
                        edge_bright += 1
                        break
        res.setdefault("frames", {})[f] = {
            "below181": below, "bright_edge_px": edge_bright,
            "ground_blob_px": detect_blob_px(img, c["flying"]),
            "bbox_wh": [bb[2] - bb[0], bb[3] - bb[1]],
            "colors": len({p[:3] for p in img.getdata() if p[3] > 0}),
        }
        frames[f] = img
    idle_name = f"{mid}_{c['dir'].split('_', 1)[1]}_idle_01.png"
    if idle_name in frames:
        idle_h = hist_of(frames[idle_name])
        res["idle_tvdist_vs_prod"] = round(tvdist(idle_h, hist_of(Image.open(os.path.join(PROD, c["dir"], "animations", idle_name)).convert("RGBA"))), 4)
    with open(os.path.join(pdir, ("verify_%s.json" % subdir) if subdir else "verify.json"), "w", encoding="utf-8") as fp:
        json.dump(res, fp, ensure_ascii=False, indent=2)
    # old_treated=现役帧只做 blob 复刻演示，不走压深（新链步骤），bright_edge 只记录不判异常
    strict_edge = subdir != "old_treated"
    bad = {f: v for f, v in res["frames"].items()
           if v["below181"] or v["ground_blob_px"] or (strict_edge and v["bright_edge_px"])}
    print(f"[verify] 帧数={len(res['frames'])} 异常帧={len(bad)}")
    for f, v in bad.items():
        print("   ", f, v)
    print("VERIFY DONE")


if __name__ == "__main__":
    global MID
    MID = "em04"
    args = sys.argv[1:]
    if "--mid" in args:
        i = args.index("--mid")
        MID = args[i + 1]
        args = args[:i] + args[i + 2:]
    cmd = args[0] if args else "all"
    sub = args[1] if len(args) > 1 else None
    c = CONF[MID]
    pdir = os.path.join(ROOT, f"{MID}_preview")
    os.makedirs(pdir, exist_ok=True)
    if cmd in ("gen", "all"):
        run_gen(MID)
    if cmd in ("post", "all"):
        run_post(MID)
    if cmd in ("oldstrip", "all"):
        run_oldstrip(MID)
    if cmd in ("compare", "all"):
        run_compare(MID)
    if cmd in ("verify", "all"):
        run_verify(MID, sub)
    print("FULL RERUN DONE")

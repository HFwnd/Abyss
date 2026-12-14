# 试验单 9932244f（2026-12-11）：像素化管线修正 A/B 试验（单怪 em01）
# A 组 = 现行 1024 管线：原样复用 monster_anim_post.process_frame（非整数归一化缩放 + 逐帧 remap 至 P[em01]）
# B 组 = 修正链：768 整数 4x NN + 调色板锁定（从现役 idle 键帧提取、描边色隔离）+ 统一重描边
# 仅试验：产物只落 assets\enemies\_review\pixel_pipeline_ab\，现役 assets 只读。
# 用法: python pixel_ab_experiment.py gen|post|compare|verify|all
import os, sys, json, time, math
import urllib.request, urllib.parse
import uuid
from collections import Counter
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, r"D:\Abyss\tools")
import monster_anim_post as mp  # 复用 key_cc/remap/add_outline/strip_ground_shadow/cleanup_small_cc/process_frame

COMFY = "http://127.0.0.1:8188"
CKPT = "waiIllustriousSDXL_v170.safetensors"
ROOT = r"D:\Abyss\assets\enemies\_review\pixel_pipeline_ab"
RAW_A = os.path.join(ROOT, "raw_A")
RAW_B = os.path.join(ROOT, "raw_B")
OUT_A = os.path.join(ROOT, "A")
OUT_B = os.path.join(ROOT, "B")
ANCHOR_DIR = os.path.join(ROOT, "anchor_B")
for d in (RAW_A, RAW_B, OUT_A, OUT_B, ANCHOR_DIR):
    os.makedirs(d, exist_ok=True)

PROD_IDLE = r"D:\Abyss\assets\enemies\em01_hound\animations\em01_hound_idle_01.png"
BASE_RAW = mp.CFG["em01"]["base_raw"]
OUTLINE = mp.OUTLINE

# 提示词与 monster_anim_gen_2a.ps1 的 em01 表逐字一致（Prefix/Neg 含 12-08 追加的地面阴影负向词）
PREFIX = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset"
NEG = "multiple creatures, two creatures, sprite sheet, split view, text, letters, labels, lines, divider, human, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark, bright saturated colors, plastic highlight, pure black body, white highlights, no ground shadow, no ground crack, no ground line"
DESC = "gaunt demonic hound, emaciated ribcage, bone spikes on spine, charcoal black fur, glowing red eyes only"
IDLE_POS = "standing idle alert stance, four legs planted, head level, tail still"
MOVES = [
    "four-legged run cycle mid-stride, left foreleg and right hindleg reaching forward, body slightly bobbing",
    "four-legged run cycle mid-stride, right foreleg and left hindleg reaching forward, body slightly bobbing",
    "four-legged gallop mid-bound, all four legs gathered under the body, back slightly arched",
    "four-legged gallop full extension, front legs stretched far forward, hind legs stretched far back",
]
# 帧表：(帧名, 正向追加, denoise, 固定 seed)。idle 用需求单 §7 img2img 低重绘档 0.30，move 与现行 ps1 一致 0.55。
FRAMES = [
    ("em01_idle_01", IDLE_POS, 0.30, 20261211),
    ("em01_move01", MOVES[0], 0.55, 20261212),
    ("em01_move02", MOVES[1], 0.55, 20261213),
    ("em01_move03", MOVES[2], 0.55, 20261214),
    ("em01_move04", MOVES[3], 0.55, 20261215),
]
GEN_LOG = os.path.join(ROOT, "gen_log.json")
SEQ = [1, 2, 3, 4, 3, 2]   # 六帧循环装配（现行 assemble 口径）
BOB = [0, -1, -2, -1, 0, -1]


# ---------- ComfyUI API ----------

def comfy_upload(path, name):
    # multipart 上传，返回服务端确认的文件名
    b = uuid.uuid4().hex[:16]
    with open(path, "rb") as f:
        data = f.read()
    body = (
        f"--{b}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{name}\"\r\n"
        f"Content-Type: image/png\r\n\r\n"
    ).encode() + data + (
        f"\r\n--{b}\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n--{b}--\r\n"
    ).encode()
    req = urllib.request.Request(
        f"{COMFY}/upload/image", data=body,
        headers={"Content-Type": f"multipart/form-data; boundary={b}"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)["name"]


def comfy_submit(image_name, pos, seed, dn, prefix):
    # 工作流结构与 monster_anim_gen_2a.ps1 的 Submit 完全一致（API 格式）
    wf = {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"text": f"{PREFIX} , {DESC} , {pos}", "clip": ["1", 1]}},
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
    # 轮询 history 直到 success，返回 (filename, subfolder)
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


# ---------- B 组锚定底图 ----------

def build_anchor():
    # f = min(现役idle宽*4/base宽, 现役idle高*4/base高)：出 768 图经整数 4x 后主体尺度直接落位，无需二次缩放
    base = Image.open(BASE_RAW).convert("RGBA")
    keyed = mp.key_cc(BASE_RAW)
    bb = keyed.getbbox()
    bw, bh = bb[2] - bb[0], bb[3] - bb[1]
    prod = Image.open(PROD_IDLE).convert("RGBA")
    pb = prod.getbbox()
    pw, ph = pb[2] - pb[0], pb[3] - pb[1]
    f = min(pw * 4 / bw, ph * 4 / bh)
    nw, nh = round(base.width * f), round(base.height * f)
    rs = base.resize((nw, nh), Image.LANCZOS)
    # 背景色取 base_raw 四角中位（key_cc 同源的平地灰）
    corners = [base.getpixel(p)[:3] for p in ((2, 2), (base.width - 3, 2), (2, base.height - 3), (base.width - 3, base.height - 3))]
    corners.sort(key=lambda c: sum(c))
    bg = corners[1]
    canvas = Image.new("RGBA", (768, 768), (*bg, 255))
    if nw > 768 or nh > 768:
        # 居中裁到 768（主体宽高 <= 724，裁边不会伤主体，仅去多余背景）
        x0, y0 = (nw - 768) // 2, (nh - 768) // 2
        rs = rs.crop((x0, y0, x0 + 768, y0 + 768))
        canvas = rs
    else:
        canvas.alpha_composite(rs, ((768 - nw) // 2, (768 - nh) // 2))
    dst = os.path.join(ANCHOR_DIR, "anchor_768.png")
    canvas.convert("RGB").save(dst)
    meta = {"base_raw": BASE_RAW, "base_bbox": [bw, bh], "prod_idle_bbox": [pw, ph],
            "f": round(f, 6), "resized": [nw, nh], "pad_mode": "crop" if (nw > 768 or nh > 768) else "center-pad",
            "bg": list(bg), "expected_subject_at_768": [pw * 4, ph * 4]}
    with open(os.path.join(ANCHOR_DIR, "anchor_meta.json"), "w", encoding="utf-8") as fp:
        json.dump(meta, fp, ensure_ascii=False, indent=2)
    print("[anchor] f =", meta["f"], "resized =", meta["resized"], meta["pad_mode"])
    return dst


# ---------- gen ----------

def run_gen():
    for p in (BASE_RAW, PROD_IDLE):
        if not os.path.exists(p):
            raise SystemExit(f"前置文件缺失: {p}")
    anchor_path = build_anchor()
    log = {"model": CKPT, "steps": 30, "cfg": 6.5, "sampler": "dpmpp_2m", "scheduler": "karras",
           "prompt_prefix": PREFIX, "negative": NEG, "frames": []}
    name_a = comfy_upload(BASE_RAW, "ab_base_em01_1024.png")
    name_b = comfy_upload(anchor_path, "ab_anchor_em01_768.png")
    print("[upload] A base:", name_a, "| B anchor:", name_b)
    for name, pos, dn, seed in FRAMES:
        for group, imgname, rawdir, size in (("A", name_a, RAW_A, 1024), ("B", name_b, RAW_B, 768)):
            t0 = time.perf_counter()
            pid = comfy_submit(imgname, pos, seed, dn, f"abyss_ab/{group}_{name}")
            fn, sub = comfy_fetch(pid)
            data = comfy_view(fn, sub)
            dst = os.path.join(rawdir, f"{name}_raw.png")
            with open(dst, "wb") as fp:
                fp.write(data)
            dt = time.perf_counter() - t0
            log["frames"].append({"group": group, "name": name, "seed": seed, "denoise": dn,
                                  "size": size, "seconds": round(dt, 1), "file": dst})
            print(f"[gen] {group}/{name} seed={seed} dn={dn} {dt:.1f}s")
    with open(GEN_LOG, "w", encoding="utf-8") as fp:
        json.dump(log, fp, ensure_ascii=False, indent=2)
    print("GEN DONE:", len(log["frames"]), "frames")


# ---------- post ----------

def assemble_move(frame_map, outdir):
    # 六帧循环 = 现行 SEQ/BOB 装配（与 monster_anim_assemble.build_move 同口径）
    for i, seq in enumerate(SEQ, 1):
        img = frame_map[seq]
        canvas = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        canvas.alpha_composite(img, (0, BOB[i - 1]))
        canvas.save(os.path.join(outdir, f"em01_hound_move_{i:02d}.png"))


def run_post_a():
    # A 组：现行管线原样（process_frame 内含 key->remap->归一化缩放->落位->strip->cleanup->补 strip）
    moves = {}
    for name, _, _, _ in FRAMES:
        canvas = mp.process_frame(os.path.join(RAW_A, f"{name}_raw.png"), "em01")
        if "idle" in name:
            canvas.save(os.path.join(OUT_A, "em01_hound_idle_01.png"))
        else:
            moves[int(name[-2:])] = canvas
        print("[post A]", name)
    assemble_move(moves, OUT_A)


def locked_palette():
    # 主调色板：从已验收 idle 键帧按出现频次提取，候选排除描边色 #1A1A20（描边不参与聚类）。
    # 近重复色合并（manhattan<12 归到更高频色）：NN 缩放残留的 #000000/#000001 类碎色不占席位，
    # 否则身体炭灰暗部会被吸成死黑，偏离现役观感（锚定连续性验收项 6）。
    prod = Image.open(PROD_IDLE).convert("RGBA")
    cnt = Counter(p[:3] for p in prod.getdata() if p[3] > 0 and p[:3] != OUTLINE)
    merged = {}
    for c, n in cnt.most_common():
        hit = None
        for m in merged:
            if abs(c[0]-m[0]) + abs(c[1]-m[1]) + abs(c[2]-m[2]) < 12:
                hit = m
                break
        if hit is None:
            merged[c] = [c, n]
        else:
            merged[hit][1] += n
    pal = [m for m, _ in sorted(merged.values(), key=lambda kv: -kv[1])[:16]]
    return pal


def remap_locked(img, pal):
    # 纯最近邻映射到锁定主板（无 budget），透明像素保持透明
    px = img.load()
    w, h = img.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            best, bd = pal[0], 10 ** 9
            for c in pal:
                d = (r - c[0]) ** 2 + (g - c[1]) ** 2 + (b - c[2]) ** 2
                if d < bd:
                    bd, best = d, c
            op[x, y] = (*best, 255)
    return out


def run_post_b():
    pal = locked_palette()
    with open(os.path.join(ROOT, "palette_locked.json"), "w", encoding="utf-8") as fp:
        json.dump({"source": PROD_IDLE, "colors": [list(c) for c in pal],
                   "hex": ["#%02X%02X%02X" % c for c in pal]}, fp, ensure_ascii=False, indent=2)
    print("[palette] locked", len(pal), "colors:", ", ".join("#%02X%02X%02X" % c for c in pal))
    moves = {}
    for name, _, _, _ in FRAMES:
        keyed = mp.key_cc(os.path.join(RAW_B, f"{name}_raw.png"))      # 768 抠底（二值 alpha）
        down = keyed.resize((192, 192), Image.NEAREST)                 # 全画布整数 4x，每像素恰对应一个 4x4 源块
        img = remap_locked(down, pal)                                  # 锁定主板量化（描边色不在候选内）
        mp.add_outline(img)                                            # 统一重描边 1px
        bb = img.getbbox()
        fw, fh = bb[2] - bb[0], bb[3] - bb[1]
        crop = img.crop(bb)
        if fh > 181:  # 兜底（锚定数学下不应触发，触发则记录）
            nw2 = max(1, fw * 181 // fh)
            crop = crop.resize((nw2, 181), Image.NEAREST)
            fw, fh = nw2, 181
            print(f"[warn] {name} 高度超 181，兜底缩放 -> {fw}x{fh}")
        canvas = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        canvas.alpha_composite(crop, (96 - fw // 2, 180 - fh))         # feet=180 落位，纯平移不重采样
        mp.strip_ground_shadow(canvas, False)                          # 几何判据照常
        mp.cleanup_small_cc(canvas, False)
        mp.strip_ground_shadow(canvas, False)                          # 幂等补剥（cleanup 膨胀桥接后收尾）
        if "idle" in name:
            canvas.save(os.path.join(OUT_B, "em01_hound_idle_01.png"))
        else:
            moves[int(name[-2:])] = canvas
        print("[post B]", name, f"bbox={fw}x{fh}")
    assemble_move(moves, OUT_B)


# ---------- compare ----------

def _font():
    try:
        return ImageFont.truetype("consola.ttf", 14), ImageFont.truetype("msyh.ttc", 16)
    except Exception:
        return ImageFont.load_default(), ImageFont.load_default()


def panel(img192, scale, label, fsmall):
    # 单格：深底 + 4x 帧贴图 + feet 基线 + 标签
    s = scale
    cell = Image.new("RGB", (192 * s, 192 * s + 26), (24, 27, 27))
    big = img192.resize((192 * s, 192 * s), Image.NEAREST)
    cell.paste(big, (0, 26), big)
    d = ImageDraw.Draw(cell)
    d.line([(0, 26 + 181 * s), (192 * s, 26 + 181 * s)], fill=(90, 100, 100), width=1)
    d.text((4, 4), label, fill=(190, 195, 185), font=fsmall)
    return cell


def run_compare():
    fsmall, fmid = _font()
    prod = Image.open(PROD_IDLE).convert("RGBA")
    a_idle = Image.open(os.path.join(OUT_A, "em01_hound_idle_01.png")).convert("RGBA")
    b_idle = Image.open(os.path.join(OUT_B, "em01_hound_idle_01.png")).convert("RGBA")
    # idle 三联 4x：现役 / A / B
    cells = [panel(prod, 4, "PROD current (assets idle_01)", fsmall),
             panel(a_idle, 4, "A: current 1024 chain", fsmall),
             panel(b_idle, 4, "B: fixed 768 chain", fsmall)]
    W = sum(c.width for c in cells) + 16 * (len(cells) + 1)
    H = max(c.height for c in cells) + 46
    sheet = Image.new("RGB", (W, H), (16, 18, 18))
    d = ImageDraw.Draw(sheet)
    d.text((12, 8), "em01 idle A/B compare (4x, feet line y=181) - trial 9932244f 2026-12-11", fill=(210, 215, 205), font=fmid)
    x = 16
    for c in cells:
        sheet.paste(c, (x, 40))
        x += c.width + 16
    sheet.save(os.path.join(ROOT, "compare_idle_4x.png"))
    # move 六帧条：A/B 各一行，4x 与 1x 各一张
    for tag, scale, fname in (("4x", 4, "compare_move_4x.png"), ("1x", 1, "compare_move_1x.png")):
        rows = []
        for g, od in (("A", OUT_A), ("B", OUT_B)):
            cells = [panel(Image.open(os.path.join(od, f"em01_hound_move_{i:02d}.png")).convert("RGBA"),
                           scale, f"{g} move_{i:02d}", fsmall) for i in range(1, 7)]
            rows.append(cells)
        W = max(sum(c.width for c in r) + 16 * 7 for r in rows)
        H = sum(max(c.height for c in r) for r in rows) + 16 * 3 + 46
        sheet = Image.new("RGB", (W, H), (16, 18, 18))
        d = ImageDraw.Draw(sheet)
        d.text((12, 8), f"em01 move x6 A/B compare ({tag}, SEQ [1,2,3,4,3,2] + BOB) - trial 9932244f", fill=(210, 215, 205), font=fmid)
        y = 40
        for r in rows:
            x = 16
            for c in r:
                sheet.paste(c, (x, y))
                x += c.width + 16
            y += max(c.height for c in r) + 16
        sheet.save(os.path.join(ROOT, fname))
    print("[compare] idle/move 对比图已出")


# ---------- verify（自动可测的验收项） ----------

def cc_count(px, w, h):
    seen = bytearray(w * h)
    n = 0
    for sy in range(h):
        for sx in range(w):
            i = sy * w + sx
            if seen[i] or px[sx, sy][3] == 0:
                continue
            n += 1
            seen[i] = 1
            dq = [(sx, sy)]
            while dq:
                x, y = dq.pop()
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    j = ny * w + nx
                    if 0 <= nx < w and 0 <= ny < h and not seen[j] and px[nx, ny][3] > 0:
                        seen[j] = 1
                        dq.append((nx, ny))
    return n


def hist_of(img):
    cnt = Counter(p[:3] for p in img.getdata() if p[3] > 0)
    total = sum(cnt.values())
    return {c: n / total for c, n in cnt.items()}


def tvdist(h1, h2):
    keys = set(h1) | set(h2)
    return sum(abs(h1.get(k, 0) - h2.get(k, 0)) for k in keys) / 2


def outline_clusters(px, w, h):
    # 内部描边色聚类分析：正常孔洞/缝隙描边是小簇（≤7px），暗带事故是大连通簇（≥8px 拉长条带）
    pts = [(x, y) for y in range(h) for x in range(w)
           if px[x, y][3] > 0 and px[x, y][:3] == OUTLINE]
    interior = set()
    for x, y in pts:
        solid = True
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                nx, ny = x + dx, y + dy
                q = px[nx, ny] if 0 <= nx < w and 0 <= ny < h else (0, 0, 0, 0)
                if q[3] == 0:
                    solid = False
                    break
            if not solid:
                break
        if solid:
            interior.add((x, y))
    seen = set()
    sizes = []
    for s in interior:
        if s in seen:
            continue
        comp = [s]
        seen.add(s)
        dq = [s]
        while dq:
            x, y = dq.pop()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    n = (x + dx, y + dy)
                    if n in interior and n not in seen:
                        seen.add(n)
                        comp.append(n)
                        dq.append(n)
        sizes.append(len(comp))
    return {"interior_outline_px": len(interior), "clusters": len(sizes),
            "max_cluster": max(sizes) if sizes else 0,
            "accident_clusters_ge8": sum(1 for s in sizes if s >= 8)}


def verify_group(gdir, tag, res):
    files = sorted(f for f in os.listdir(gdir) if f.endswith(".png"))
    per = {}
    for f in files:
        img = Image.open(os.path.join(gdir, f)).convert("RGBA")
        px = img.load()
        w, h = img.size
        below = sum(1 for y in range(181, h) for x in range(w) if px[x, y][3] > 0)
        comps = cc_count(px, w, h)
        bb = img.getbbox()
        oc = outline_clusters(px, w, h)
        per[f] = {"below181": below, "cc_count": comps, "bbox_wh": [bb[2] - bb[0], bb[3] - bb[1]],
                  "unique_colors": len({p[:3] for p in img.getdata() if p[3] > 0}), **oc}
    mv = [f"em01_hound_move_{i:02d}.png" for i in range(1, 7)]
    hists = {f: hist_of(Image.open(os.path.join(gdir, f)).convert("RGBA")) for f in mv}
    cons = {f: round(tvdist(hists["em01_hound_move_01.png"], hists[f]), 4) for f in mv[1:]}
    idle_h = hist_of(Image.open(os.path.join(gdir, "em01_hound_idle_01.png")).convert("RGBA"))
    res[tag] = {"frames": per, "move_hist_tvdist_vs_move01": cons,
                "idle_palette": ["#%02X%02X%02X" % c for c in sorted(idle_h, key=idle_h.get, reverse=True)]}
    bad = {f: v for f, v in per.items()
           if v["below181"] or v["cc_count"] > 1 or v["accident_clusters_ge8"]}
    print(f"[verify {tag}] frames={len(per)} 异常帧={len(bad)}")
    for f, v in bad.items():
        print("   ", f, v)


def run_verify():
    res = {"trial": "9932244f", "date": "2026-12-11", "prod_idle": PROD_IDLE}
    verify_group(OUT_A, "A_current_1024", res)
    verify_group(OUT_B, "B_fixed_768", res)
    prod_h = hist_of(Image.open(PROD_IDLE).convert("RGBA"))
    for tag, gdir in (("A_current_1024", OUT_A), ("B_fixed_768", OUT_B)):
        idle_h = hist_of(Image.open(os.path.join(gdir, "em01_hound_idle_01.png")).convert("RGBA"))
        res[tag]["idle_tvdist_vs_prod"] = round(tvdist(idle_h, prod_h), 4)
    with open(os.path.join(ROOT, "verify.json"), "w", encoding="utf-8") as fp:
        json.dump(res, fp, ensure_ascii=False, indent=2)
    print("VERIFY DONE -> verify.json")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "all"
    if cmd in ("gen", "all"):
        run_gen()
    if cmd in ("post", "all"):
        run_post_a()
        run_post_b()
    if cmd in ("compare", "all"):
        run_compare()
    if cmd in ("verify", "all"):
        run_verify()
    print("PIXEL AB DONE")

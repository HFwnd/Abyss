# -*- coding: utf-8 -*-
# 全量重跑批落位（2026-12-14，开工声明 39040a9a，EM04 先行复核 c4fcb309 已过，主人全量放行）：
#   ① 现役 animations/*.png 整目录备份 → _review/m1_full_rerun/prod_backup/<dir>/
#   ② 预览帧拷入现役 animations（帧名与现役一致，原地替换；em01 含 hurt_01/death_01 蓝身换新）
#   ③ manifest×6 更新为 v3 口径（display_name/source/note；fps/loop/文件清单不变）
#   ④ 自查：manifest 引用文件全部存在 + 逐怪帧数
# 用法: python promote_full_rerun.py [--dry]   # --dry 只打印不动文件
import json, os, shutil, sys

EN = r"D:\Abyss\assets\enemies"
ROOT = os.path.join(EN, "_review", "m1_full_rerun")
DIRS = ["em01_hound", "em02_bone_archer", "em03_soul_bat",
        "em04_iron_guard", "em05_plague_bug", "em06_soul_priest"]
FLYING = {"em03_soul_bat"}

DRY = "--dry" in sys.argv

SOURCE_V3 = ("ComfyUI waiIllustriousSDXL_v170; B+ 链（tools/monster_full_rerun.py）："
             "768 整数 4×（anchor f 见 _review/m1_full_rerun/<mid>_anchor/anchor_meta.json）img2img "
             "steps30 cfg6.5 dpmpp_2m/karras + key_cc_halo(absorb=140) + 现役验收板 P[mid] budget remap "
             "+ 白灰边缘压深(8440fc6f rev2) + 1px 描边 #1A1A20（em03 无描边）"
             "+ 贴地色块清除六规则(34d58192) + 2026-12-08 shadow-strip；seed 固定逐帧记录（gen_log.json）；"
             "2026-12-14 全量重跑批（开工声明 39040a9a，EM04 先行复核 c4fcb309）")
NOTE_V3 = ("M1 v3：B+ 链全量重制（em01 另含 hurt/death 补帧替换 M0 蓝身旧帧）；"
           "旧版整目录备份 assets/enemies/_review/m1_full_rerun/prod_backup/。")


def load(p):
    with open(p, "r", encoding="utf-8-sig") as f:  # em02–em06 manifest 由 ConvertTo-Json 生成带 BOM
        return json.load(f)


def save(p, d):
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write("\n")


total_copied = 0
for d in DIRS:
    mid = d.split("_")[0]
    ap = os.path.join(EN, d, "animations")
    pdir = os.path.join(ROOT, f"{mid}_preview")
    if not os.path.isdir(pdir):
        raise SystemExit(f"[abort] 预览目录不存在：{pdir}（gen/post 未完成？）")
    bak = os.path.join(ROOT, "prod_backup", d)
    frames = [f for f in os.listdir(pdir)
              if f.endswith(".png") and f.startswith(d + "_")]
    if DRY:
        print(f"[dry] {d}: preview 帧 {len(frames)} 张")
        continue
    os.makedirs(bak, exist_ok=True)
    n_bak = 0
    for f in os.listdir(ap):
        if f.endswith(".png"):
            shutil.copy2(os.path.join(ap, f), os.path.join(bak, f))
            n_bak += 1
    n_new = 0
    for f in frames:
        shutil.copy2(os.path.join(pdir, f), os.path.join(ap, f))
        n_new += 1
    total_copied += n_new
    mpath = os.path.join(ap, "manifest.json")
    m = load(mpath)
    base = (m.get("display_name") or d).split("（")[0].strip() or d
    m["display_name"] = f"{base}（M1 正式版 v3：B+ 链全量重制）"
    m["source"] = SOURCE_V3
    m["note"] = NOTE_V3
    save(mpath, m)
    missing = [f for a in m["animations"].values() for f in a["files"]
               if not os.path.exists(os.path.join(ap, f))]
    total = sum(len(a["files"]) for a in m["animations"].values())
    print(f"{d}: 备份 {n_bak} 张 -> 换新 {n_new} 张 | manifest anims={list(m['animations'])} "
          f"files={total} missing={missing}")
print(f"PROMOTE DONE（共换新 {total_copied} 帧）" if not DRY else "DRY RUN DONE")

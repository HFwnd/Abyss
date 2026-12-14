# legacy 工具（旧 Shaia 换装流程）

这里的脚本实现的是**旧方案**：以 Shaia 裁切帧为底图，逐帧局部重绘服装、武器与配色。

2026-11-04 起，主角外观改用新生成角色图（`front_fu_v01` / `front_ling_v01`），Shaia 只提供动作参考，见 `docs/美术资料合集_v1.md` 第 2 部分（主角改造方案，2026-11-25 七份美术文档并入合集）。因此本目录的脚本不再作为主线流程使用，只保留作参考与历史记录。

| 文件 | 作用 | 与新方案的关系 |
|---|---|---|
| `build_comfy_inpaint_workflow.py` | 生成 ComfyUI 局部重绘工作流 | 输入是 Shaia 帧，需重写 |
| `prepare_ai_keyframes.py` | 把 Shaia 关键帧整理给 ComfyUI | 输入是 Shaia 帧，需重写 |
| `gen_ai_keyframes.py` | 关键帧生成 → 后处理 → 体检流水线 | 同上；后处理思路可复用 |
| `make_body_mask.py` | 从整身遮罩挖掉头部 | 遮罩策略可复用，基线要换 |
| `make_weapon_mask.py` | 反解武器区并向外扩张 | 同上 |
| `recolor_armor.py` | 把暖色甲压暗转冷 | 只服务旧红甲，新方案不用 |
| `recolor_batch.py` | 批量换色 | 同上 |

仍留在 `tools/` 的脚本：

- `crop_shaia.py`、`build_anim_map.py`、`preview_shaia.py`：动作参考仍需要。
- `post_ai_frame.py`、`check_ai_frame.py`：后处理与体检逻辑可复用到新流程。
- `check_frames.py`：通用帧检查。

## 运行

从项目根运行，例如：

```bash
python tools/legacy/gen_ai_keyframes.py --help
python tools/legacy/prepare_ai_keyframes.py
```

`prepare_ai_keyframes.py` 已按新目录层级把仓库根改为 `parents[2]`；`gen_ai_keyframes.py` 会把 `tools/` 加进 `sys.path`，以便导入仍留在该目录的 `post_ai_frame.py` 与 `check_ai_frame.py`。

旧的《AI改造流程_v1.md》已从工作区删除，需要时可用：

```bash
git show 25a85cb:docs/AI改造流程_v1.md
```

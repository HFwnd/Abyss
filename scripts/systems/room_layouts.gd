# M1 房间模板几何布局（《房间模板玩法层定义 v1》§2–§3）。
# 纯静态数据：每模板的尺寸、出入口、平台、地面缺口、刷新点打点（EmptyMarker 的程序态）。
# 坐标单位 = tile（TILE=32px）；1 屏 = 1920×1080 = 60×34 tiles。
# 地形 tile 与视觉表现先沿用 act1_moss_ruins 占位（美术 A5 另行交付，布局口径不变）。
#
# 刷新点 Marker 字段：
#   pos      : Vector2i(col, row)——敌人脚底出生 tile（平台行 = 平台面所在行）
#   kind     : &"ground" 地面 / &"high" 制高点（melee_ok=true 时近战可占）/ &"hover" 悬空点
#              / &"far" 远端（召唤首选）/ &"interact" 交互锚点 / &"npc" 商店 NPC / &"altar" 祭坛 / &"boss" Boss 登场
#   hover    : 飞行怪（EM03）优先占用的悬空点（出生时由 EnemyRegistry 抬升）
#   melee_ok : 近战可占（v0.66 准入规则：高台仅当台面距可达地面 ≤4 tile——敌人走落可出——
#              才允许 melee_ok=true，否则近战怪困死台上导致波次永不清空）
#   layer    : T 档分层（0=下层 1=上层；仅 T 档模板使用）
#
# 精英登场位（elite_stage）不计入「刷新点数」：定义 §3 规定 L 档精英演出位在场地远端中央，
# 与普通刷新点分离，仅在波次含精英成员时使用。
class_name RoomLayouts
extends RefCounted

const TILE := 32
## 每屏 tile 数（1920×1080 / 32）。
const SCREEN_COLS := 60
const SCREEN_ROWS := 34
## 地面顶面所在行（地面从该行填到房底）。
const GROUND_S := 30
const GROUND_L := 64

## 12 个模板布局。键与 RoomTemplatePool.TEMPLATES 一致。
const LAYOUTS := {
	&"S-01": {
		"cols": 60, "rows": 34, "ground": GROUND_S,
		"entry": &"left", "exit": &"right",
		"platforms": [],
		"markers": [
			{"pos": Vector2i(14, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(30, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(46, GROUND_S), "kind": &"ground"},
		],
	},
	&"S-02": {
		"cols": 60, "rows": 34, "ground": GROUND_S,
		"entry": &"left", "exit": &"right",
		"platforms": [[8, 52, 27]],
		"markers": [
			{"pos": Vector2i(12, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(30, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(48, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(30, 27), "kind": &"high", "melee_ok": true},
		],
	},
	&"S-03": {
		# 事件/宝藏房：无战斗；中央交互锚点（事件台 + 宝箱），出口在下通道。
		"cols": 60, "rows": 34, "ground": GROUND_S,
		"entry": &"left", "exit": &"down",
		"platforms": [],
		"floor_gaps": [[44, 46]],
		"anchors": [
			{"pos": Vector2i(24, GROUND_S), "kind": &"interact", "anchor_id": &"event"},
			{"pos": Vector2i(34, GROUND_S), "kind": &"interact", "anchor_id": &"treasure"},
		],
		"markers": [],
	},
	&"M-01": {
		"cols": 120, "rows": 34, "ground": GROUND_S,
		"entry": &"left", "exit": &"right",
		"platforms": [[30, 40, 28], [78, 88, 28]],
		"markers": [
			{"pos": Vector2i(18, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(44, GROUND_S), "kind": &"ground", "hover": true},
			{"pos": Vector2i(72, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(100, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(35, 28), "kind": &"high", "melee_ok": true},
			{"pos": Vector2i(83, 28), "kind": &"high", "melee_ok": true},
		],
	},
	&"M-02": {
		# 中央制高高台（高 4 tiles、宽 4 tiles）+ 侧翼小台。
		"cols": 120, "rows": 34, "ground": GROUND_S,
		"entry": &"left", "exit": &"right",
		"platforms": [[58, 62, 26], [50, 53, 28]],
		"markers": [
			{"pos": Vector2i(16, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(40, GROUND_S), "kind": &"ground", "hover": true},
			{"pos": Vector2i(76, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(102, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(59, 26), "kind": &"high"},
			{"pos": Vector2i(61, 26), "kind": &"high"},
			{"pos": Vector2i(51, 28), "kind": &"high", "melee_ok": true},
		],
	},
	&"M-03": {
		# 爬升段：右侧阶梯升向右上出口（出口=上）。
		"cols": 120, "rows": 34, "ground": GROUND_S,
		"entry": &"left", "exit": &"up",
		"platforms": [[88, 96, 26], [98, 106, 22], [108, 116, 18]],
		"markers": [
			{"pos": Vector2i(14, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(34, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(54, GROUND_S), "kind": &"ground", "hover": true},
			{"pos": Vector2i(74, GROUND_S), "kind": &"ground"},
			{"pos": Vector2i(92, 26), "kind": &"high", "melee_ok": true},
			{"pos": Vector2i(112, 18), "kind": &"high", "melee_ok": true},
		],
	},
	&"T-01": {
		# 上入下出垂直房：顶棚入口缺口落下，中层通长台两层交火，底部出口缺口。
		"cols": 60, "rows": 68, "ground": GROUND_L,
		"entry": &"top", "exit": &"down",
		"platforms": [],
		"mid_floor": {"cols": [0, 59], "row": 32, "gaps": [[12, 14], [44, 46]]},
		"ceiling_gaps": [[28, 31]],
		"floor_gaps": [[28, 31]],
		"markers": [
			{"pos": Vector2i(18, 32), "kind": &"ground", "layer": 1},
			{"pos": Vector2i(40, 32), "kind": &"ground", "layer": 1, "hover": true},
			{"pos": Vector2i(20, GROUND_L), "kind": &"ground", "layer": 0},
			{"pos": Vector2i(38, GROUND_L), "kind": &"ground", "layer": 0},
		],
	},
	&"T-02": {
		# 跳跃挑战：断台与浮台阶梯，出口右。
		"cols": 60, "rows": 68, "ground": GROUND_L,
		"entry": &"left", "exit": &"right",
		"platforms": [[6, 12, 60], [16, 22, 56], [26, 32, 52], [36, 42, 48], [44, 50, 44], [50, 56, 40]],
		"markers": [
			{"pos": Vector2i(20, GROUND_L), "kind": &"ground", "layer": 0},
			{"pos": Vector2i(40, GROUND_L), "kind": &"ground", "layer": 0, "hover": true},
			{"pos": Vector2i(9, 60), "kind": &"high", "melee_ok": true, "layer": 0},
			# v0.66：台面 row52/44 距地面 row64 达 12/20 tile，走落虽可出但脱离交战区，
			# 近战禁入（只供远程/飞行）。
			{"pos": Vector2i(29, 52), "kind": &"high", "melee_ok": false, "layer": 1},
			{"pos": Vector2i(47, 44), "kind": &"high", "melee_ok": false, "layer": 1},
		],
	},
	&"L-01": {
		# 2×2 精英竞技场：开阔 + 战斗区四角掩体台（高 2 tiles）。
		# 注：2×2 无中层地板，高角台不可达；四角台落位为战斗区地面四角（定义 §3 的可达性取舍，见收尾文档偏差点）。
		"cols": 120, "rows": 68, "ground": GROUND_L,
		"entry": &"left", "exit": &"right",
		"platforms": [[6, 12, 62], [40, 46, 62], [74, 80, 62], [106, 112, 62]],
		"markers": [
			{"pos": Vector2i(20, GROUND_L), "kind": &"ground"},
			{"pos": Vector2i(34, GROUND_L), "kind": &"ground", "hover": true},
			{"pos": Vector2i(52, GROUND_L), "kind": &"ground"},
			{"pos": Vector2i(68, GROUND_L), "kind": &"ground"},
			{"pos": Vector2i(86, GROUND_L), "kind": &"ground", "hover": true},
			{"pos": Vector2i(100, GROUND_L), "kind": &"ground"},
			{"pos": Vector2i(9, 62), "kind": &"high", "melee_ok": true},
			{"pos": Vector2i(43, 62), "kind": &"high", "melee_ok": true},
			{"pos": Vector2i(77, 62), "kind": &"high", "melee_ok": true},
			{"pos": Vector2i(109, 62), "kind": &"high", "melee_ok": true},
		],
		"elite_stage": Vector2i(85, GROUND_L),
	},
	&"L-02": {
		# 2×2 双层竞技场：中央通长二层台 + 两侧爬梯。
		"cols": 120, "rows": 68, "ground": GROUND_L,
		"entry": &"left", "exit": &"right",
		"platforms": [[10, 16, 60], [22, 28, 56], [34, 40, 52], [40, 46, 48], [46, 96, 44]],
		"markers": [
			{"pos": Vector2i(16, GROUND_L), "kind": &"ground", "layer": 0},
			{"pos": Vector2i(32, GROUND_L), "kind": &"ground", "layer": 0, "hover": true},
			{"pos": Vector2i(50, GROUND_L), "kind": &"ground", "layer": 0},
			{"pos": Vector2i(64, GROUND_L), "kind": &"ground", "layer": 0},
			{"pos": Vector2i(78, GROUND_L), "kind": &"ground", "layer": 0},
			{"pos": Vector2i(92, GROUND_L), "kind": &"ground", "layer": 0},
			{"pos": Vector2i(104, GROUND_L), "kind": &"ground", "layer": 0},
			{"pos": Vector2i(114, GROUND_L), "kind": &"ground", "layer": 0},
			# v0.66：二层台 row44 距地面 row64 达 20 tile，近战禁入（只供远程/飞行）。
			{"pos": Vector2i(50, 44), "kind": &"high", "melee_ok": false, "layer": 1},
			{"pos": Vector2i(64, 44), "kind": &"high", "melee_ok": false, "layer": 1},
			{"pos": Vector2i(78, 44), "kind": &"high", "melee_ok": false, "layer": 1},
			{"pos": Vector2i(92, 44), "kind": &"high", "melee_ok": false, "layer": 1},
		],
		"elite_stage": Vector2i(70, 44),
	},
	&"SHOP-01": {
		# 1 屏安全房：NPC 位中偏左，出口右，无战斗。
		"cols": 60, "rows": 34, "ground": GROUND_S,
		"entry": &"left", "exit": &"right",
		"platforms": [],
		"anchors": [
			{"pos": Vector2i(20, GROUND_S), "kind": &"npc", "anchor_id": &"shop_npc"},
		],
		"markers": [],
	},
	&"BOSS-01": {
		# 2×2：左 1/4 入口区（深渊祭坛）+ 隔墙闸门 + 右 3/4 竞技场。
		"cols": 120, "rows": 68, "ground": GROUND_L,
		"entry": &"left", "exit": &"right",
		"platforms": [],
		"divider": {"col": 30, "gate_rows": [60, 63]},
		"anchors": [
			{"pos": Vector2i(14, GROUND_L), "kind": &"altar", "anchor_id": &"abyss_altar"},
			{"pos": Vector2i(70, GROUND_L), "kind": &"boss", "anchor_id": &"boss_spawn"},
		],
		"markers": [],
	},
}

## 模板档位 → 屏数（日志与调试用）。
static func get_layout(id: StringName) -> Dictionary:
	return LAYOUTS.get(id, {})


## 房间像素尺寸。
static func size_px(id: StringName) -> Vector2:
	var layout: Dictionary = LAYOUTS[id]
	return Vector2(layout.cols * TILE, layout.rows * TILE)


## 玩家出生 tile（入口内侧 4 tiles 处；T-01 从顶棚缺口落入）。
static func player_spawn_tile(id: StringName) -> Vector2i:
	var layout: Dictionary = LAYOUTS[id]
	if layout.entry == &"top":
		# 顶棚缺口中心，出生在缺口上方一屏内（落入即触发缓冲线）。
		return Vector2i(30, 4)
	return Vector2i(4, int(layout.ground) - 1)


## 出口门内侧踏脚 tile（A* 校验目标；「出口恒右」+ 三条例外）。
static func exit_foot_tile(id: StringName) -> Vector2i:
	var layout: Dictionary = LAYOUTS[id]
	match layout.exit:
		&"down":
			var gap: Array = layout.floor_gaps[0]
			return Vector2i(int(gap[0]) - 1, int(layout.ground) - 1)
		&"up":
			# 右上出口：顶阶梯末端台面。
			var top: Array = layout.platforms[layout.platforms.size() - 1]
			return Vector2i((int(top[0]) + int(top[1])) / 2, int(top[2]))
		_:
			return Vector2i(int(layout.cols) - 4, int(layout.ground) - 1)


## 入口踏脚 tile（A* 校验起点）。
static func entry_foot_tile(id: StringName) -> Vector2i:
	var layout: Dictionary = LAYOUTS[id]
	if layout.entry == &"top":
		# 顶棚缺口正下方的中层台面。
		var mid: Dictionary = layout.mid_floor
		return Vector2i(30, int(mid.row))
	return Vector2i(3, int(layout.ground) - 1)


const KIND_SOLID := &"solid"
const KIND_PLATFORM := &"platform"
const DOOR_HEIGHT := 3


## 门洞行（地面上方 DOOR_HEIGHT tile；与 m1_room 门碰撞共用口径）。
static func door_rows(ground: int) -> Array[int]:
	var rows: Array[int] = []
	for i in DOOR_HEIGHT:
		rows.append(ground - 1 - i)
	return rows


## 构建模板的程序态地形网格（m1_room 绘制/碰撞与连通性校验测试共用一份口径）。
## 返回 {grid: Dictionary[Vector2i, StringName], cols, rows, ground, door_rows}。
static func build_grid(id: StringName) -> Dictionary:
	var layout: Dictionary = LAYOUTS[id]
	var cols: int = int(layout.cols)
	var rows: int = int(layout.rows)
	var ground: int = int(layout.ground)
	var grid := {}
	# 顶棚两行实体：ceiling_gaps 开口；exit=up 时右上开门洞（M-03 爬升出口）。
	var ceiling_gaps: Array = layout.get("ceiling_gaps", [])
	var exit_open: Array = []
	if layout.get("exit", &"right") == &"up":
		exit_open = [[cols - 4, cols - 1]]
	for col in cols:
		if _col_in_gaps(col, ceiling_gaps) or _col_in_gaps(col, exit_open):
			continue
		grid[Vector2i(col, 0)] = KIND_SOLID
		grid[Vector2i(col, 1)] = KIND_SOLID
	# 左右墙三列实体：入口/出口侧开门洞。
	var door: Array[int] = door_rows(ground)
	for row in range(2, rows):
		var open_left: bool = layout.get("entry", &"left") == &"left" and door.has(row)
		var open_right: bool = layout.get("exit", &"right") == &"right" and door.has(row)
		if not open_left:
			for col in [0, 1, 2]:
				grid[Vector2i(col, row)] = KIND_SOLID
		if not open_right:
			for col in [cols - 3, cols - 2, cols - 1]:
				grid[Vector2i(col, row)] = KIND_SOLID
	# 地面：ground 行到房底；floor_gaps 只豁免顶面行（下穿缺口）。
	var floor_gaps: Array = layout.get("floor_gaps", [])
	for row in range(ground, rows):
		for col in cols:
			if row == ground and _col_in_gaps(col, floor_gaps):
				continue
			grid[Vector2i(col, row)] = KIND_SOLID
	# 中层地板（T-01）：一行实体带缺口。
	if layout.has("mid_floor"):
		var mid: Dictionary = layout.mid_floor
		for col in range(int(mid.cols[0]), int(mid.cols[1]) + 1):
			if _col_in_gaps(col, mid.get("gaps", [])):
				continue
			grid[Vector2i(col, int(mid.row))] = KIND_SOLID
	# 单向平台。
	for platform: Array in layout.get("platforms", []):
		for col in range(int(platform[0]), int(platform[1]) + 1):
			grid[Vector2i(col, int(platform[2]))] = KIND_PLATFORM
	# BOSS-01 隔墙：闸门行留空。
	if layout.has("divider"):
		var divider: Dictionary = layout.divider
		var gate_rows: Array = divider.gate_rows
		for row in range(2, ground):
			if row >= int(gate_rows[0]) and row <= int(gate_rows[1]):
				continue
			grid[Vector2i(int(divider.col), row)] = KIND_SOLID
	return {"grid": grid, "cols": cols, "rows": rows, "ground": ground, "door_rows": door}


static func _col_in_gaps(col: int, gaps: Array) -> bool:
	for gap: Array in gaps:
		if col >= int(gap[0]) and col <= int(gap[1]):
			return true
	return false

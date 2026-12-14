# M1 模板化房间（M1-1 §A3，《房间模板玩法层定义 v1》§2–§8）。
# 单场景多模板：进入时按 RunManager.current_node() 的节点类型抽模板与敌人组，
# 运行时铺地形 / 门 / 刷新点，驱动波次状态机 ENTER → COMBAT →（WAVE_GAP）→ CLEAR。
# v0.66：碰撞以 build_grid solid 数据为唯一事实源（顶棚/左右墙全覆盖）；
# 平台单向；战斗激活改「战斗踏板」制（踩板→入口落锁+首波激活）；
# 清房选路改「出口门触发」制（走进门洞→room_exit_reached）。
# 纯数据模块（模板池 / 布局 / 波次规划 / 连通性）在 scripts/systems/ 下，本脚本负责场景组装。
# 调试走查（定义 §10）：数字键 1–0 直选 S-01…L-02，F6=SHOP-01、F7=BOSS-01，重载即生效。
class_name M1Room
extends Node2D

const TILE := RoomLayouts.TILE
const TILES_PATH := "res://assets/environment/act1_moss_ruins/tiles/m0_tiles_placeholder.png"
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const HUD_SCENE := preload("res://scenes/ui/combat_hud.tscn")

## 门开口高度（tiles）：角色判定盒 56×88 ≈ 2.75 tile，开 3 高。
const DOOR_HEIGHT_TILES := 3
## 金币堆配置（定义 §7）：战斗房按档位堆数 × 每堆 10–15 金；精英房一次性 35；Boss 60。
const GOLD_PILES_BY_TIER := {0: 1, 1: 2, 2: 3}
const GOLD_PER_PILE := Vector2i(10, 15)
const GOLD_ELITE_TOTAL := 35
const GOLD_BOSS_TOTAL := 60
## 宝藏房占位奖励（P5 前空箱 + 25 金，定义 §7）。
const GOLD_TREASURE_TOTAL := 25

enum RoomPhase { ENTER, COMBAT, INTERWAVE, CLEAR }

## 调试直选表（定义 §10：每模板可直达走查）。
const DEBUG_KEYS := {
	KEY_1: &"S-01", KEY_2: &"S-02", KEY_3: &"S-03", KEY_4: &"M-01",
	KEY_5: &"M-02", KEY_6: &"M-03", KEY_7: &"T-01", KEY_8: &"T-02",
	KEY_9: &"L-01", KEY_0: &"L-02", KEY_F6: &"SHOP-01", KEY_F7: &"BOSS-01",
}

## 非空时跳过抽取直接用该模板（测试 / 走查钩子）。
@export var debug_template := ""

var phase: RoomPhase = RoomPhase.ENTER
var template_id: StringName = &""
var layout: Dictionary = {}
var group: Dictionary = {}
## 选路待命房标志（M1-2）：开局 / 新幕的路线起点只搭安静背景，无战斗流程。
var is_waiting_room := false
## 展开后的逐波成员（RoomWavePlanner.expand_group 产物）。
var waves: Array = []
var wave_index := -1
var _rng := RandomNumberGenerator.new()
var _pool: RoomTemplatePool
var _interwave_timer := 0.0
var _clear_delay := -1.0
var _logs: Array[String] = []

# 场景节点（全部代码构建）。
var tilemap: TileMapLayer
var solids: StaticBody2D
var enemies: Node2D
var pickups: Node2D
var props: Node2D
var doors: Node2D
var player: Player
var hud: CanvasLayer
var shade: CanvasModulate
## 地形字典（连通性校验用）：Vector2i(col,row) → {tile: &"solid"/&"platform"}。
var tiles := {}
## 波次规划用打点（含精英登场位 kind=&"far" 追加项）。
var _planner_markers: Array = []
## 交互锚点（tile → anchor 字典）。
var _anchors: Array = []
var _exit_lock: CollisionShape2D
var _entry_lock: CollisionShape2D
var _exit_visual: Polygon2D
var _entry_visual: Polygon2D
## 出口触发区（v0.66 B）：清房解锁后玩家走进门洞 → room_exit_reached（只发一次）。
var _exit_trigger: Area2D
var _exit_fired := false
## 战斗踏板（v0.66 E）：踩下 → 入口落锁 + 首波激活；只踩一次。
var _pedal: Area2D
var _pedal_visual: Polygon2D
var _combat_started := false
## Boss 房隔墙闸门（v0.66 E）：开局敞开，踩踏板后落锁。
var _gate_lock: CollisionShape2D
var _gate_visual: Polygon2D


func _ready() -> void:
	add_to_group(&"run_room")
	RunManager.ensure_run()
	_pool = RunManager.template_pool
	# 房间随机流：由局种子 + 当前节点 + 步数派生，同 seed 可复现。
	_rng.seed = hash([RunManager.act_seed(), RunManager.current_node_id, RunManager.visited_path.size()])
	# 选路待命（M1-2）：开局 / 新幕后当前节点是路线起点而非实际进入的房间。
	# 仅真实场景加载生效（测试把房间挂在别的节点下，current_scene 不是它）：
	# 搭一间安静背景房——不抽池、不记反重复、无战斗；选路确认后重载进真正的房间。
	if RunManager.awaiting_route and get_tree().current_scene == self:
		_build_waiting_room()
		return
	_pick_template()
	_build_room()
	_setup_combat()


# --- 选路待命房 ---------------------------------------------------------------

## 待命背景房：固定 S-01 地形 + 玩家站立位；不消耗模板池与反重复计数（§4 按实际路径计）。
func _build_waiting_room() -> void:
	is_waiting_room = true
	template_id = &"S-01"
	layout = RoomLayouts.get_layout(template_id)
	_build_room()


# --- 模板与敌人组抽取 --------------------------------------------------------

func _pick_template() -> void:
	var node := RunManager.current_node()
	var node_type: int = node.type if node != null else RunMapNode.Type.COMBAT
	if not debug_template.is_empty():
		# 调试直选：绕过抽取与反重复记录（走查不污染路径状态）。
		template_id = StringName(debug_template)
	else:
		match node_type:
			RunMapNode.Type.COMBAT:
				var pick := _pool.pick_combat_with_fallback(_rng)
				template_id = pick.id
				if bool(pick.relaxed):
					_logs.append("M1Room: 模板兜底 %s（%s）" % [template_id, pick.reason])
			RunMapNode.Type.ELITE:
				template_id = _pool.pick(RunMapNode.Type.ELITE, _rng)
			_:
				# 事件/宝藏/商店/Boss 固定映射。
				template_id = _pool.pick(node_type, _rng)
	layout = RoomLayouts.get_layout(template_id)
	if layout.is_empty():
		push_warning("M1Room: 布局缺失 %s，回退 S-01" % template_id)
		template_id = &"S-01"
		layout = RoomLayouts.get_layout(template_id)
	_roll_group(node_type)


## 敌人组滚动：档位 = 模板档；同幕同组 ≤3（§4 约束③），受限时最多重滚 3 次再放宽。
func _roll_group(node_type: int) -> void:
	if node_type == RunMapNode.Type.EVENT or node_type == RunMapNode.Type.SHOP \
			or node_type == RunMapNode.Type.TREASURE:
		return  # 安全房无敌人组。
	var tier_names := ["S", "M", "T", "L"]
	var tier: int = RoomTemplatePool.TEMPLATES[template_id].tier
	var tier_name: String = tier_names[tier]
	# Boss 房占位：Boss 数据未实装（P2.5/A5），先用 L 档组当「小 Boss 预演」波次。
	for attempt in 3:
		group = EnemyDataLibrary.roll_group(RunManager.act_index, tier_name, _rng)
		if group.is_empty():
			push_warning("M1Room: 敌人组表没有 Act%d %s 档组" % [RunManager.act_index + 1, tier_name])
			return
		if _pool.can_use_group(StringName(group.get("id", ""))):
			break
	if not group.is_empty():
		if not _pool.can_use_group(StringName(group.get("id", ""))):
			_pool.relax("同敌人组 ≤3 全部用满")
			_logs.append("M1Room: 敌人组约束放宽（%s）" % group.get("id", "?"))
		_pool.record_group(StringName(group.get("id", "")))
		# 展开波次：幕系数乘算、总数封顶模板刷新点数（定义 §5）。
		var cap: int = RoomTemplatePool.TEMPLATES[template_id].spawn_points
		waves = RoomWavePlanner.expand_group(group, RunManager.act_index, cap, _logs)


# --- 房间组装 ---------------------------------------------------------------

func _build_room() -> void:
	var cols: int = layout.cols
	var rows: int = layout.rows
	var ground: int = layout.ground

	tilemap = TileMapLayer.new()
	add_child(tilemap)
	solids = StaticBody2D.new()
	solids.name = "Solids"
	add_child(solids)
	enemies = Node2D.new()
	enemies.name = "Enemies"
	add_child(enemies)
	pickups = Node2D.new()
	pickups.name = "Pickups"
	add_child(pickups)
	props = Node2D.new()
	props.name = "Props"
	add_child(props)
	doors = Node2D.new()
	doors.name = "Doors"
	add_child(doors)
	shade = CanvasModulate.new()
	add_child(shade)
	EventBus.time_slow_started.connect(_on_time_slow)

	_build_tiles(cols, rows, ground)
	_build_tileset()
	_paint_tiles()
	_build_colliders(cols, rows, ground)
	_build_doors(cols, ground)
	_spawn_player(cols, rows, ground)
	_build_markers(cols, ground)
	_build_props(cols, ground)
	_build_anchors()


## 生成地形字典（tiles）——连通性与碰撞共用同一份数据。
func _build_tiles(cols: int, rows: int, ground: int) -> void:
	# 网格口径统一取自 RoomLayouts.build_grid（连通性校验测试共用同份地形）。
	var built: Dictionary = RoomLayouts.build_grid(template_id)
	var grid: Dictionary = built.grid
	tiles.clear()
	for cell: Vector2i in grid:
		tiles[cell] = {"tile": grid[cell]}


func _build_tileset() -> void:
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE, TILE)
	var source := TileSetAtlasSource.new()
	source.texture = load(TILES_PATH)
	source.texture_region_size = Vector2i(TILE, TILE)
	for i in 4:
		source.create_tile(Vector2i(i, 0))
	tileset.add_source(source, 0)
	tilemap.tile_set = tileset


func _paint_tiles() -> void:
	for coords: Vector2i in tiles.keys():
		var kind: StringName = tiles[coords].tile
		var atlas := -1
		match kind:
			&"solid":
				# 顶面亮砖 / 内部深砖。
				var above: Variant = tiles.get(Vector2i(coords.x, coords.y - 1))
				atlas = 0 if above == null or above.tile == &"platform" else 1
			&"platform":
				atlas = 2
		if atlas >= 0:
			tilemap.set_cell(coords, 0, Vector2i(atlas, 0))


func _build_colliders(_cols: int, _rows: int, _ground: int) -> void:
	# 碰撞唯一事实源 = RoomLayouts.build_grid 的 solid 数据（v0.66 D）：
	# 地面 / 中层板 / 隔墙 / 顶棚 / 左右墙全部由网格合并生成，
	# 门洞处网格本就留空，门仍由现有可锁门碰撞体负责。
	_add_grid_colliders()
	# 平台单独建单向碰撞（下方可穿、上方可行走，定义 §8 单向平台）。
	for platform: Array in layout.get("platforms", []):
		_add_rect(Vector2(int(platform[0]) * TILE, int(platform[2]) * TILE),
				Vector2((int(platform[1]) - int(platform[0]) + 1) * TILE, 14.0), true)


## 网格 solid → 碰撞矩形：贪心合并（列主序扫描未访问格，向右延伸成段，
## 再整段向下延伸成块），同一格只建一份碰撞（与旧地面矩形天然去重）。
func _add_grid_colliders() -> void:
	var keys: Array = tiles.keys()
	keys.sort()
	var visited := {}
	for key: Vector2i in keys:
		if visited.has(key) or not _is_solid_tile(key):
			continue
		# 向右延伸成段。
		var end_col := key.x
		while end_col + 1 < int(layout.cols):
			var right := Vector2i(end_col + 1, key.y)
			if visited.has(right) or not _is_solid_tile(right):
				break
			end_col += 1
		# 整段向下延伸成块。
		var end_row := key.y
		while end_row + 1 < int(layout.rows):
			var row_clear := true
			for col in range(key.x, end_col + 1):
				var below := Vector2i(col, end_row + 1)
				if visited.has(below) or not _is_solid_tile(below):
					row_clear = false
					break
			if not row_clear:
				break
			end_row += 1
		for col in range(key.x, end_col + 1):
			for row in range(key.y, end_row + 1):
				visited[Vector2i(col, row)] = true
		_add_rect(Vector2(key.x * TILE, key.y * TILE),
				Vector2((end_col - key.x + 1) * TILE, (end_row - key.y + 1) * TILE))


## 网格实体判定（缺键 = 空气，安全访问）。
func _is_solid_tile(cell: Vector2i) -> bool:
	return tiles.has(cell) and tiles[cell].tile == &"solid"


func _add_rect(top_left: Vector2, size: Vector2, one_way := false) -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = top_left + size * 0.5
	collision.one_way_collision = one_way
	solids.add_child(collision)


## 门：入口（开局开、战斗落锁）/ 出口（开局锁、清房开）。
func _build_doors(cols: int, ground: int) -> void:
	var door_height := DOOR_HEIGHT_TILES * TILE
	var entry_side: StringName = layout.get("entry", &"left")
	var exit_side: StringName = layout.get("exit", &"right")
	# 入口门洞位置。
	var entry_rect := Rect2(0, (ground - DOOR_HEIGHT_TILES) * TILE, 3 * TILE, door_height)
	if entry_side == &"top":
		var gaps: Array = layout.get("ceiling_gaps", [])
		var gap: Array = gaps[0] if not gaps.is_empty() else [28, 31]
		entry_rect = Rect2(int(gap[0]) * TILE, 0, (int(gap[1]) - int(gap[0]) + 1) * TILE, 2 * TILE)
	# 出口门洞位置。
	var exit_rect := Rect2((cols - 3) * TILE, (ground - DOOR_HEIGHT_TILES) * TILE, 3 * TILE, door_height)
	if exit_side == &"down":
		var gaps_down: Array = layout.get("floor_gaps", [])
		var gap_down: Array = gaps_down[0] if not gaps_down.is_empty() else [44, 46]
		exit_rect = Rect2(int(gap_down[0]) * TILE, (ground - 1) * TILE,
				(int(gap_down[1]) - int(gap_down[0]) + 1) * TILE, TILE)
	elif exit_side == &"up":
		exit_rect = Rect2((cols - 4) * TILE, 0, 4 * TILE, 2 * TILE)

	_entry_lock = _add_door_collider(entry_rect)
	_entry_visual = _add_door_visual(entry_rect, Color(0.35, 0.75, 0.45))
	# 入口开局开放：碰撞直接关掉。
	_entry_lock.disabled = true
	_exit_lock = _add_door_collider(exit_rect)
	_exit_visual = _add_door_visual(exit_rect, Color(0.85, 0.3, 0.3))
	_build_exit_trigger(exit_rect)
	# Boss 房隔墙闸门：开局敞开（碰撞关闭 + 视觉隐形），踩踏板后落锁（v0.66 E）。
	if layout.has("divider"):
		var divider: Dictionary = layout.divider
		var gate_rows: Array = divider.gate_rows
		var gate_rect := Rect2(int(divider.col) * TILE, int(gate_rows[0]) * TILE,
				TILE, (int(gate_rows[1]) - int(gate_rows[0]) + 1) * TILE)
		_gate_lock = _add_door_collider(gate_rect)
		_gate_lock.disabled = true
		_gate_visual = _add_door_visual(gate_rect, Color(0.9, 0.75, 0.3))
		_gate_visual.color.a = 0.0


## 出口触发区（v0.66 B）：清房解锁后玩家走进门洞 → room_exit_reached（UIDirector 弹选路）。
func _build_exit_trigger(rect: Rect2) -> void:
	# 上出口（M-03）：触发区向下延伸到顶层平台面，否则跳跃够不着门洞会软锁
	# （旧定时弹路掩盖了这一可达性问题）。
	var trigger_rect := rect
	if layout.get("exit", &"right") == &"up" and not layout.get("platforms", []).is_empty():
		var top: Array = layout.platforms[layout.platforms.size() - 1]
		trigger_rect.size.y = int(top[2]) * TILE - trigger_rect.position.y
	_exit_trigger = Area2D.new()
	_exit_trigger.collision_layer = 0
	_exit_trigger.collision_mask = 2  # 只探测玩家 body（层 2）。
	# 解锁前不监听：玩家可能提前站在门内，等解锁后再开启才能触发 body_entered。
	_exit_trigger.monitoring = false
	var shape := RectangleShape2D.new()
	shape.size = trigger_rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = trigger_rect.position + trigger_rect.size * 0.5
	_exit_trigger.add_child(collision)
	add_child(_exit_trigger)
	_exit_trigger.body_entered.connect(_on_exit_body_entered)


func _on_exit_body_entered(body: Node2D) -> void:
	if _exit_fired or body != player or phase != RoomPhase.CLEAR:
		return
	_exit_fired = true
	EventBus.room_exit_reached.emit()


func _add_door_collider(rect: Rect2) -> CollisionShape2D:
	var body := StaticBody2D.new()
	doors.add_child(body)
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = rect.position + rect.size * 0.5
	body.add_child(collision)
	return collision


func _add_door_visual(rect: Rect2, color: Color) -> Polygon2D:
	var visual := Polygon2D.new()
	var half := rect.size * 0.5
	visual.polygon = PackedVector2Array([
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, half.y), Vector2(-half.x, half.y),
	])
	visual.color = Color(color, 0.65)
	visual.position = rect.position + rect.size * 0.5
	doors.add_child(visual)
	return visual


func _spawn_player(cols: int, rows: int, ground: int) -> void:
	player = PLAYER_SCENE.instantiate() as Player
	add_child(player)
	var spawn: Vector2i = RoomLayouts.player_spawn_tile(template_id)
	player.global_position = Vector2(spawn.x * TILE + 16, spawn.y * TILE)
	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = cols * TILE
	camera.limit_bottom = rows * TILE
	camera.reset_smoothing()

	hud = HUD_SCENE.instantiate() as CanvasLayer
	add_child(hud)


## 打点：RoomLayouts markers → 波次规划格式（像素坐标），并追加精英登场位。
func _build_markers(_cols: int, _ground: int) -> void:
	_planner_markers.clear()
	for marker: Dictionary in layout.get("markers", []):
		_planner_markers.append({
			"pos": Vector2(marker.pos.x * TILE + 16, marker.pos.y * TILE),
			"kind": marker.get("kind", &"ground"),
			"layer": int(marker.get("layer", 0)),
			"melee_ok": bool(marker.get("melee_ok", false)),
			"hover": bool(marker.get("hover", false)),
		})
	if layout.has("elite_stage"):
		# 精英登场位不计入「刷新点数」，以 kind=&"far" 附在末尾（定义 §3）。
		var stage: Vector2i = layout.elite_stage
		_planner_markers.append({
			"pos": Vector2(stage.x * TILE + 16, stage.y * TILE),
			"kind": &"far",
			"layer": 0,
			"melee_ok": false,
			"hover": false,
		})


## 可破坏物：战斗区近墙角 1–2 只（占位：布局表未含箱子点，见收尾文档偏差点）。
func _build_props(cols: int, ground: int) -> void:
	var ground_y := ground * TILE
	var spots := [Vector2(6.5 * TILE, ground_y), Vector2((cols - 7.5) * TILE, ground_y)]
	var count := 2 if cols > 100 else 1
	for i in count:
		var prop := BreakableProp.new()
		prop.position = spots[i]
		props.add_child(prop)


func _build_anchors() -> void:
	_anchors.clear()
	for anchor: Dictionary in layout.get("anchors", []):
		var visual := Polygon2D.new()
		var half := Vector2(20, 28)
		visual.polygon = PackedVector2Array([
			Vector2(-half.x, half.y), Vector2(half.x, half.y),
			Vector2(half.x * 0.6, -half.y), Vector2(-half.x * 0.6, -half.y),
		])
		var color := Color(0.6, 0.5, 0.85)
		match anchor.get("kind", &""):
			&"npc": color = Color(0.4, 0.75, 0.9)
			&"altar": color = Color(0.75, 0.35, 0.85)
			&"boss": color = Color(0.9, 0.3, 0.3)
			&"treasure": color = Color(0.95, 0.8, 0.3)
		visual.color = color
		visual.position = Vector2(anchor.pos.x * TILE + 16, anchor.pos.y * TILE - half.y)
		add_child(visual)
		_anchors.append({"data": anchor, "visual": visual})


# --- 战斗流程 ---------------------------------------------------------------

func _setup_combat() -> void:
	var node := RunManager.current_node()
	var node_type: int = node.type if node != null else RunMapNode.Type.COMBAT
	if node_type == RunMapNode.Type.EVENT or node_type == RunMapNode.Type.SHOP:
		# 安全房：无战斗，短延迟后直接进入结算流（UIDirector 弹选路）。
		phase = RoomPhase.CLEAR
		_unlock_exit()
		_clear_delay = 1.0
		return
	if waves.is_empty():
		phase = RoomPhase.CLEAR
		_unlock_exit()
		_clear_delay = 1.0
		return
	# 波次 1：房间生成时实例化并待机（定义 §5），踩战斗踏板激活（v0.66 E）。
	phase = RoomPhase.ENTER
	_build_pedal()
	_start_wave(0)


func _physics_process(delta: float) -> void:
	if is_waiting_room:
		# 待命房无战斗流程：选路浮层打开时 time_scale = 0，物理本就静止，双保险。
		return
	match phase:
		RoomPhase.COMBAT:
			if _combat_wave_all_dead():
				# 当前波清空：还有下一波 → 间隔后开；否则进入结算。
				if wave_index + 1 < waves.size():
					phase = RoomPhase.INTERWAVE
					_interwave_timer = _rng.randf_range(
							RoomWavePlanner.WAVE_GAP_MIN, RoomWavePlanner.WAVE_GAP_MAX)
				else:
					_complete_room()
		RoomPhase.INTERWAVE:
			_interwave_timer -= delta
			if _interwave_timer <= 0.0:
				_start_wave(wave_index + 1)
		RoomPhase.CLEAR:
			if _clear_delay > 0.0:
				_clear_delay -= delta
				if _clear_delay <= 0.0:
					EventBus.room_cleared.emit()


## 当前波是否清空：enemy 组为空，或组内全部已进入死亡状态
## （死亡淡出期间节点尚未 free，不应拖住波次推进）。
func _combat_wave_all_dead() -> bool:
	var nodes := get_tree().get_nodes_in_group(&"enemy")
	if nodes.is_empty():
		return true
	for node in nodes:
		var enemy := node as EnemyBase
		if enemy != null and not enemy.is_dead:
			return false
	return true


## 战斗踏板（v0.66 E，主人拍板「门只有踩到按钮才会关闭」）：
## 可见发光条，踩下 → 入口落锁 + 首波激活；替代旧越缓冲线自动激活。
## 放置：普通战斗房入口缓冲线内侧（~col 7）；T-01 中层台落点旁；
## BOSS-01 隔墙闸门口入口侧；安全房 / 待命房无踏板。
func _build_pedal() -> void:
	var ground: int = layout.ground
	var pedal_tile := Vector2i(7, ground)
	if template_id == &"T-01":
		pedal_tile = Vector2i(33, 32)  # 中层台落点 (30,32) 右侧 3 tile，避开落地即触发。
	elif template_id == &"BOSS-01":
		pedal_tile = Vector2i(28, ground)  # 隔墙 col 30 入口侧。
	var pos := Vector2(pedal_tile.x * TILE + TILE * 0.5, pedal_tile.y * TILE)
	_pedal = Area2D.new()
	_pedal.collision_layer = 0
	_pedal.collision_mask = 2  # 只探测玩家 body（层 2）。
	var shape := RectangleShape2D.new()
	shape.size = Vector2(float(TILE), 24.0)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = Vector2(0.0, -12.0)
	_pedal.add_child(collision)
	# 占位视觉：发光条（美术 TileSet B2 到位后换正式贴图）。
	_pedal_visual = Polygon2D.new()
	_pedal_visual.polygon = PackedVector2Array([
		Vector2(-TILE * 0.5, -8.0), Vector2(TILE * 0.5, -8.0),
		Vector2(TILE * 0.5, 0.0), Vector2(-TILE * 0.5, 0.0),
	])
	_pedal_visual.color = Color(0.35, 0.85, 1.0, 0.9)
	_pedal.add_child(_pedal_visual)
	_pedal.position = pos
	add_child(_pedal)
	_pedal.body_entered.connect(_on_pedal_body_entered)


func _on_pedal_body_entered(body: Node2D) -> void:
	if _combat_started or body != player or phase != RoomPhase.ENTER:
		return
	_combat_started = true
	# 踩后熄灭变暗（状态可读：战斗已激活）。
	_pedal_visual.color = Color(0.4, 0.42, 0.48, 0.6)
	if _gate_lock != null:
		# Boss 房：踩板同时隔墙闸门落锁（v0.66 E）；物理回调内改开关须延迟。
		_gate_lock.set_deferred("disabled", false)
		_gate_visual.color.a = 0.85
	_begin_combat()


func _begin_combat() -> void:
	phase = RoomPhase.COMBAT
	# 入口落锁（定义 §2：战斗激活时锁门）；body_entered 回调内改开关须延迟设置。
	_entry_lock.set_deferred("disabled", false)
	_entry_visual.color = Color(0.5, 0.5, 0.55, 0.85)
	# 激活待机的第一波。
	for enemy in enemies.get_children():
		if enemy is EnemyBase:
			(enemy as EnemyBase).activate_from_standby()
	# 首波含精英：登场演出（定义 §6；波内已等待，此时才开始计时）。
	var has_elite := false
	for member: Dictionary in waves[0]:
		if bool(member.get("elite", false)):
			has_elite = true
			break
	if has_elite:
		EventBus.feed.emit("精英登场！")
		for enemy in enemies.get_children():
			if enemy is EnemyBase and (enemy as EnemyBase).tier == EnemyBase.Tier.ELITE:
				(enemy as EnemyBase).start_intro(RoomWavePlanner.ELITE_INTRO_DURATION)


## 开波：成员分配刷新点（§5 类型匹配）并实例化。
func _start_wave(index: int) -> void:
	wave_index = index
	if index >= waves.size():
		return
	var tier: int = RoomTemplatePool.TEMPLATES[template_id].tier
	var entry_col: float = RoomLayouts.entry_foot_tile(template_id).x * TILE + 16
	var assignment := RoomWavePlanner.allocate_wave(waves[index], _planner_markers,
			entry_col, _rng, tier)
	for entry: Dictionary in assignment:
		var marker: Dictionary = _planner_markers[entry.marker_index]
		_spawn_member(StringName(entry.enemy_id), marker.pos, bool(entry.elite), marker)
	if index > 0:
		EventBus.feed.emit("第 %d 波敌人来袭！" % (index + 1))


func _spawn_member(enemy_id: StringName, pos: Vector2, elite: bool, marker: Dictionary) -> void:
	var affix: StringName = &""
	if elite:
		affix = EnemyDataLibrary.roll_elite_affix(_rng)
	var enemy := EnemyRegistry.spawn(enemy_id, enemies, pos, player, affix)
	if enemy == null:
		return
	if elite:
		# 精英数值占位（任务单备注）：HP×2.2 / 伤害×1.5 / 体型×1.25，只在本生成路径生效。
		enemy.health.max_health = maxi(1, int(round(enemy.health.max_health * RoomWavePlanner.ELITE_HP_MULT)))
		enemy.health.current_health = enemy.health.max_health
		enemy.contact_damage = maxi(1, int(round(enemy.contact_damage * RoomWavePlanner.ELITE_DAMAGE_MULT)))
		enemy.scale = enemy.scale * RoomWavePlanner.ELITE_SCALE_MULT
		if wave_index > 0:
			# 次波精英：登场演出随出生即刻开始；首波精英的演出在 _begin_combat 统一触发。
			enemy.start_intro(RoomWavePlanner.ELITE_INTRO_DURATION)
	# 首波成员：房间生成时布点待机，越入口缓冲线才激活（定义 §5）。
	if wave_index == 0:
		enemy.set_standby(true)
	# 次波防脸刷：出生点距玩家 <200px 时沿 x 推开（定义 §6）。
	if player != null and marker.get("kind", &"") != &"far":
		var offset := pos - player.global_position
		if offset.length() < RoomWavePlanner.MIN_NEXT_WAVE_DISTANCE and wave_index > 0:
			var push := signf(offset.x if absf(offset.x) > 1.0 else -float(player.facing))
			pos.x = clampf(pos.x + push * (RoomWavePlanner.MIN_NEXT_WAVE_DISTANCE - offset.length()),
					TILE * 4.0, (layout.cols - 4) * TILE)
			enemy.global_position.x = pos.x
	# 登场提示：0.5s 发白渐回（定义 §6）。
	if wave_index > 0:
		enemy.sprite.modulate = Color(1.6, 1.6, 1.6, 0.4)
		var tween := create_tween()
		tween.tween_property(enemy.sprite, "modulate", Color.WHITE,
				RoomWavePlanner.WAVE_ENTRANCE_FLASH)


## 清房结算：开门 + 金币堆（§7）+ room_cleared（Boss 房改走 on_boss_defeated）。
func _complete_room() -> void:
	phase = RoomPhase.CLEAR
	_unlock_exit()
	EventBus.feed.emit("房间已肃清！")
	# 跨房资源快照（M1-2）：清房即封存 hp / mp / sp / 能量 / 格挡条 / 已解锁能力，
	# 下一间房生成玩家时恢复；死亡不经过这里，重开快照已被 reset_run 清空。
	if player != null:
		GameState.player_vitals = player.capture_run_vitals()
	_spawn_gold_reward()
	var node := RunManager.current_node()
	if node != null and node.type == RunMapNode.Type.BOSS:
		RunManager.on_boss_defeated()
	else:
		_clear_delay = 0.6
		# room_cleared 延迟发（让开门表现先落地）；CLEAR 分支统一发。


func _unlock_exit() -> void:
	_exit_lock.disabled = true
	_exit_visual.color = Color(0.35, 0.8, 0.45, 0.8)
	# 开启出口触发（延迟设置，防在物理回调中改 monitoring 报错）。
	_exit_trigger.set_deferred("monitoring", true)


func _spawn_gold_reward() -> void:
	var node := RunManager.current_node()
	var node_type: int = node.type if node != null else RunMapNode.Type.COMBAT
	var total := 0
	match node_type:
		RunMapNode.Type.ELITE:
			total = GOLD_ELITE_TOTAL
		RunMapNode.Type.BOSS:
			total = GOLD_BOSS_TOTAL
		RunMapNode.Type.TREASURE:
			total = GOLD_TREASURE_TOTAL
		_:
			var tier: int = RoomTemplatePool.TEMPLATES[template_id].tier
			var piles: int = GOLD_PILES_BY_TIER.get(tier, 1)
			for i in piles:
				total += _rng.randi_range(GOLD_PER_PILE.x, GOLD_PER_PILE.y)
	# 散布点：优先用敌人打点（已分布在战斗区），不足补地面随机点。
	var scatter: Array = []
	for marker: Dictionary in _planner_markers:
		if marker.kind != &"far":
			scatter.append(marker.pos)
	while scatter.size() < 4:
		scatter.append(Vector2(_rng.randf_range(6.0, layout.cols - 6.0) * TILE, layout.ground * TILE))
	scatter.shuffle()
	var remaining := total
	var drops := mini(4, maxi(2, total / 8))
	for i in drops:
		var value := maxi(1, remaining / (drops - i))
		remaining -= value
		var point: Vector2 = scatter[i % scatter.size()]
		var pickup := GoldPickup.new(value)
		pickup.position = point + Vector2(_rng.randf_range(-30.0, 30.0), _rng.randf_range(-20.0, 0.0))
		pickups.add_child(pickup)


func _on_time_slow(duration: float, _scale: float, bullet_time: bool) -> void:
	var tint := Color(0.68, 0.80, 1.0) if bullet_time else Color(1.0, 0.95, 0.84)
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_property(shade, "color", tint, 0.05)
	tween.tween_interval(duration * 0.55)
	tween.tween_property(shade, "color", Color.WHITE, 0.18)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if DEBUG_KEYS.has(key.physical_keycode):
		# 调试直选模板（定义 §10 走查）。
		debug_template = String(DEBUG_KEYS[key.physical_keycode])
		get_tree().reload_current_scene()


## 供测试 / 调试直查本轮抽取日志（兜底链、组约束放宽记录）。
func take_logs() -> Array[String]:
	return _logs.duplicate()

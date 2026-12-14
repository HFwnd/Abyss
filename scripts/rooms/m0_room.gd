# M0 单房间：运行时铺 TileMapLayer 与碰撞，后续换成模板化房间生成。
extends Node2D

const TILE := 32
const COLS := 100
const ROWS := 34

const TILES_PATH := "res://assets/environment/act1_moss_ruins/tiles/m0_tiles_placeholder.png"
const SPAWN_POINTS := [
	Vector2(1080, 960),
	Vector2(1520, 960),
	Vector2(2140, 960),
	Vector2(2640, 960),
	Vector2(3040, 960),
]
## 与玩家保持的最小刷怪距离。
const MIN_SPAWN_DISTANCE := 320.0

@export_group("敌人组（《敌人组表》）")
## 敌人组 id（enemy_groups.json），默认 A1-M1；为空时沿用旧的单只补位刷怪。
@export var group_id := "A1-M1"
@export var max_enemies := 4
@export var respawn_interval := 3.0
## 一波清空后到下一波的间隔(s)。
@export var next_wave_delay := 1.5

@onready var tilemap: TileMapLayer = $TileMapLayer
@onready var player: Player = $Player
@onready var enemies: Node2D = $Enemies
@onready var solids: StaticBody2D = $Solids
@onready var shade: CanvasModulate = $CanvasModulate

var _cells: Array = []
var _respawn_timer := respawn_interval
var _next_wave_timer := next_wave_delay
## 当前敌人组（enemy_groups.json 一行）。
var _group: Dictionary = {}
var _wave_index := -1
## 当前波剩余待刷成员（逐个拆分的 [{enemy_id, count, elite}] 队列）。
var _wave_queue: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"run_room")
	RunManager.ensure_run()
	_rng.randomize()
	_build_grid()
	_build_tileset()
	_paint_tiles()
	_build_colliders()
	EventBus.time_slow_started.connect(_on_time_slow)

	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = COLS * TILE
	camera.limit_bottom = ROWS * TILE
	camera.reset_smoothing()

	for enemy in enemies.get_children():
		if enemy is Hound:
			(enemy as Hound).target = player
			(enemy as Hound).home_x = enemy.global_position.x

	# 敌人组波次刷怪：预置怪计入存活，死亡后按当前波剩余补位。
	if not group_id.is_empty():
		_group = EnemyDataLibrary.get_group(StringName(group_id))
		if _group.is_empty():
			push_warning("m0_room: 敌人组表没有 %s" % group_id)
		else:
			_start_wave(0)


func _process(delta: float) -> void:
	if _group.is_empty():
		return
	var alive := get_tree().get_nodes_in_group(&"enemy").size()

	if not _wave_queue.is_empty():
		# 当前波有剩余名额：按 max_enemies 补位（只补当前波剩余）。
		if alive >= max_enemies:
			_respawn_timer = respawn_interval
			return
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn_timer = respawn_interval
			_spawn_next_from_queue()
		return

	# 当前波已刷完：全场清空后 next_wave_delay 秒进入下一波。
	if alive == 0 and _wave_index + 1 < (_group.get("waves", []) as Array).size():
		_next_wave_timer -= delta
		if _next_wave_timer <= 0.0:
			_start_wave(_wave_index + 1)


func _start_wave(index: int) -> void:
	var waves := _group.get("waves", []) as Array
	if index < 0 or index >= waves.size():
		return
	_wave_index = index
	_wave_queue.clear()
	for member: Dictionary in waves[index]:
		var remaining := int(member.get("count", 1))
		for i in remaining:
			_wave_queue.append({
				"enemy_id": StringName(member.get("enemy_id", "EM01")),
				"elite": bool(member.get("elite", false)),
			})
	_next_wave_timer = next_wave_delay
	# 开波先刷满到 max_enemies。
	while not _wave_queue.is_empty() and get_tree().get_nodes_in_group(&"enemy").size() < max_enemies:
		_spawn_next_from_queue()


func _spawn_next_from_queue() -> void:
	if _wave_queue.is_empty():
		return
	var entry: Dictionary = _wave_queue.pop_front()
	var affix: StringName = &""
	if entry.get("elite", false):
		# 精英：tier=ELITE，随机 1 条词缀。
		affix = EnemyDataLibrary.roll_elite_affix(_rng)
	_spawn_enemy(entry.get("enemy_id", &"EM01"), affix)


func _spawn_enemy(enemy_id: StringName, elite_affix: StringName = &"") -> EnemyBase:
	var point: Vector2 = SPAWN_POINTS.pick_random()
	if player != null and point.distance_to(player.global_position) < MIN_SPAWN_DISTANCE:
		point = SPAWN_POINTS[0]
	return EnemyRegistry.spawn(enemy_id, enemies, point, player, elite_affix)


## 调试：单独生成某只敌人（F5）。
func spawn_debug_enemy(enemy_id: StringName) -> void:
	var point: Vector2 = SPAWN_POINTS.pick_random()
	if player != null and point.distance_to(player.global_position) < MIN_SPAWN_DISTANCE:
		point = SPAWN_POINTS[0]
	EnemyRegistry.spawn(enemy_id, enemies, point, player)


func _on_time_slow(duration: float, _scale: float, bullet_time: bool) -> void:
	# 绋：轻微暖色慢动作；泠：冷色子弹时间。Tween 不吃 time_scale，保证按时恢复。
	var tint := Color(0.68, 0.80, 1.0) if bullet_time else Color(1.0, 0.95, 0.84)
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_property(shade, "color", tint, 0.05)
	tween.tween_interval(duration * 0.55)
	tween.tween_property(shade, "color", Color.WHITE, 0.18)


func _build_grid() -> void:
	_cells.clear()
	for row in ROWS:
		var line: Array = []
		for col in COLS:
			var cell := "."
			if col <= 1 or col >= COLS - 2:
				cell = "W"
			if row >= 30:
				cell = "#"
			line.append(cell)
		_cells.append(line)

	_platform(8, 18, 26)
	_platform(24, 34, 22)
	_platform(38, 48, 18)
	_platform(44, 52, 25)
	_platform(6, 12, 21)
	_platform(56, 68, 24)
	_platform(72, 84, 20)
	_platform(86, 96, 26)


func _platform(from_x: int, to_x: int, row: int) -> void:
	for x in range(from_x, to_x + 1):
		_cells[row][x] = "P"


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
	for row in ROWS:
		for col in COLS:
			var cell: String = _cells[row][col]
			var atlas := -1
			match cell:
				"W":
					atlas = 3
				"P":
					atlas = 2
				"#":
					atlas = 1 if row > 0 and _cells[row - 1][col] != "#" else 0
			if atlas >= 0:
				tilemap.set_cell(Vector2i(col, row), 0, Vector2i(atlas, 0))


func _build_colliders() -> void:
	# 地面与两侧墙做成整块，平台按连续段单独建薄碰撞。
	_add_rect(Vector2(0.0, 30.0 * TILE), Vector2(COLS * TILE, 4.0 * TILE))
	_add_rect(Vector2(0.0, 0.0), Vector2(2.0 * TILE, ROWS * TILE))
	_add_rect(Vector2((COLS - 2) * TILE, 0.0), Vector2(2.0 * TILE, ROWS * TILE))

	for row in ROWS:
		var run_start := -1
		for col in range(COLS + 1):
			var is_platform: bool = col < COLS and _cells[row][col] == "P"
			if is_platform and run_start < 0:
				run_start = col
			elif not is_platform and run_start >= 0:
				_add_rect(
					Vector2(run_start * TILE, row * TILE),
					Vector2((col - run_start) * TILE, 14.0)
				)
				run_start = -1


func _add_rect(top_left: Vector2, size: Vector2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = top_left + size * 0.5
	solids.add_child(collision)

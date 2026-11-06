# M0 单房间：运行时铺 TileMapLayer 与碰撞，后续换成模板化房间生成。
extends Node2D

const TILE := 32
const COLS := 100
const ROWS := 34

const TILES_PATH := "res://assets/environment/act1_moss_ruins/tiles/m0_tiles_placeholder.png"
const HOUND_SCENE := preload("res://scenes/enemies/hound.tscn")
const SPAWN_POINTS := [
	Vector2(1080, 960),
	Vector2(1520, 960),
	Vector2(2140, 960),
	Vector2(2640, 960),
	Vector2(3040, 960),
]

@export var max_enemies := 4
@export var respawn_interval := 3.0

@onready var tilemap: TileMapLayer = $TileMapLayer
@onready var player: Player = $Player
@onready var enemies: Node2D = $Enemies
@onready var solids: StaticBody2D = $Solids
@onready var shade: CanvasModulate = $CanvasModulate

var _cells: Array = []
var _respawn_timer := respawn_interval


func _ready() -> void:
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


func _process(delta: float) -> void:
	# M0 试玩用刷怪：保持场上最多 max_enemies 只，死亡后补位。
	if get_tree().get_nodes_in_group(&"enemy").size() >= max_enemies:
		_respawn_timer = respawn_interval
		return
	_respawn_timer -= delta
	if _respawn_timer <= 0.0:
		_respawn_timer = respawn_interval
		_spawn_hound()


func _spawn_hound() -> void:
	var point: Vector2 = SPAWN_POINTS.pick_random()
	if player != null and point.distance_to(player.global_position) < 320.0:
		return
	var hound := HOUND_SCENE.instantiate() as Hound
	hound.position = point
	enemies.add_child(hound)
	hound.target = player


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

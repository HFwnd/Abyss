extends Node2D
## 临时截图捕获场景（策划验收用）v2：逐只实例化 EM01–EM06 抓游戏内实况帧，
## 外加一张六怪同框列队图。走 EnemyRegistry.spawn 保证与实机同路径。
## v2 修正：落地后冻结（PROCESS_MODE_DISABLED）防止 AI 走位串队；镜头拉近到怪物真实
## 占画尺寸（192 画布内怪物 bbox 约 66–100px，其余为透明边距）。产物落
## assets\enemies\_review\game_screenshots\。只读资产，不改任何游戏代码。

const OUT_DIR := "D:/Abyss/assets/enemies/_review/game_screenshots"
const IDS: Array[StringName] = [&"EM01", &"EM02", &"EM03", &"EM04", &"EM05", &"EM06"]

var _cam: Camera2D
var _dummy_target: Node2D


func _ready() -> void:
	# 游戏深色底（接近房间暗背景），读剪影可读性
	RenderingServer.set_default_clear_color(Color8(16, 16, 20))
	# 地面参考线（浅灰半透明，读脚底落位）
	var line := Line2D.new()
	line.points = PackedVector2Array([Vector2(-3000, 0), Vector2(3000, 0)])
	line.default_color = Color(1.0, 1.0, 1.0, 0.12)
	line.width = 2.0
	add_child(line)
	# 地板：敌人是 CharacterBody2D，没有地板会下坠出画
	var floor_body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8000, 40)
	shape.shape = rect
	floor_body.add_child(shape)
	floor_body.position = Vector2(0, 20)  # 顶面正好 y=0
	add_child(floor_body)
	# 相机
	_cam = Camera2D.new()
	add_child(_cam)
	_cam.make_current()
	# 假目标放远处：不让 AI 索敌出手
	_dummy_target = Node2D.new()
	add_child(_dummy_target)
	_dummy_target.position = Vector2(5000, 0)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	for id in IDS:
		await _shoot_one(id)
	# 清光残留，再拍六怪列队同框（间距 150px，同一条地面线）
	for c in get_children():
		if c is EnemyBase:
			c.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	for i in IDS.size():
		var e := EnemyRegistry.spawn(IDS[i], self, Vector2(-375 + 150 * i, 0), _dummy_target)
		if is_instance_valid(e):
			e.process_mode = Node.PROCESS_MODE_DISABLED
	_cam.position = Vector2(0, -40)
	_cam.zoom = Vector2(1.6, 1.6)
	await get_tree().create_timer(0.3).timeout
	_snap("lineup_all.png")
	get_tree().quit()


func _shoot_one(id: StringName) -> void:
	# 清掉上一只（queue_free 当帧末生效，等两帧保险）
	for c in get_children():
		if c is EnemyBase:
			c.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var e := EnemyRegistry.spawn(id, self, Vector2(0, 0), _dummy_target)
	# 生成即冻结（add_child 时 _ready 已同步跑完、SpriteFrame 已建好）：
	# 定格 idle 首帧、杜绝 AI 走位/重力下坠，位置绝对精确
	if is_instance_valid(e):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	_cam.position = Vector2(0, -40)
	_cam.zoom = Vector2(3.0, 3.0)
	await get_tree().create_timer(0.15).timeout
	_snap("%s_in_game.png" % String(id).to_lower())


func _snap(fname: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s" % [OUT_DIR, fname])
	print("已保存: ", fname)

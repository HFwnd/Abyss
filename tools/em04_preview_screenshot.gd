extends Node2D
## EM04 预览实机感截图（策划复核用）：从 _review\m1_full_rerun\em04_preview 直接装 PNG，
## 不走 EnemyRegistry（预览帧未落位现役，不走生成路径）。取景参数与
## monster_screenshot.gd 完全一致：深色底 #101014、地面参考线 y=0、相机 (0,-40) zoom 3。
## 画布 feet 行(y=180)对齐到 y=0（sprite.position=(-96,-180)），与实机脚位口径一致。
## 产物落 assets\enemies\_review\m1_full_rerun\em04_preview\shots\。只读资产。

const PDIR := "D:/Abyss/assets/enemies/_review/m1_full_rerun/em04_preview"
const OUT_DIR := "D:/Abyss/assets/enemies/_review/m1_full_rerun/em04_preview/shots"
# [预览文件相对路径, 输出文件名]
const SHOTS := [
	["old_treated/em04_iron_guard_idle_01.png", "em04_old_idle_in_game.png"],
	["em04_iron_guard_idle_01.png", "em04_new_idle_in_game.png"],
	["em04_iron_guard_move_02.png", "em04_new_move02_in_game.png"],
	["em04_iron_guard_attack_01.png", "em04_new_attack_in_game.png"],
]

var _cam: Camera2D


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color8(16, 16, 20))
	var line := Line2D.new()
	line.points = PackedVector2Array([Vector2(-3000, 0), Vector2(3000, 0)])
	line.default_color = Color(1.0, 1.0, 1.0, 0.12)
	line.width = 2.0
	add_child(line)
	_cam = Camera2D.new()
	add_child(_cam)
	_cam.make_current()
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	for s in SHOTS:
		await _shoot(s[0], s[1])
	get_tree().quit()


func _shoot(rel: String, fname: String) -> void:
	for c in get_children():
		if c is Sprite2D:
			c.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var img := Image.load_from_file(PDIR + "/" + rel)
	if img == null:
		push_error("找不到预览图: " + rel)
		return
	var sp := Sprite2D.new()
	sp.texture = ImageTexture.create_from_image(img)
	sp.centered = false
	sp.position = Vector2(-96, -180)  # 画布 feet 行(y=180)落在地面线 y=0
	add_child(sp)
	_cam.position = Vector2(0, -40)
	_cam.zoom = Vector2(3.0, 3.0)
	await get_tree().create_timer(0.15).timeout
	var shot := get_viewport().get_texture().get_image()
	shot.save_png("%s/%s" % [OUT_DIR, fname])
	print("已保存: ", fname)

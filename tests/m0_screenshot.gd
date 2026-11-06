# 开发截图工具：加载 M0 房间，等一帧渲染后保存 PNG。
# 运行（需要窗口，不要加 --headless）：
#   godot --path . res://tests/m0_screenshot.tscn
extends Node


func _ready() -> void:
	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/rooms/m0_room.tscn")
	var room := packed.instantiate()
	add_child(room)

	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	var room_image := get_viewport().get_texture().get_image()
	room_image.save_png("res://art_source/preview/m0_room.png")

	# 摆一个可复现的战斗镜头：只留一只猎犬，触发轻击 3（剑身最长的招式）。
	await get_tree().process_frame
	var player: Player = room.get_node("Player")
	var hound: Hound = room.get_node("Enemies/Hound1")
	for other in room.get_node("Enemies").get_children():
		if other != hound:
			other.queue_free()
	hound.set_physics_process(false)
	hound.global_position = player.global_position + Vector2(70, 0)
	player.facing = 1
	player.state_machine.change_state(&"Attack", {"id": &"light_3"})

	for i in 14:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw

	var image := get_viewport().get_texture().get_image()
	var path := "res://art_source/preview/m0_combat.png"
	var err := image.save_png(path)
	print("screenshot -> %s (err=%d)" % [path, err])
	get_tree().quit()

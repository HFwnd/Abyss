extends Label

## 调试生成用敌人 id（F5 循环）。
const DEBUG_SPAWN_IDS: Array[String] = ["EM01", "EM02", "EM03", "EM04", "EM05", "EM06"]
## 调试强制招式（F6 循环；-1 = 关闭）。
const DEBUG_MOVE_IDS: Array[String] = [
	"EM01-A1", "EM01-A2",
	"EM02-A1", "EM02-A2",
	"EM03-A1", "EM03-A2",
	"EM04-A1", "EM04-A2",
	"EM05-A1", "EM05-A2",
	"EM06-A1", "EM06-A2",
]

var _show_collisions := false
var _spawn_index := 0
var _force_index := -1


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"debug_toggle"):
		visible = not visible
	if Input.is_action_just_pressed(&"debug_collisions"):
		_show_collisions = not _show_collisions
		get_tree().debug_collisions_hint = _show_collisions
	if Input.is_action_just_pressed(&"debug_invuln") and GameState.player != null:
		GameState.player.debug_invulnerable = not GameState.player.debug_invulnerable
	if Input.is_action_just_pressed(&"debug_kill"):
		for enemy in get_tree().get_nodes_in_group(&"enemy"):
			enemy.health.take_damage(9999, false, enemy.global_position)
	# F5：生成当前选中的敌人，并循环推进选择。
	if Input.is_action_just_pressed(&"debug_spawn"):
		var room := get_tree().get_first_node_in_group(&"run_room")
		if room != null and room.has_method("spawn_debug_enemy"):
			room.spawn_debug_enemy(StringName(DEBUG_SPAWN_IDS[_spawn_index]))
		_spawn_index = (_spawn_index + 1) % DEBUG_SPAWN_IDS.size()
	# F6：循环强制招式并应用到场上所有敌人（空 = 关闭）。
	if Input.is_action_just_pressed(&"debug_force_move"):
		_force_index = (_force_index + 1) % (DEBUG_MOVE_IDS.size() + 1)
		var force_id := "" if _force_index >= DEBUG_MOVE_IDS.size() else DEBUG_MOVE_IDS[_force_index]
		for enemy in get_tree().get_nodes_in_group(&"enemy"):
			if "force_move_id" in enemy:
				enemy.force_move_id = force_id

	if not visible:
		return

	var lines: Array[String] = []
	lines.append("FPS %d" % Engine.get_frames_per_second())

	var player = GameState.player
	if player != null:
		lines.append("State %s" % String(player.state_machine.current_name))
		lines.append("HP %d/%d" % [player.health.current_health, player.health.max_health])
		lines.append("MP %d/%d" % [int(round(player.mp)), int(round(player.stats.max_mp))])
		lines.append("Vel (%.0f, %.0f)" % [player.velocity.x, player.velocity.y])
		lines.append("Dash %d / %d" % [player.dashes, player.movement.dash_count])
		lines.append("Pos (%.0f, %.0f)" % [player.global_position.x, player.global_position.y])
		if player.current_attack != null:
			lines.append("Attack %s" % player.current_attack.id)

	lines.append("Enemies %d" % get_tree().get_nodes_in_group(&"enemy").size())
	lines.append("Debug: 碰撞 %s / 无敌 %s" % [
		"ON" if _show_collisions else "OFF",
		"ON" if player != null and player.debug_invulnerable else "OFF",
	])
	lines.append("F5 生成下一只：%s" % DEBUG_SPAWN_IDS[_spawn_index])
	var force_label := "OFF" if _force_index < 0 or _force_index >= DEBUG_MOVE_IDS.size() \
			else DEBUG_MOVE_IDS[_force_index]
	lines.append("F6 强制招式：%s" % force_label)
	lines.append("A/D 移动  Space/↑/K 跳  Shift 冲刺  J 轻击 / 长按重击")
	lines.append("U 裂地斩  I 蓄力横斩  Q 格挡  S+J 下劈  B 背包  M 地图")
	lines.append("F1 调试  F2 碰撞盒  F3 无敌  F4 秒杀  F5 生成  F6 强招  R 重开")
	text = "\n".join(lines)

extends Label

var _show_collisions := false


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
	lines.append("A/D 移动  Space/↑/K 跳  Shift 冲刺  J 轻击 / 长按重击")
	lines.append("U 裂地斩  I 蓄力横斩  Q 格挡  S+J 下劈  B 背包  M 地图")
	lines.append("F1 调试  F2 碰撞盒  F3 无敌  F4 秒杀  R 重开")
	text = "\n".join(lines)

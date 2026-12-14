# M1 UI 功能测试（需求单验收 8）：
# 奖励去重与同 seed 复现、焦点导航、商店扣款 / 售罄 / 重随、地图出边过滤、必选 1、死因字段。
# 运行：
#   godot --headless --path . res://tests/m1_ui_test.tscn
extends Node

var passed := 0
var failed := 0


func _ready() -> void:
	RunManager.start_run(20261201)
	_test_loot_dedup_and_determinism()
	_test_focus_navigation()
	_test_map_edge_filter()
	_test_shop()
	await _test_must_pick_relic_choice()
	await _test_overlays_build()
	Engine.time_scale = 1.0
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


# --- 遗物 / 祝福抽取 ---------------------------------------------------------

func _test_loot_dedup_and_determinism() -> void:
	for act in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["dedup", act])
		var candidates := LootTable.roll_relic_candidates(act, rng, [], 3)
		_assert_eq(candidates.size(), 3, "loot_act%d: count" % (act + 1))
		var ids := {}
		for relic in candidates:
			ids[relic.id] = true
		_assert_eq(ids.size(), candidates.size(), "loot_act%d: dedup" % (act + 1))
		# 已拥有的不出现在候选里。
		var owned: Array[StringName] = []
		for relic in candidates:
			owned.append(relic.id)
		var again := LootTable.roll_relic_candidates(act, rng, owned, 3)
		for relic in again:
			_assert_true(not owned.has(relic.id), "loot_act%d: excludes_owned" % (act + 1))

	# 同 seed 候选可复现（验收 4）。
	var seed_value := 987654
	var first_rng := RandomNumberGenerator.new()
	first_rng.seed = seed_value
	var second_rng := RandomNumberGenerator.new()
	second_rng.seed = seed_value
	var first := LootTable.roll_relic_candidates(1, first_rng, [], 3)
	var second := LootTable.roll_relic_candidates(1, second_rng, [], 3)
	_assert_eq(first.size(), second.size(), "loot_determinism: size")
	if first.size() == second.size():
		for i in first.size():
			_assert_eq(first[i].id, second[i].id, "loot_determinism: slot%d" % i)

	# 祝福：路线池去重 + 补位。
	var boon_rng := RandomNumberGenerator.new()
	boon_rng.seed = 555
	var boons := LootTable.roll_boon_candidates("格挡反击", boon_rng, [], 2)
	_assert_eq(boons.size(), 2, "boon: count")
	var boon_ids := {}
	for boon in boons:
		boon_ids[boon.id] = true
	_assert_eq(boon_ids.size(), 2, "boon: dedup")

	# Act1 稀有度权重：传奇应为 0%（抽不到）。
	var legendary_seen := false
	for run in 2000:
		var weight_rng := RandomNumberGenerator.new()
		weight_rng.seed = hash(["weight", run])
		var relic_one := LootTable.roll_relic_candidates(0, weight_rng, [], 1)
		if not relic_one.is_empty() and relic_one[0].rarity == "传奇":
			legendary_seen = true
	_assert_false(legendary_seen, "act1: no_legendary")


# --- 焦点导航 ---------------------------------------------------------------

func _test_focus_navigation() -> void:
	var focus := UIFocus.new()
	add_child(focus)
	var a := Control.new()
	var b := Control.new()
	var c := Control.new()
	add_child(a)
	add_child(b)
	add_child(c)
	var list: Array[Control] = [a, b, c]
	focus.bind(list)
	_assert_eq(focus.index, 0, "focus: default_first")
	_assert_true(is_equal_approx(a.scale.x, UIFocus.FOCUS_SCALE), "focus: focused_scale")
	_assert_true(is_equal_approx(b.modulate.a, 0.75), "focus: others_dim")

	focus.move(Vector2i(0, 1))
	_assert_eq(focus.index, 1, "focus: move_down")
	focus.move(Vector2i(0, 1))
	_assert_eq(focus.index, 2, "focus: move_down2")
	focus.move(Vector2i(0, 1))
	_assert_eq(focus.index, 0, "focus: wrap_around")
	focus.move(Vector2i(0, -1))
	_assert_eq(focus.index, 2, "focus: wrap_back")

	# 方向连发首延迟 0.25 s（§14.1.4）。
	_assert_eq(UIFocus.REPEAT_FIRST_DELAY, 0.25, "focus: repeat_delay")
	_assert_eq(UIFocus.REPEAT_INTERVAL, 0.08, "focus: repeat_interval")
	focus.queue_free()


# --- 地图出边过滤（验收 5 / 8）----------------------------------------------

func _test_map_edge_filter() -> void:
	var graph := RunMapGenerator.new().generate(0, 4242)
	_assert_true(graph != null, "map: graph")
	if graph == null:
		return
	var view := MapView.new()
	add_child(view)
	view.setup(graph, MapView.Mode.ROUTE, graph.start_id, [graph.start_id])

	var expected: Array = graph.get_node_data(graph.start_id).next
	var candidates := view.candidate_ids()
	_assert_eq(candidates.size(), expected.size(), "map_route: candidate_count")
	for id in expected:
		_assert_true(candidates.has(id), "map_route: candidate_%d" % id)

	# 方向切换在候选范围内且不越界（ui_down 动作 + WASD 物理键，v0.66 A）。
	var before := view.focused_candidate()
	var down := InputEventAction.new()
	down.action = &"ui_down"
	down.pressed = true
	view._unhandled_input(down)
	_assert_true(candidates.has(view.focused_candidate()), "map_route: focused_in_candidates")
	var after := view.focused_candidate()
	if candidates.size() > 1:
		_assert_true(after != before, "map_route: move_between_candidates")
	for _i in 10:
		view._unhandled_input(down)
		_assert_true(candidates.has(view.focused_candidate()), "map_route: clamp")
	# WASD 物理键导航（v0.66 A）：W 上移、S 下移。
	var key_s := InputEventKey.new()
	key_s.physical_keycode = KEY_S
	key_s.pressed = true
	view._unhandled_input(key_s)
	_assert_true(candidates.has(view.focused_candidate()), "map_route: key_s_moves")
	var key_w := InputEventKey.new()
	key_w.physical_keycode = KEY_W
	key_w.pressed = true
	view._unhandled_input(key_w)
	_assert_true(candidates.has(view.focused_candidate()), "map_route: key_w_moves")

	# 确认信号携带候选 id（lambda 按值捕获局部变量，用数组做可写捕获）。
	# v0.66 A：确认键 = map_confirm（回车 / 手柄 A）；interact(E) 与空格不再触发。
	var confirmed := [-1]
	view.route_confirmed.connect(func(id: int) -> void: confirmed[0] = id)
	var interact := InputEventAction.new()
	interact.action = &"interact"
	interact.pressed = true
	view._unhandled_input(interact)
	_assert_eq(confirmed[0], -1, "map_route: e_no_confirm")
	var confirm := InputEventAction.new()
	confirm.action = &"map_confirm"
	confirm.pressed = true
	view._unhandled_input(confirm)
	_assert_eq(confirmed[0], view.focused_candidate(), "map_route: confirm_id")
	# 空格（jump 动作）不触发确认。
	var space := InputEventAction.new()
	space.action = &"jump"
	space.pressed = true
	confirmed[0] = -1
	view._unhandled_input(space)
	_assert_eq(confirmed[0], -1, "map_route: space_no_confirm")

	# 查看模式不产生候选、不响应确认。
	view.setup(graph, MapView.Mode.VIEW, graph.start_id, [graph.start_id])
	_assert_eq(view.candidate_ids().size(), 0, "map_view: no_candidates")
	confirmed[0] = -1
	view._unhandled_input(confirm)
	_assert_eq(confirmed[0], -1, "map_view: readonly")
	view.queue_free()


# --- 商店（扣款 / 售罄 / 重随）----------------------------------------------

func _test_shop() -> void:
	var shop := ShopMenu.new()
	add_child(shop)
	shop.setup_shop(314159)
	shop.open()
	_assert_true(shop.is_open, "shop: open")
	_assert_eq(shop._slots.size(), 4, "shop: four_slots")

	var relic_slots := 0
	var consumable_slots := 0
	var tail_slots := 0
	for slot in shop._slots:
		match slot.kind:
			"relic":
				relic_slots += 1
			"potion", "cleanse":
				consumable_slots += 1
			"key", "reroll":
				tail_slots += 1
	_assert_eq(relic_slots, 2, "shop: two_relic_slots")
	_assert_eq(consumable_slots, 1, "shop: one_consumable")
	_assert_eq(tail_slots, 1, "shop: key_or_service")

	# 扣款：买一个可负担货位。
	var target := -1
	for i in shop._slots.size():
		var slot := shop._slots[i]
		if slot.kind == "relic" and not slot.sold:
			target = i
			break
	_assert_true(target >= 0, "shop: relic_slot_exists")
	if target >= 0:
		var slot := shop._slots[target]
		GameState.gold = int(slot.price) + 10
		var before := GameState.gold
		shop._on_buy(target)
		_assert_eq(GameState.gold, before - int(slot.price), "shop: gold_deducted")
		_assert_true(shop._slots[target].sold, "shop: sold")
		# 重复购买 → 售罄提示。
		shop._on_buy(target)
		_assert_true(String(shop._hint_label.text).contains("售罄"), "shop: sold_out_hint")
		# 遗物入包。
		_assert_true(GameState.relics.has(shop._slots[target].id), "shop: relic_owned")

	# 金币不足 → 具体原因。
	var poor := -1
	for i in shop._slots.size():
		if not shop._slots[i].sold and shop._slots[i].kind != "reroll":
			poor = i
			break
	if poor >= 0:
		GameState.gold = 0
		shop._on_buy(poor)
		_assert_true(String(shop._hint_label.text).contains("金币不足"), "shop: poor_hint")

	# 重随：刷新前 3 个货位且价格 +10。
	var reroll_index := -1
	for i in shop._slots.size():
		if shop._slots[i].kind == "reroll":
			reroll_index = i
	if reroll_index >= 0:
		GameState.gold = 1000
		var old_names := []
		for i in mini(3, shop._slots.size()):
			old_names.append(shop._slots[i].id if shop._slots[i].kind == "relic" else shop._slots[i].name)
		var old_price := int(shop._slots[reroll_index].price)
		shop._on_buy(reroll_index)
		_assert_eq(int(shop._slots[reroll_index].price), old_price + 10, "shop: reroll_price_up")
		var changed := false
		for i in mini(3, shop._slots.size()):
			var current = shop._slots[i].id if shop._slots[i].kind == "relic" else shop._slots[i].name
			if i < old_names.size() and current != old_names[i]:
				changed = true
		_assert_true(changed, "shop: reroll_refreshed")

	# 钥匙：本店已购标志（限购 1 把不依赖全局 GameState.keys）。
	var key_index := -1
	for i in shop._slots.size():
		if shop._slots[i].kind == "key":
			key_index = i
	if key_index >= 0:
		GameState.gold = 1000
		shop._on_buy(key_index)
		_assert_true(bool(shop._slots[key_index].get("purchased", false)), "shop_key: purchased_flag")
		shop._on_buy(key_index)
		# 已购货位按 §14.7 标「已售罄」；限购由本店 purchased 标志记录，与全局 keys 无关。
		_assert_true(String(shop._hint_label.text).contains("售罄"), "shop_key: per_shop_limit")

	Engine.time_scale = 1.0
	shop.close()
	await get_tree().create_timer(0.2, true, false, true).timeout
	GameState.reset_run()


# --- 必选 1（验收 4）--------------------------------------------------------

func _test_must_pick_relic_choice() -> void:
	var choice := RelicChoice.new()
	add_child(choice)
	choice.setup_choice(0, false, 42)
	choice.open()
	_assert_true(choice.is_open, "relic: open")
	_assert_eq(choice._cards.size(), 3, "relic: three_cards")
	var relics_before := GameState.relics.size()

	# Esc / B / M 均无法跳过。
	for keycode in [KEY_ESCAPE, KEY_B, KEY_M]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.pressed = true
		choice._unhandled_input(key)
		_assert_true(choice.is_open, "relic: cannot_close_%d" % keycode)

	# 选一张：入包 + 关闭。
	choice._on_card_confirmed(choice._cards[0])
	_assert_eq(GameState.relics.size(), relics_before + 1, "relic: picked")
	_assert_false(choice.is_open, "relic: closed_after_pick")
	await get_tree().create_timer(0.2, true, false, true).timeout


# --- 独立界面与 UIDirector 入口（验收 1–5）----------------------------------

func _press_escape(overlay: UIOverlay) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	overlay._unhandled_input(key)


func _press_action(overlay: UIOverlay, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	overlay._unhandled_input(event)


func _test_overlays_build() -> void:
	# 验收 5 前置：Master 音量真实值（默认 0 dB → 100%）。
	AudioServer.set_bus_volume_db(0, 0.0)
	AudioServer.set_bus_mute(0, false)

	# --- UIDirector.open_pause() 入口（验收 6：不允许绕过入口）---
	UIDirector.open_pause()
	await get_tree().process_frame
	var pause: UIOverlay = UIDirector._overlay
	_assert_true(pause is PauseScreen, "director: pause_screen")
	_assert_true(pause.is_open, "director: pause_open")
	_assert_eq(pause.layer, 20, "director: pause_layer")

	# 从暂停进设置：暂停保持打开，设置在 21 层。
	UIDirector.open_settings(true)
	await get_tree().process_frame
	var settings: UIOverlay = UIDirector._settings_overlay
	_assert_true(settings is SettingsScreen, "director: settings_screen")
	_assert_true(settings.is_open, "director: settings_open")
	_assert_eq(settings.layer, 21, "director: settings_layer")
	_assert_true(pause.is_open, "settings_from_pause: pause_kept")

	# 分类单选过滤（v0.53）：默认音频，只显示当前分类；切换销毁重建 + 焦点回第一项。
	_assert_eq(settings.current_category, SettingsScreen.Category.AUDIO, "settings: default_audio")
	var master_slider: HSlider = settings._controls[0]
	_assert_true(is_equal_approx(master_slider.value, db_to_linear(AudioServer.get_bus_volume_db(0)) * 100.0),
		"settings: volume_slider_real_value")
	_assert_eq(settings._right.get_child_count(), 3, "settings: audio_rows_only")
	_assert_eq(settings._controls.size(), 4, "settings: focus_audio_plus_back")
	_assert_eq(settings._focus.index, 0, "settings: focus_first")
	# 分类按钮规格与选中态（v0.53）：200×48、容器 240、选中左 4px 米黄竖条。
	_assert_eq(settings._category_buttons.size(), 4, "settings: four_categories")
	_assert_eq(settings._category_buttons[0].custom_minimum_size, Vector2(200, 48),
		"settings: category_button_size")
	_assert_eq((settings._category_buttons[0].get_parent() as Control).custom_minimum_size,
		Vector2(240, 0), "settings: category_column_240")
	var selected_style: StyleBoxFlat = settings._category_buttons[0].get_theme_stylebox("normal")
	_assert_eq(selected_style.border_width_left, 4, "settings: selected_left_bar")
	# 上 / 下在当前分类内循环，返回按钮恒为最后一项（v0.53）。
	for _i in 3:
		settings._focus.move(Vector2i(0, 1))
	_assert_true(settings._focus.focused_control() == settings._back_button, "settings: down_reaches_back")
	settings._focus.move(Vector2i(0, 1))
	_assert_true(settings._focus.focused_control() == settings._controls[0], "settings: down_wraps_to_first")
	# 左键 → 循环到辅助（灰字占位唯一行，无控件）。
	_press_action(settings, &"ui_left")
	_assert_eq(settings.current_category, SettingsScreen.Category.ASSIST, "settings: wrap_to_assist")
	_assert_eq(settings._right.get_child_count(), 1, "settings: assist_placeholder_only")
	_assert_true(settings._focus.focused_control() == settings._back_button, "settings: assist_focus_back")
	# 右键依次 音频 → 画面 → 操作。
	_press_action(settings, &"ui_right")
	_assert_eq(settings.current_category, SettingsScreen.Category.AUDIO, "settings: right_wraps_to_audio")
	_press_action(settings, &"ui_right")
	_assert_eq(settings.current_category, SettingsScreen.Category.VIDEO, "settings: video_category")
	_assert_eq(settings._right.get_child_count(), 2, "settings: video_rows_only")
	_press_action(settings, &"ui_right")
	_assert_eq(settings.current_category, SettingsScreen.Category.CONTROLS, "settings: controls_category")
	_assert_eq(settings._right.get_child_count(), 8, "settings: controls_rows_only")
	# 手柄 LB / RB（肩键走 tab_pressed → 分类切换）。
	settings._focus.tab_pressed.emit(-1)
	_assert_eq(settings.current_category, SettingsScreen.Category.VIDEO, "settings: lb_switch")
	# 返回按钮任何分类可达（在焦点列表内）。
	_assert_true(settings._focus.controls.has(settings._back_button), "settings: back_reachable")

	# 设置 Esc → 回到暂停；暂停 Esc → 全关（验收 2）。
	_press_escape(settings)
	_assert_false(settings.is_open, "settings_from_pause: closed")
	_assert_true(pause.is_open, "settings_from_pause: back_to_pause")
	_press_escape(pause)
	_assert_false(pause.is_open, "pause: closed")
	await get_tree().create_timer(0.2, true, false, true).timeout

	# --- HUD 设置按钮路径：open_settings(false) 关闭回战斗 ---
	UIDirector.open_pause()
	await get_tree().process_frame
	var pause_hud: UIOverlay = UIDirector._overlay
	UIDirector.open_settings(false)
	await get_tree().process_frame
	var settings_hud: UIOverlay = UIDirector._settings_overlay
	_assert_true(settings_hud != null and settings_hud.is_open, "settings_from_hud: open")
	_assert_false(pause_hud.is_open, "settings_from_hud: pause_closed")
	_press_escape(settings_hud)
	_assert_false(settings_hud.is_open, "settings_from_hud: closed")
	await get_tree().create_timer(0.2, true, false, true).timeout

	# --- 背包：B 打开、B 关闭、空槽不可聚焦、详情随焦点刷新（验收 3）---
	GameState.add_relic(&"RL-P01")
	GameState.add_relic(&"RL-K02")
	UIDirector.open_inventory()
	await get_tree().process_frame
	var inventory: UIOverlay = UIDirector._overlay
	_assert_true(inventory is InventoryScreen, "director: inventory_screen")
	_assert_true(inventory.is_open, "inventory: open")
	_assert_eq(inventory._grid.get_child_count(), 24, "inventory: 24_slots")
	_assert_eq(inventory.focusables().size(), 2, "inventory: empty_slots_unfocusable")
	# 焦点绑定即刷新详情（focus_changed）。
	_assert_true(String(inventory._detail_name.text) != "遗物详情", "inventory: detail_refresh_on_focus")
	_press_action(inventory, &"inventory")
	_assert_false(inventory.is_open, "inventory: close_on_b")
	await get_tree().create_timer(0.2, true, false, true).timeout

	# --- 地图：M 打开、查看尺寸 1800 × 820、M 关闭（验收 4）---
	UIDirector.open_map()
	await get_tree().process_frame
	var map_screen: UIOverlay = UIDirector._overlay
	_assert_true(map_screen is MapScreen, "director: map_screen")
	_assert_true(map_screen.is_open, "map_screen: open")
	_assert_true(map_screen._map_view.area_size == MapScreen.AREA_VIEW, "map_screen: view_size_1800x820")
	_assert_eq(map_screen._map_view.mode, MapView.Mode.VIEW, "map_screen: readonly")
	_press_action(map_screen, &"map")
	_assert_false(map_screen.is_open, "map_screen: close_on_m")
	await get_tree().create_timer(0.2, true, false, true).timeout
	GameState.reset_run()

	# Boss 血条 API。
	var boss_bar := BossHealthBar.new()
	add_child(boss_bar)
	boss_bar.show_boss("深渊看守", 400, 2)
	boss_bar.set_hp(150)
	boss_bar.notify_phase("第二阶段")
	boss_bar.set_elite_ratio(null, 0.5)
	boss_bar.hide_bar()
	boss_bar.queue_free()

	# 插页（3 s 防误触常量）。
	_assert_eq(Interstitial.INPUT_LOCK_SECONDS, 3.0, "interstitial: input_lock")

	# 死亡结算：死因字段齐全（验收 6 的数据层）。
	GameState.death_info = {
		"enemy": "深渊猎犬", "move": "撕咬", "amount": 23,
		"attack_kind": CombatTypes.AttackKind.HEAVY, "crit": false,
	}
	_assert_true(GameState.death_info.has("enemy"), "death: has_enemy")
	_assert_true(GameState.death_info.has("move"), "death: has_move")
	_assert_true(not String(GameState.death_info.move).is_empty(), "death: move_not_empty")
	var summary := DeathSummary.new()
	add_child(summary)
	summary.open()
	_assert_true(summary.is_open, "death: open")
	# 布局（v0.56）：内容顶部 y=120 / 底部预留；按钮区脱离内容流、底部居中锚定（距屏底 120）。
	_assert_eq(summary._column.offset_top, 120, "death: column_top_120")
	_assert_eq(summary._column.offset_left, 360, "death: column_left_360")
	_assert_eq(summary._column.offset_right, -360, "death: column_right_360")
	_assert_eq(summary._column.offset_bottom, -220, "death: column_bottom_reserve")
	_assert_true(summary._buttons_row.get_parent() != summary._column, "death: buttons_out_of_flow")
	_assert_true(is_equal_approx(summary._buttons_row.anchor_top, 1.0)
		and is_equal_approx(summary._buttons_row.anchor_bottom, 1.0), "death: buttons_bottom_anchored")
	_assert_eq(summary._buttons_row.offset_bottom, -120, "death: buttons_margin_120")
	# 死因两行（v0.55）：死于敌人 + 幕列；无招式名与最后一击。
	var summary_texts: Array[String] = []
	_collect_label_texts(summary.root, summary_texts)
	_assert_true(summary_texts.any(func(t: String) -> bool: return t.begins_with("死于：")),
		"death: cause_enemy_line")
	_assert_true(summary_texts.any(func(t: String) -> bool: return t.begins_with("幕：Act")),
		"death: cause_act_column_line")
	_assert_false(summary_texts.any(func(t: String) -> bool:
		return t.contains("最后一击") or t.contains("撕咬")), "death: no_move_or_last_hit")
	summary.close()
	await get_tree().create_timer(0.2, true, false, true).timeout

	# --- M1-2/v0.66 B：room_cleared 消费流（清房不弹图，走出口门才弹选路）---
	# 测试进程 current_scene 不在流程宿主组 → UIDirector 防护拦截；临时挂组放行本流。
	RunManager.auto_reload_scene = false
	get_tree().current_scene.add_to_group(&"run_flow_host")
	RunManager.start_run(20261211)
	# act_started 立即弹开局选路（M1-2 新行为）：先验证，再关闭测清房走门流。
	await get_tree().process_frame
	var opening: UIOverlay = UIDirector._overlay
	_assert_true(opening is MapRouteOverlay, "m12: act_started_route")
	opening.close()
	await get_tree().create_timer(0.2, true, false, true).timeout
	# 关闭后 _take_over 的自动置空必须生效，否则清房守卫会卡死。
	_assert_true(UIDirector._overlay == null, "m12: overlay_cleared_after_close")
	# 清房后不再定时弹图（v0.66 B）：等 1.4 s（旧 ROUTE_DELAY=1.0）仍无浮层。
	EventBus.room_cleared.emit()
	await get_tree().create_timer(1.4, true, false, true).timeout
	_assert_true(UIDirector._overlay == null, "m12: cleared_no_auto_route")
	# 玩家走进出口门（room_exit_reached）→ 弹选路。
	EventBus.room_exit_reached.emit()
	await get_tree().create_timer(0.2, true, false, true).timeout
	var route: UIOverlay = UIDirector._overlay
	_assert_true(route is MapRouteOverlay, "m12: route_overlay_open")
	_assert_true(route != null and route.is_open, "m12: route_open_flag")
	# 重复 emit 不再叠加（_overlay 守卫 + 打开即消费）= 恰好一次。
	EventBus.room_exit_reached.emit()
	await get_tree().create_timer(0.4, true, false, true).timeout
	_assert_true(UIDirector._overlay == route, "m12: route_exactly_once")
	route.close()
	await get_tree().create_timer(0.2, true, false, true).timeout
	get_tree().current_scene.remove_from_group(&"run_flow_host")

	# --- M1-2：胜利结算构建（终幕通关弹层，30 层独立）---
	var victory := VictorySummary.new()
	add_child(victory)
	victory.open()
	_assert_true(victory.is_open, "victory: open")
	_assert_eq(victory.layer, 30, "victory: layer_30")
	var victory_texts: Array[String] = []
	_collect_label_texts(victory.root, victory_texts)
	_assert_true(victory_texts.any(func(t: String) -> bool: return t == "深渊制霸"), "victory: title")
	_assert_true(victory_texts.any(func(t: String) -> bool: return t.begins_with("本次构筑")),
		"victory: build_section")
	_assert_true(victory_texts.any(func(t: String) -> bool: return t.begins_with("金币")),
		"victory: resources_line")
	victory.close()
	await get_tree().create_timer(0.2, true, false, true).timeout

	# 事件表：每事件必有离开选项（§10.2 保底）。
	for event in EventTable.EVENTS:
		var has_leave := false
		for option in event.options:
			if String(option.text).begins_with("C 离开") or String(option.text).contains("离去"):
				has_leave = true
		_assert_true(has_leave, "event_%s: has_leave" % event.id)


## 递归收集子树内全部 Label 文本（死因两行断言用）。
func _collect_label_texts(node: Node, out: Array[String]) -> void:
	if node is Label:
		out.append(String((node as Label).text))
	for child in node.get_children():
		_collect_label_texts(child, out)


func _assert_true(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func _assert_false(value: bool, label: String) -> void:
	_assert_true(not value, label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, expected, actual])

# UIDirector：局内界面调度（《设计文档》§14.1.1 / §14.3）。
# 同一时刻只允许一个 20 / 25 层界面，打开新界面先关旧界面；30 层（插页 / 死亡结算 / 胜利）独立。
# 触发流：清房 → 遗物三选一（精英 / 小 Boss）→ 祝福二选一（小 Boss）→ 幕间插页 → 推进；
# 开局 / 新幕 act_started → 立即弹地图选路（M1-2）；
# 战斗房清空 → 玩家走进出口门洞（room_exit_reached）→ 弹地图选路（v0.66 B 走门触发制）；
# 玩家死亡 0.6 s 后进死亡结算；终幕通关弹胜利结算。
# 防护（M1-2）：触发流只对真实流程场景放行（run_room / run_flow_host 组），
# headless 测试场景不在组内，emit 这些信号不会弹浮层（time_scale = 0 会冻结测试）。
extends Node

## 玩家死亡到弹出结算的延迟。
const DEATH_DELAY := 0.6


var _overlay: UIOverlay = null
## 21 层设置界面独立记录（可与 20 层暂停并存）。
var _settings_overlay: UIOverlay = null
var _loot_counter := 0
var _event_counter := 0


func _ready() -> void:
	EventBus.room_cleared.connect(_on_room_cleared)
	EventBus.room_exit_reached.connect(_on_room_exit_reached)
	EventBus.player_died.connect(_on_player_died)
	EventBus.act_completed.connect(_on_act_completed)
	EventBus.act_started.connect(_on_act_started)


## 触发流场景防护（M1-2）：当前场景须是流程宿主（房间 / 选角）才放行弹层。
func _flow_allowed() -> bool:
	var scene := get_tree().current_scene
	return scene != null and (scene.is_in_group(&"run_room") or scene.is_in_group(&"run_flow_host"))


# --- 打开 / 关闭 ------------------------------------------------------------

func _close_current() -> void:
	if _overlay != null and is_instance_valid(_overlay) and _overlay.is_open:
		_overlay.close()
	_overlay = null


## 打开并替换当前 20 / 25 层界面。
## 关闭后自动清 _overlay（M1-2）：否则关过的浮层残影会卡死
## 「_overlay == null 才弹选路」的清房守卫，第二间房起永远不弹选路。
func _take_over(overlay: UIOverlay) -> UIOverlay:
	_close_current()
	overlay.open()
	overlay.closed.connect(func() -> void:
		if _overlay == overlay:
			_overlay = null
	, CONNECT_ONE_SHOT)
	_overlay = overlay
	return overlay


## 当前界面关闭后执行（用于清房奖励串行流）。
func _after_current_close(next: Callable) -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.closed.connect(next, CONNECT_ONE_SHOT)
	else:
		next.call()


# --- 各界面入口 -------------------------------------------------------------

## 背包界面（B），层级 20。
func open_inventory() -> void:
	_take_over(InventoryScreen.new())


## 地图界面（M），层级 20，只读模式。
func open_map() -> void:
	if RunManager.graph == null:
		return
	_take_over(MapScreen.new())


## 暂停界面（Esc / HUD 设置按钮先开暂停再进设置），层级 20。
func open_pause() -> void:
	_take_over(PauseScreen.new())


## 设置界面（层级 21）。from_pause = true：暂停保持打开，关闭设置回到暂停；
## false：先关当前 20 / 25 层界面，关闭设置回战斗。
func open_settings(from_pause := false) -> void:
	if _settings_overlay != null and is_instance_valid(_settings_overlay) and _settings_overlay.is_open:
		return
	if not from_pause:
		_close_current()
	var screen := SettingsScreen.new()
	screen.from_pause = from_pause
	screen.open()
	_settings_overlay = screen
	screen.closed.connect(func() -> void:
		if _settings_overlay == screen:
			_settings_overlay = null
	)


func open_map_route() -> void:
	if RunManager.graph == null:
		return
	var node := RunManager.current_node()
	if node == null or node.next.is_empty():
		return
	_take_over(MapRouteOverlay.new())


func open_relic_choice(quality_boost := false) -> void:
	_loot_counter += 1
	var choice := RelicChoice.new()
	choice.setup_choice(RunManager.act_index, quality_boost,
		hash([RunManager.run_seed, &"relic", _loot_counter]))
	_take_over(choice)


func open_boon_choice() -> void:
	_loot_counter += 1
	var choice := BoonChoice.new()
	choice.setup_choice(hash([RunManager.run_seed, &"boon", _loot_counter]))
	_take_over(choice)


func open_shop() -> void:
	_event_counter += 1
	var shop := ShopMenu.new()
	shop.setup_shop(hash([RunManager.run_seed, &"shop", _event_counter]))
	_take_over(shop)


func open_event(event: Dictionary) -> void:
	_event_counter += 1
	var panel := EventPanel.new()
	panel.setup_event(event, hash([RunManager.run_seed, &"event", _event_counter]))
	_take_over(panel)


func show_interstitial(act_index: int) -> void:
	var interstitial := Interstitial.new()
	interstitial.setup_act(act_index)
	# 30 层独立，不占用 20 / 25 名额。
	interstitial.open()


# --- 触发流 -----------------------------------------------------------------

func _on_room_cleared() -> void:
	# 防护：非流程场景（headless 测试）不弹任何界面。
	if not _flow_allowed():
		return
	var node := RunManager.current_node()
	if node == null or RunManager.is_run_over:
		return
	match node.type:
		RunMapNode.Type.ELITE:
			# 精英房清空 → 遗物三选一（品质提升）；选路改走出口门触发（v0.66 B）。
			open_relic_choice(true)
		RunMapNode.Type.COMBAT, RunMapNode.Type.TREASURE, RunMapNode.Type.EVENT, RunMapNode.Type.SHOP:
			pass  # v0.66 B：清房不再定时弹图，等玩家走进出口门（room_exit_reached）。
		_:
			pass  # Boss 房奖励流走 act_completed。


## 出口门触发（v0.66 B）：玩家走进已解锁的出口门洞 → 弹地图选路（金币可从容拾取）。
func _on_room_exit_reached() -> void:
	# 防护：非流程场景（headless 测试）不弹任何界面。
	if not _flow_allowed():
		return
	# 已有浮层 / 已终局 / 无图：不弹。
	if _overlay != null or RunManager.is_run_over or RunManager.graph == null:
		return
	open_map_route()


func _on_act_completed(_act_index: int) -> void:
	# 防护：非流程场景（headless 测试）不弹任何界面。
	if not _flow_allowed():
		return
	# 小 Boss 清空：遗物三选一 → 祝福二选一 → 幕间插页（终幕改为胜利结算）。
	open_relic_choice(false)
	_after_current_close(func() -> void:
		open_boon_choice()
		_after_current_close(func() -> void:
			if RunManager.act_index >= RunManager.MAX_ACTS - 1:
				# 终幕通关：胜利结算（M1-2 用简洁版，构筑回顾在 M2 完善）。
				var victory := VictorySummary.new()
				victory.open()
			else:
				show_interstitial(RunManager.act_index)
		)
	)


## 开局 / 推进新幕（M1-2）：当前节点是路线起点，立即弹地图选路。
func _on_act_started(_act_index: int) -> void:
	# 防护：非流程场景（headless 测试）不弹任何界面。
	if not _flow_allowed():
		return
	open_map_route()


func _on_player_died() -> void:
	# 防护：非流程场景（headless 测试）不弹结算、不进入等待循环。
	if not _flow_allowed():
		return
	# §14.12：致死一击慢镜头结束后 0.6 s 弹结算；等慢镜头恢复（5 s 兜底），再延迟弹出。
	var waited := 0.0
	while Engine.time_scale < 0.9 and waited < 5.0 and RunManager.is_run_over:
		await get_tree().create_timer(0.1, true, false, true).timeout
		waited += 0.1
	var timer := get_tree().create_timer(DEATH_DELAY, true, false, true)
	timer.timeout.connect(func() -> void:
		if RunManager.is_run_over:
			var summary := DeathSummary.new()
			summary.open()
	)

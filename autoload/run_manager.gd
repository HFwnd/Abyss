# RunManager：一局的进度状态机（M1 §A1，《设计文档》§7.1/7.6）。
# 持有 run_seed / act_index / 当前幕 RunMapGraph / current_node_id / visited_path，
# 负责幕推进、房间切换与死亡重置；同一 run_seed 一局内可复现。
extends Node

const MAX_ACTS := 3
## Run 循环的唯一战斗场景（M1-2：所有地图节点都进这里，按节点类型抽模板）。
const ROOM_SCENE := "res://scenes/rooms/m1_room.tscn"

var run_seed := 0
## -1 表示尚未开局；0 = Act1。
var act_index := -1
var graph: RunMapGraph = null
var current_node_id := -1
## 本幕已走路径（含当前节点），按访问顺序；进新幕时清空。
var visited_path: Array[int] = []
## 死亡或通关后置位；下一次房间加载时整局重开（roguelite）。
var is_run_over := false
## 幕 Boss 已结算、等待插页确认后推进下一幕。
var _awaiting_advance := false
## 选路待命（M1-2）：开局 / 新幕后置位——当前节点是路线起点而非实际进入的房间。
## 房间场景据此只搭安静背景不激活战斗，选路确认（enter_node）后解除。
var awaiting_route := false
## 幕内持久模板池（定义 §4：反重复按「玩家实际走的路径」逐房累计，跨房间不重置）。
var template_pool: RoomTemplatePool = null
## 场景切换开关（M1-2）：headless 逻辑测试关掉，避免 enter_node 真的替换测试场景。
var auto_reload_scene := true


func _ready() -> void:
	EventBus.player_died.connect(on_player_died)


## 确保有进行中的一局：首次进入与死亡重置都走这里，由房间场景在 _ready 调用。
func ensure_run() -> void:
	if act_index < 0 or graph == null or is_run_over:
		start_run()


## 开新局。seed_value < 0 时随机取种。
func start_run(seed_value: int = -1) -> void:
	run_seed = seed_value if seed_value >= 0 else randi()
	is_run_over = false
	_awaiting_advance = false
	act_index = 0
	visited_path.clear()
	GameState.reset_run()
	_start_act()


func current_node() -> RunMapNode:
	if graph == null:
		return null
	return graph.get_node_data(current_node_id)


func can_enter(node_id: int) -> bool:
	var node := current_node()
	return node != null and node.next.has(node_id)


## 地图选路（A4 接入）：进入当前节点的某条出边对应房间并切换场景。
func enter_node(node_id: int) -> bool:
	if not can_enter(node_id):
		push_error("RunManager: 节点 %d 不是当前节点的出边" % node_id)
		return false
	current_node_id = node_id
	visited_path.append(node_id)
	# 真正踏进房间：解除选路待命，此后房间场景按实际节点抽模板开战。
	awaiting_route = false
	EventBus.room_entered.emit(node_id)
	_reload_room()
	return true


## 幕 Boss 被击杀后由 Boss 房调用（A5 接入）：发结算信号；下一幕由插页确认后 advance_act 推进。
func on_boss_defeated() -> void:
	if current_node() == null or current_node().type != RunMapNode.Type.BOSS:
		push_error("RunManager: 当前不在 Boss 房却收到 on_boss_defeated")
		return
	_awaiting_advance = act_index < MAX_ACTS - 1
	EventBus.act_completed.emit(act_index)
	if act_index >= MAX_ACTS - 1:
		is_run_over = true
		EventBus.run_completed.emit()


## 幕间插页确认后推进下一幕（UIDirector 调用）。
func advance_act() -> void:
	if act_index < 0 or act_index >= MAX_ACTS - 1 or not _awaiting_advance:
		return
	_awaiting_advance = false
	act_index += 1
	visited_path.clear()
	_start_act()


## 死亡只标记整局结束；实际重置发生在 R 键重载场景后的 ensure_run。
func on_player_died() -> void:
	is_run_over = true


## 幕种子：由 run_seed 与幕号派生，保证同 run_seed 每幕图可复现。
func act_seed() -> int:
	return hash([run_seed, act_index])


func _start_act() -> void:
	var generator := RunMapGenerator.new()
	graph = generator.generate(act_index, act_seed())
	current_node_id = graph.start_id
	visited_path.append(current_node_id)
	template_pool = RoomTemplatePool.new(act_index)
	# 新一幕从路线起点开始：进入选路待命（UIDirector 订阅 act_started 弹选路）。
	awaiting_route = true
	EventBus.act_started.emit(act_index)


func _reload_room() -> void:
	# M1-2：房间场景统一是 m1_room.tscn。已在房间内 → 原地重载（换下一间）；
	# 从选角 / 结算等其它场景进入 → 直接切换过去。
	if not auto_reload_scene:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.is_in_group(&"run_room"):
		get_tree().call_deferred("reload_current_scene")
	else:
		get_tree().change_scene_to_file.call_deferred(ROOM_SCENE)

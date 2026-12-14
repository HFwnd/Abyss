# 打击停顿：短暂压低 time_scale，并在结束时恢复。
# 用 ignore_time_scale 的计时器，避免停顿期间计时器自己也被拖慢。
extends Node

## 闪避慢动作结束（且确实由自己恢复 time_scale）时广播，玩家用它解除防重入标记。
signal dodge_slowmo_ended

var _token := 0
var _death_slowmo := false
## 子弹时间是否生效中（泠完美闪避）。hitstop / 死亡慢镜头接管时立即结束。
var bullet_time_active := false
## 子弹时间的世界倍率（泠 0.15）；玩家按 1/scale 反向补偿回真实时间。
var bullet_time_scale := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func hitstop(duration: float) -> void:
	if duration <= 0.0:
		return
	_token += 1
	var mine := _token
	# 打击停顿接管时间轴：子弹时间（若有）提前结束，全场冻结。
	_end_bullet_time()
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	if mine == _token:
		Engine.time_scale = 1.0
		# 被停顿顶掉的慢动作在此收尾：广播结束，玩家侧解除防重入等状态。
		dodge_slowmo_ended.emit()


# 完美闪避 / 子弹时间：和 hitstop 共用令牌，后触发的效果覆盖前一个。
# 只有最终赢得令牌、真的恢复了 time_scale 的那次才广播结束信号。
# bullet_time = true 表示主角豁免（泠）：物理频率拉高，玩家侧反向补偿，世界单独变慢。
func dodge_slowmo(duration: float, scale: float, bullet_time := false) -> void:
	if duration <= 0.0:
		return
	_token += 1
	var mine := _token
	bullet_time_active = bullet_time
	bullet_time_scale = scale
	if bullet_time:
		# 主角豁免：物理 tick 提到 60/scale，真实 tick 仍 60/s，玩家每 tick 位移可控（防隧穿）。
		Engine.physics_ticks_per_second = int(ceil(60.0 / scale))
	Engine.time_scale = clampf(scale, 0.05, 1.0)
	await get_tree().create_timer(duration, true, false, true).timeout
	if mine == _token:
		_end_bullet_time()
		Engine.time_scale = 1.0
		dodge_slowmo_ended.emit()


# 致死一击：持续慢镜头，直到尸体落地时由 Dead 状态调用 end_death_slowmo()。
func death_slowmo(scale: float) -> void:
	_token += 1
	_death_slowmo = true
	_end_bullet_time()
	Engine.time_scale = clampf(scale, 0.05, 1.0)


func end_death_slowmo() -> void:
	if not _death_slowmo:
		return
	_death_slowmo = false
	_token += 1
	Engine.time_scale = 1.0


func reset_time_scale() -> void:
	_death_slowmo = false
	_token += 1
	_end_bullet_time()
	Engine.time_scale = 1.0


## 结束子弹时间：恢复默认物理频率。time_scale 由各接管方自行恢复。
func _end_bullet_time() -> void:
	if not bullet_time_active:
		return
	bullet_time_active = false
	Engine.physics_ticks_per_second = 60

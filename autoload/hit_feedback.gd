# 打击停顿：短暂压低 time_scale，并在结束时恢复。
# 用 ignore_time_scale 的计时器，避免停顿期间计时器自己也被拖慢。
extends Node

## 闪避慢动作结束（且确实由自己恢复 time_scale）时广播，玩家用它解除防重入标记。
signal dodge_slowmo_ended

var _token := 0
var _death_slowmo := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func hitstop(duration: float) -> void:
	if duration <= 0.0:
		return
	_token += 1
	var mine := _token
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	if mine == _token:
		Engine.time_scale = 1.0


# 完美闪避 / 子弹时间：和 hitstop 共用令牌，后触发的效果覆盖前一个。
# 只有最终赢得令牌、真的恢复了 time_scale 的那次才广播结束信号。
func dodge_slowmo(duration: float, scale: float) -> void:
	if duration <= 0.0:
		return
	_token += 1
	var mine := _token
	Engine.time_scale = clampf(scale, 0.05, 1.0)
	await get_tree().create_timer(duration, true, false, true).timeout
	if mine == _token:
		Engine.time_scale = 1.0
		dodge_slowmo_ended.emit()


# 致死一击：持续慢镜头，直到尸体落地时由 Dead 状态调用 end_death_slowmo()。
func death_slowmo(scale: float) -> void:
	_token += 1
	_death_slowmo = true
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
	Engine.time_scale = 1.0

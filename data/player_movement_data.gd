# 玩家移动参数。禁止把数值散落在状态脚本里。
class_name PlayerMovementData
extends Resource

@export_group("跑动")
@export var run_speed := 420.0
@export var acceleration := 4800.0
@export var deceleration := 6400.0

@export_group("跳跃")
@export var jump_velocity := -1080.0
@export var gravity := 4000.0
@export var max_fall_speed := 1450.0
## 下落阶段额外重力倍率（<1 更飘）；只影响下落，不改变起跳高度。
@export var fall_gravity_scale := 0.8
@export var double_jump_velocity := -920.0
@export var max_air_jumps := 1
@export var coyote_time := 0.08
@export var input_buffer := 0.10

@export_group("冲刺")
@export var dash_speed := 1520.0
@export var dash_duration := 0.14
@export var dash_count := 2
@export var dash_recharge_time := 0.35
@export var dash_exhausted_lock := 0.80
@export var dash_invuln_delay := 0.04
@export var dash_invuln_time := 0.10

@export_group("受击")
@export var hurt_stagger := 0.30
@export var hurt_invuln := 0.80
@export var hurt_knockback := 280.0

@export_group("攻击输入")
## 地面长按普攻达到该时长后触发重击；短按释放则触发轻击。
@export var heavy_hold_time := 0.15

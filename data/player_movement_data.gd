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
# 土狼时间与输入缓冲是全局手感参数：放在 Player 基类常量（COYOTE_TIME / INPUT_BUFFER），
# 不作为本资源的导出项，禁止写进 fu_movement / ling_movement 专属资源。

@export_group("冲刺")
## 冲刺基线（两主角同值，见《主角数值》表）；角色差异只写各自 movement 资源。
@export var dash_speed := 1050.0
@export var dash_duration := 0.23
@export var dash_count := 2
## 每次离地后最多可用的空中冲刺次数；冷却只恢复冲刺次数，不恢复空中次数。
@export var max_air_dashes := 2
@export var dash_recharge_time := 0.35
@export var dash_exhausted_lock := 0.80
@export var dash_invuln_delay := 0.04
@export var dash_invuln_time := 0.10

@export_group("受击")
@export var hurt_stagger := 0.30
@export var hurt_invuln := 0.80
## 轻击：只出僵直的水平推力，不击飞。
@export var hurt_light_knockback := Vector2(180.0, 0.0)
## 重击：击飞，可在空中受身恢复。
@export var hurt_heavy_knockback := Vector2(280.0, -720.0)
## 被抓取的控制时长。
@export var grab_duration := 0.5
## 被抓取期间的无敌时间。
@export var grab_invuln := 0.5
## 抓取释放时的击飞。
@export var grab_release_knockback := Vector2(360.0, -760.0)
## 玩家死亡时的击飞。
@export var death_knockback := Vector2(420.0, -900.0)

@export_group("空中受身")
## 受身时保留的水平速度比例。
@export var air_recover_h_ratio := 0.3
## 受身向上速度。
@export var air_recover_velocity_y := -420.0
## 受身附带的无敌时间。
@export var air_recover_invuln := 0.25

@export_group("攻击输入")
## 地面长按普攻达到该时长后触发重击；短按释放则触发轻击。
@export var heavy_hold_time := 0.15

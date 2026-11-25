# 玩家资源数据（M0 仅魔力）。
class_name PlayerStatsData
extends Resource

@export_group("魔力")
@export var max_mp := 100.0
## 停止消耗后多久开始回复。
@export var mp_regen_delay := 2.5
@export var mp_regen_rate := 35.0

@export_group("SP")
@export var max_sp := 100.0

@export_group("格挡 / 能量")
@export var max_energy := 100.0
@export var max_block := 100.0
## 格挡期间每秒消耗；满条 100 约 2 s。
@export var block_drain_rate := 50.0
## 非格挡时每秒回复。
@export var block_regen_rate := 15.0
@export var block_regen_delay := 1.0

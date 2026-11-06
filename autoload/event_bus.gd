# 全局事件总线：遗物、UI 与战斗只订阅，不互相直接引用。
extends Node

signal damage_dealt(target: Node, amount: int, is_crit: bool)
signal enemy_died(enemy_id: StringName, at: Vector2)
signal player_hurt(amount: int)
signal player_died()
signal request_hitstop(duration: float)
signal request_shake(strength: float, duration: float)
signal time_slow_started(duration: float, scale: float, bullet_time: bool)
signal room_cleared()
signal feed(message: String)

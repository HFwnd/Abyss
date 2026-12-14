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
## v0.66 B：玩家走进已解锁的出口门洞（m1_room 发出，UIDirector 订阅弹选路）。
signal room_exit_reached()
signal feed(message: String)
# M1 局内流程（RunManager 发出，地图 UI / 房间订阅）。
signal act_started(act_index: int)
signal room_entered(node_id: int)
signal act_completed(act_index: int)
signal run_completed()

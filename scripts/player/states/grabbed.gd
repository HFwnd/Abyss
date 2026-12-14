extends State

var timer := 0.0
var direction := 1.0


func enter(msg := {}) -> void:
	player.play_anim(&"hurt", true)
	player.hitbox.deactivate()
	player.velocity = Vector2.ZERO
	timer = float(msg.get("duration", 0.5))
	direction = float(msg.get("direction", -player.facing))


func physics_update(delta: float) -> void:
	# 被抓取期间被控制住，不能行动。
	player.velocity = Vector2.ZERO
	timer -= delta
	if timer <= 0.0:
		# 释放击飞为真实单位（子弹时间由积分边界统一缩放）。
		player.velocity = Vector2(
			direction * player.movement.grab_release_knockback.x,
			player.movement.grab_release_knockback.y
		)
		state_machine.change_state(&"Hurt", {
			"knockback": player.velocity,
			"can_recover": true,
		})

extends State

var _airborne := false
var _landed := false


func enter(msg := {}) -> void:
	player.play_anim(&"death", true)
	player.hitbox.deactivate()
	player.hurtbox.enabled = false
	player.sprite.modulate.a = 1.0
	player.velocity = msg.get("launch", Vector2.ZERO)
	_airborne = player.velocity.y < 0.0
	_landed = false


func physics_update(delta: float) -> void:
	player.apply_gravity(delta)
	player.velocity.x = move_toward(player.velocity.x, 0.0, 420.0 * delta)

	if player.velocity.y < 0.0:
		_airborne = true
	if not _landed and _airborne and player.is_on_floor() and player.velocity.y >= 0.0:
		_landed = true
		player.velocity.x = 0.0
		# 尸体落地，解除致死慢镜头。
		HitFeedback.end_death_slowmo()

class_name Player
extends CharacterBody2D

## 绋完美格挡窗口：格挡开始后该时长内受击视为完美格挡。
const PERFECT_BLOCK_WINDOW := 0.12

## 特殊键（技能 2）按路线查表：路线技能由 current_route 固定，不可被祝福替换。
## 换路线只在开局，局内不变；&"" 表示该路线无技能（槽位灰显不可释放）。
const ROUTE_SKILLS := {
	&"physical": &"charge_slash",
	&"element": &"element_enchant",
	&"summon": &"summon_book",
	&"shield": &"shield",
	&"combo": &"throwing_sword",
	&"block_counter": &"",
}
## 路线技能兜底表（角色技能表没有的路线技能从这里取；空占位，数值未进表）。
const ROUTE_SKILLS_PATH := "res://data/route_skills.tres"

@export var movement: PlayerMovementData
@export var attack_set: AttackSet
@export var skill_set: SkillSet
@export var stats: PlayerStatsData
@export var manifest_path := "res://assets/characters/ch01_fu/animations/manifest.json"
@export var attack_power := 20.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var state_machine: StateMachine = $StateMachine
@onready var hitbox: Hitbox = $AttackPivot/Hitbox
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: Health = $Health
@onready var camera: Camera2D = $Camera2D

var facing := 1
var dashes := 2
## 当前角色 id（_ready 按 GameState.current_character 装配资源）。
var character_id: StringName = &"ch01_fu"
## 角色占位染色（泠复用绋美术时冷色区分；每帧强制回填，防闪白覆盖）。
var base_tint := Color.WHITE
## 泠的连段记忆：闪避不重置；light_3 走完或受击后归位 light_1。
var combo_next: StringName = &"light_1"
## 手感参数（按角色从 CharacterLibrary 读取：土狼 绋 0.08 / 泠 0.12；输入缓冲 0.10）。
var coyote_time := 0.08
var input_buffer := 0.10
## 子弹时间主角豁免：世界被压到 time_scale 时，玩家逻辑 delta 与速度数值按 1/scale
## 反向补偿回真实时间；hitstop / 死亡慢镜头期间为 1.0（全场停顿照旧）。
var time_comp := 1.0
## 技能 2 当前路线技能（按 GameState.current_route 装配）。
var route_skill: SkillData = null
## 路线技能兜底表（route_skills.tres；二段突刺等配套技能从这里查）。
var route_skill_set: SkillSet = null
## 技能 2 是否可用：数据缺失时槽位保留但灰显，不可释放。
var route_skill_available := false
## 泠连击位移路线的能力解锁表（《设计文档》§5.13；M0 默认全关，M1 路线祝福写入）。
## 键：&"energy_bar"（能量条）/ &"attack_regen"（攻击回能）/
## &"enhanced_ultimate"（强化大招）/ &"dodge_charge"（闪避充能）。
## 后两项本单只做开关位，完整行为随 M1 大招变体 / 祝福 UI 落地。绋不读此表。
var unlocked_abilities: Dictionary = {}
## SP 获得的内置冷却（绋的格挡系 SP 规则共用）。
var sp_gain_cooldown := 0.0
## 完美格挡后的反击窗口计时（绋）。
var perfect_block_timer := 0.0
## 本次格挡已持续时长（完美格挡判定：受击时 hold ≤ 完美窗口）。
var block_hold_time := 0.0
var dash_recharge := 0.0
var exhausted_timer := 0.0
var air_dashes_left := 0
var _was_on_floor := false
var coyote_timer := 0.0
var invuln_timer := 0.0
var jump_buffer := 0.0
var attack_buffer := 0.0
var heavy_buffer := 0.0
var dash_buffer := 0.0
var skill_buffer := 0.0
var special_buffer := 0.0
var _light_hold_time := 0.0
var _light_hold_fired := false
var _light_press_grounded := false
var mp := 100.0
var mp_regen_cooldown := 0.0
var sp := 0.0
var energy := 0.0
var block_meter := 0.0
var block_regen_cooldown := 0.0
var is_blocking := false
var air_jumps_left := 0
var air_attack_available := true
var is_dead := false
var debug_invulnerable := false
var _dodge_slowmo_active := false
var _pending_death_info: Dictionary = {}
var current_attack: AttackData


func _ready() -> void:
	# 按角色装配资源（《主角数值》表 → data/*.tres）：覆盖 player.tscn 里写死的 fu_* 导出值。
	character_id = GameState.current_character
	var cfg := CharacterLibrary.get_config(character_id)
	stats = CharacterLibrary.load_stats(character_id)
	movement = CharacterLibrary.load_movement(character_id)
	attack_set = CharacterLibrary.load_attacks(character_id)
	skill_set = CharacterLibrary.load_skills(character_id)
	manifest_path = CharacterLibrary.manifest_path(character_id)
	base_tint = CharacterLibrary.tint(character_id)
	coyote_time = CharacterLibrary.coyote_time(character_id)
	input_buffer = CharacterLibrary.input_buffer(character_id)
	_setup_route_skill()

	var meta := SpriteFrameLoader.read_meta(manifest_path)
	sprite.sprite_frames = SpriteFrameLoader.build(manifest_path)
	sprite.offset = meta.get("offset", Vector2(0, -85))
	sprite.modulate = base_tint
	sprite.play(&"idle")

	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	hurtbox.health = health
	hurtbox.hit_received.connect(_on_hit_received)
	hurtbox.dodged.connect(_on_dodged)
	hurtbox.lethal_hit.connect(_on_lethal_hit)
	# 慢动作结束的时机由 HitFeedback 统一计时并广播。
	HitFeedback.dodge_slowmo_ended.connect(_on_dodge_slowmo_ended)
	hitbox.source = self
	hitbox.hit_confirmed.connect(_on_attack_hit_confirmed)

	dashes = movement.dash_count
	air_jumps_left = movement.max_air_jumps
	air_dashes_left = movement.max_air_dashes
	_was_on_floor = is_on_floor()
	if stats == null:
		stats = PlayerStatsData.new()
	mp = stats.max_mp
	block_meter = stats.max_block

	GameState.register_player(self)
	GameState.register_camera(camera)
	add_to_group(&"player")
	state_machine.setup(self)
	# 跨房恢复（M1-2）：清房时快照过的战斗资源写回；开局 / 重开快照为空，走满状态。
	apply_run_vitals(GameState.player_vitals)


## 跨房快照（M1-2）：把局内战斗资源打包给 GameState，m1_room 清房结算时调用。
func capture_run_vitals() -> Dictionary:
	return {
		"hp": health.current_health,
		"mp": mp,
		"sp": sp,
		"energy": energy,
		"block_meter": block_meter,
		"unlocked": unlocked_abilities.duplicate(),
	}


## 跨房恢复（M1-2）：新房间生成玩家时还原上一间房的战斗资源。
## 死亡重开走 GameState.reset_run 清空快照，不会把旧血量带进新局。
func apply_run_vitals(vitals: Dictionary) -> void:
	if vitals.is_empty():
		return
	health.current_health = clampi(int(vitals.get("hp", health.max_health)), 1, health.max_health)
	mp = clampf(float(vitals.get("mp", stats.max_mp)), 0.0, stats.max_mp)
	sp = clampf(float(vitals.get("sp", stats.max_sp)), 0.0, stats.max_sp)
	energy = clampf(float(vitals.get("energy", 0.0)), 0.0, stats.max_energy)
	block_meter = clampf(float(vitals.get("block_meter", stats.max_block)), 0.0, stats.max_block)
	var unlocked: Dictionary = vitals.get("unlocked", {})
	for ability in unlocked:
		unlocked_abilities[ability] = true


## 技能 2 路线装配：按 GameState.current_route 查 ROUTE_SKILLS 表；
## 角色技能表优先，route_skills.tres 兜底。数据缺失时槽位保留但不可用
## （warning 一条），禁止回退成蓄力横斩。
func _setup_route_skill() -> void:
	route_skill = null
	route_skill_set = null
	route_skill_available = false
	var skill_id: StringName = ROUTE_SKILLS.get(GameState.current_route, &"")
	if skill_id == &"":
		# block_counter 等无技能路线：槽位灰显，不告警。
		return
	if skill_set != null and skill_set.has_skill(skill_id):
		route_skill = skill_set.get_skill(skill_id)
	else:
		route_skill_set = load(ROUTE_SKILLS_PATH)
		if route_skill_set != null and route_skill_set.has_skill(skill_id):
			route_skill = route_skill_set.get_skill(skill_id)
	if route_skill == null:
		push_warning("Player: 路线技能 %s 数据缺失（route=%s），技能 2 槽位不可用"
				% [skill_id, GameState.current_route])
		return
	route_skill_available = true


## 死亡出口统一走 DeathSummary 结算界面（M1-2）：R 重开由结算界面处理，
## 玩家脚本不再监听 restart 直接重载场景（避免与结算重开双路径竞争）。


func _physics_process(delta: float) -> void:
	# 子弹时间豁免：世界慢 time_scale，玩家按 1/time_scale 反向补偿回真实时间。
	# velocity 永远存「真实单位」；只在 move_and_slide 积分边界临时放大，
	# 调用后按同一帧的 comp 还原（撞墙/天花板回写也一并折算回真实单位，
	# 任何时刻进出子弹时间速度零跳变——单位二义性 bug 的修复核心）。
	if HitFeedback.bullet_time_active:
		time_comp = 1.0 / HitFeedback.bullet_time_scale
	else:
		time_comp = 1.0
	# 主角动画同样豁免：以真实时间播放。
	sprite.speed_scale = time_comp
	var d := delta * time_comp
	if is_dead:
		# 死亡后仍要推进 Dead 状态：击飞、落地、解除慢镜头。
		state_machine.physics_update(d)
		_integrate_move()
		return

	_update_timers(d)
	_update_buffers(d)
	state_machine.physics_update(d)
	_integrate_move()
	_update_ground_transition()
	_update_facing_visual()

	if global_position.y > 2400.0:
		health.take_damage(health.current_health, false, global_position)


## 积分边界：用本帧 comp 放大 velocity 交给物理引擎，再折算回真实单位。
## 必须用同一帧的 comp 换算，不能跨帧混用（子弹时间可能在本帧内开始/结束）。
func _integrate_move() -> void:
	if time_comp != 1.0:
		velocity *= time_comp
		move_and_slide()
		velocity /= time_comp
	else:
		move_and_slide()


func _update_timers(delta: float) -> void:
	invuln_timer = maxf(invuln_timer - delta, 0.0)
	sp_gain_cooldown = maxf(sp_gain_cooldown - delta, 0.0)
	perfect_block_timer = maxf(perfect_block_timer - delta, 0.0)
	health.invulnerable = invuln_timer > 0.0 or debug_invulnerable
	# 受击无敌期间降低人物透明度；颜色保持角色占位染色（泠冷色）。
	sprite.modulate = Color(base_tint.r, base_tint.g, base_tint.b,
			0.5 if health.invulnerable else 1.0)

	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)

	if dashes < movement.dash_count:
		if exhausted_timer > 0.0:
			exhausted_timer = maxf(exhausted_timer - delta, 0.0)
		else:
			dash_recharge += delta
			if dash_recharge >= movement.dash_recharge_time:
				dash_recharge -= movement.dash_recharge_time
				dashes += 1

	# 魔力：停止消耗 2.5 s 后按 35/s 回复。
	if mp_regen_cooldown > 0.0:
		mp_regen_cooldown = maxf(mp_regen_cooldown - delta, 0.0)
	else:
		mp = minf(stats.max_mp, mp + stats.mp_regen_rate * delta)

	# 格挡条：格挡中由 Block 状态消耗，非格挡时回复。
	if not is_blocking:
		if block_regen_cooldown > 0.0:
			block_regen_cooldown = maxf(block_regen_cooldown - delta, 0.0)
		else:
			block_meter = minf(stats.max_block, block_meter + stats.block_regen_rate * delta)


func _update_buffers(delta: float) -> void:
	jump_buffer = maxf(jump_buffer - delta, 0.0)
	attack_buffer = maxf(attack_buffer - delta, 0.0)
	heavy_buffer = maxf(heavy_buffer - delta, 0.0)
	dash_buffer = maxf(dash_buffer - delta, 0.0)
	skill_buffer = maxf(skill_buffer - delta, 0.0)
	special_buffer = maxf(special_buffer - delta, 0.0)

	if Input.is_action_just_pressed(&"jump"):
		jump_buffer = input_buffer
	if Input.is_action_just_pressed(&"dash"):
		dash_buffer = input_buffer
	if Input.is_action_just_pressed(&"skill"):
		skill_buffer = input_buffer
	if Input.is_action_just_pressed(&"special"):
		special_buffer = input_buffer

	# 轻击键：地面短按释放 = 轻击；地面长按到阈值 = 重击。
	# 空中按下立即出空中攻击（长按不影响），保持空连手感。
	if Input.is_action_just_pressed(&"light"):
		_light_hold_time = 0.0
		_light_hold_fired = false
		_light_press_grounded = is_on_floor()
		if not _light_press_grounded:
			attack_buffer = input_buffer
	elif Input.is_action_pressed(&"light") and _light_press_grounded:
		_light_hold_time += delta
		if not _light_hold_fired and _light_hold_time >= movement.heavy_hold_time:
			_light_hold_fired = true
			heavy_buffer = input_buffer
	if Input.is_action_just_released(&"light"):
		# 长按已出重击时，松开不追加轻击。
		if _light_press_grounded and not _light_hold_fired:
			attack_buffer = input_buffer
		_light_press_grounded = false
		_light_hold_fired = false

	# 调试别名：独立重击键。设计口径为重击走长按普攻，K / Y 保留给手感调试。
	if Input.is_action_just_pressed(&"heavy"):
		heavy_buffer = input_buffer


func _update_facing_visual() -> void:
	sprite.flip_h = facing < 0


# --- 移动辅助 -------------------------------------------------------------

func input_axis() -> float:
	return Input.get_axis(&"move_left", &"move_right")


func is_down_held() -> bool:
	return Input.is_action_pressed(&"down")


func handle_horizontal(delta: float, ratio := 1.0) -> void:
	var axis := input_axis()
	if absf(axis) > 0.01:
		facing = 1 if axis > 0.0 else -1
		# 子弹时间期间泠保持原本移速（不额外加速）；
		# velocity 存真实单位，目标值不再 ×time_comp（积分时统一放大）。
		velocity.x = move_toward(velocity.x,
				axis * movement.run_speed * ratio,
				movement.acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, movement.deceleration * delta)


func apply_gravity(delta: float, scale := 1.0) -> void:
	var g := movement.gravity * scale
	if velocity.y > 0.0:
		g *= movement.fall_gravity_scale
	velocity.y = minf(velocity.y + g * delta, movement.max_fall_speed)


func can_ground_jump() -> bool:
	return is_on_floor() or coyote_timer > 0.0


func do_ground_jump() -> void:
	velocity.y = movement.jump_velocity
	coyote_timer = 0.0
	jump_buffer = 0.0
	air_jumps_left = movement.max_air_jumps


func can_double_jump() -> bool:
	return air_jumps_left > 0


func do_double_jump() -> void:
	air_jumps_left -= 1
	velocity.y = movement.double_jump_velocity
	jump_buffer = 0.0
	# 二段跳重置空中平A：允许空中 A → 二段跳 → 再 A。
	air_attack_available = true


# 空中受身：重击击飞后按跳键恢复，不消耗二段跳次数。
func do_air_recover() -> void:
	velocity = Vector2(velocity.x * movement.air_recover_h_ratio,
			movement.air_recover_velocity_y)
	invuln_timer = maxf(invuln_timer, movement.air_recover_invuln)
	air_attack_available = true


func consume_jump_buffer() -> bool:
	if jump_buffer <= 0.0:
		return false
	jump_buffer = 0.0
	return true


func consume_light() -> bool:
	if attack_buffer <= 0.0:
		return false
	attack_buffer = 0.0
	return true


func consume_heavy() -> bool:
	if heavy_buffer <= 0.0:
		return false
	heavy_buffer = 0.0
	return true


func consume_skill() -> bool:
	if skill_buffer <= 0.0:
		return false
	skill_buffer = 0.0
	return true


func consume_special() -> bool:
	if special_buffer <= 0.0:
		return false
	special_buffer = 0.0
	return true


# 技能消耗：MP 不足返回 false，不扣除。
func try_spend_mp(cost: int) -> bool:
	if mp < float(cost):
		return false
	mp -= float(cost)
	mp_regen_cooldown = stats.mp_regen_delay
	return true


# 能量消耗（投剑突刺）：能量不足返回 false，不扣除。
func try_spend_energy(cost: int) -> bool:
	if energy < float(cost):
		return false
	energy -= float(cost)
	return true


# SP 获得接口：绋的格挡系规则共用 0.5s 内置冷却；use_cooldown=false 用于泠的闪避回 SP。
func gain_sp(amount: float, use_cooldown := true) -> void:
	if use_cooldown:
		if sp_gain_cooldown > 0.0:
			return
		sp_gain_cooldown = 0.5
	sp = clampf(sp + amount, 0.0, stats.max_sp)


# 格挡 / 能量预留接口。
func gain_energy(amount: float) -> void:
	energy = clampf(energy + amount, 0.0, stats.max_energy)


## 泠能量能力解锁（M1 路线祝福 3 选 1 时调用；M0 只有测试直塞）。
func unlock_ability(id: StringName) -> void:
	unlocked_abilities[id] = true


func is_ability_unlocked(id: StringName) -> bool:
	return unlocked_abilities.get(id, false) == true


func wants_dash() -> bool:
	return dash_buffer > 0.0 and dashes > 0 and exhausted_timer <= 0.0 \
		and (is_on_floor() or air_dashes_left > 0)


# 每次离地 / 落地都重置空中冲刺额度；空中冷却不会补充额度。
func _update_ground_transition() -> void:
	var on_floor := is_on_floor()
	if on_floor != _was_on_floor:
		air_dashes_left = movement.max_air_dashes
	_was_on_floor = on_floor


func consume_dash() -> bool:
	if dashes <= 0 or exhausted_timer > 0.0:
		return false
	dashes -= 1
	dash_buffer = 0.0
	dash_recharge = 0.0
	if dashes == 0:
		exhausted_timer = movement.dash_exhausted_lock
	invuln_timer = maxf(invuln_timer, movement.dash_invuln_delay + movement.dash_invuln_time)
	return true


func wants_air_attack() -> bool:
	return attack_buffer > 0.0


func can_block() -> bool:
	# 泠禁止进入格挡状态（连段中按冲刺只触发冲刺）。
	if character_id == &"ch02_ling":
		return false
	return block_meter > 0.0 and not is_dead


## 下一手轻击 id：绋固定从 light_1 起手；泠保留连段记忆（闪避不重置连段）。
func next_light_id() -> StringName:
	if character_id == &"ch02_ling":
		return combo_next
	return &"light_1"


## 命中回能（v0.64 解锁制）：
## - 泠技能命中（影袭 +10）→「能量条」解锁后生效；
## - 泠普攻每段（能量 + SP，数值各招不同）→「攻击回能」解锁后生效；
## - 绋：完美格挡后的反击 +5 SP（不挂开关，格挡系不受解锁制影响）。
func _on_attack_hit_confirmed(_target: Node, _info: Dictionary) -> void:
	if is_dead:
		return
	if character_id == &"ch02_ling" and current_attack != null:
		if current_attack is SkillData:
			# 技能命中回能（影袭）挂「能量条」解锁（《设计文档》§5.13 能量条行）。
			if is_ability_unlocked(&"energy_bar"):
				gain_energy(current_attack.energy_gain)
		elif is_ability_unlocked(&"attack_regen"):
			# 普攻每段：能量与 SP 同时回复（SP 不吃格挡系 0.5 s 冷却——
			# §5.4 冷却只列闪避 / 格挡 / 反击来源，且连段节奏快于 0.5 s，
			# 吃冷却会导致轻击 2 永远拿不到 SP）。
			gain_energy(current_attack.energy_gain)
			if current_attack.sp_gain > 0.0:
				gain_sp(current_attack.sp_gain, false)
	elif perfect_block_timer > 0.0:
		# 绋：完美格挡后 0.5s 内反击命中 → +5 SP。
		gain_sp(5.0)


func air_attack_id() -> StringName:
	return &"down_slam" if Input.is_action_pressed(&"down") else &"air_attack"


func play_anim(anim: StringName, restart := false) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim):
		return
	if restart or sprite.animation != anim:
		sprite.play(anim)
	elif not sprite.is_playing():
		sprite.play(anim)


# --- 受击与死亡 -----------------------------------------------------------

func _on_hit_received(info: Dictionary) -> void:
	if is_dead:
		return
	CombatFeedback.hit(get_parent(), global_position + Vector2(0, -72), info, sprite)
	EventBus.player_hurt.emit(int(info.amount))

	var direction := 1.0
	if info.has("from_position"):
		direction = signf(global_position.x - (info.from_position as Vector2).x)
		if direction == 0.0:
			direction = -float(facing)

	var kind: int = int(info.get("attack_kind", CombatTypes.AttackKind.LIGHT))

	# 抓取无视格挡：被抓取并结束格挡。
	if kind == CombatTypes.AttackKind.GRAB:
		invuln_timer = maxf(invuln_timer, movement.grab_invuln)
		state_machine.change_state(&"Grabbed", {
			"direction": direction,
			"duration": movement.grab_duration,
		})
		return

	# 格挡普通 / 重击：伤害已由 Hurtbox 减免，不进入硬直，也不获得受击无敌。
	if is_blocking:
		if character_id == &"ch01_fu":
			# 绋 SP 规则：格挡受击 +5；受击时格挡持续 ≤ 完美窗口（0.12s）视为完美格挡
			# +15 SP，并开启 0.5s 反击窗口（反击命中 +5，见 _on_attack_hit_confirmed）。
			if block_hold_time <= PERFECT_BLOCK_WINDOW:
				perfect_block_timer = 0.5
				gain_sp(15.0)
			else:
				gain_sp(5.0)
		return

	# 受击打断连段记忆（泠的闪避不在此列，见 states/dash.gd 不走受击）。
	combo_next = &"light_1"
	invuln_timer = movement.hurt_invuln

	match kind:
		CombatTypes.AttackKind.HEAVY:
			# 重击：击飞；升级二段跳后可在空中受身。
			# 击退为真实单位（积分边界统一缩放，不再 ×time_comp）。
			state_machine.change_state(&"Hurt", {
				"knockback": Vector2(
					direction * movement.hurt_heavy_knockback.x,
					movement.hurt_heavy_knockback.y
				),
				"can_recover": true,
			})
		_:
			# 轻击：只出僵直，不击飞。
			state_machine.change_state(&"Hurt", {
				"knockback": Vector2(
					direction * movement.hurt_light_knockback.x,
					movement.hurt_light_knockback.y
				),
				"can_recover": false,
			})


# 闪避窗口内被敌人攻击判定命中：绋触发短暂慢动作，泠触发子弹时间。
# 计时交给 HitFeedback，结束时通过 dodge_slowmo_ended 解除防重入标记。
func _on_dodged(_info: Dictionary) -> void:
	if is_dead or _dodge_slowmo_active:
		return
	if state_machine.current_name != &"Dash":
		return

	_dodge_slowmo_active = true
	# 闪避参数从角色数据读取（绋慢动作 0.35×0.35；泠子弹时间 2.0×0.15 冷色屏染）。
	# HitFeedback 计时 ignore_time_scale，0.15 倍速不会被拖长成 13 秒。
	var dodge_id := GameState.current_character
	var duration := CharacterLibrary.dodge_duration(dodge_id)
	var scale := CharacterLibrary.dodge_time_scale(dodge_id)
	var is_ling := dodge_id == &"ch02_ling"

	if character_id == &"ch02_ling":
		# 泠：+10 SP 常驻（§5.13 基础能力，不挂开关）；+20 能量需解锁「能量条」；
		# 连段序号不重置；子弹时间期间保持原本移速（不额外加速，按实际装配角色判定，
		# GameState 临时切角色不触发）。
		if is_ability_unlocked(&"energy_bar"):
			gain_energy(20.0)
		gain_sp(10.0, false)

	EventBus.time_slow_started.emit(duration, scale, is_ling)
	# 泠子弹时间：世界压 time_scale，主角豁免（HitFeedback 拉物理频率，玩家侧反向补偿）。
	HitFeedback.dodge_slowmo(duration, scale, is_ling)


func _on_dodge_slowmo_ended() -> void:
	_dodge_slowmo_active = false


func _on_damaged(_amount: int, _is_crit: bool, _from: Vector2) -> void:
	pass


func _on_lethal_hit(info: Dictionary) -> void:
	_pending_death_info = info


func _on_died() -> void:
	if is_dead:
		return
	is_dead = true

	var had_hit := not _pending_death_info.is_empty()
	var launch := Vector2.ZERO
	if had_hit:
		# 死因记录（死亡结算用）：敌人 + 招式 + 最后一击；幕与列由结算界面从 RunManager 取。
		var attack: AttackData = _pending_death_info.get("attack")
		GameState.death_info = {
			"enemy": GameState.enemy_display_name(_pending_death_info.get("source")),
			"move": attack.display_name if attack != null else "",
			"amount": int(_pending_death_info.get("amount", 0)),
			"attack_kind": int(_pending_death_info.get("attack_kind", 0)),
			"crit": bool(_pending_death_info.get("crit", false)),
		}
		# 死亡前最后一段伤害也要出数字和火花。
		CombatFeedback.numbers(get_parent(), global_position + Vector2(0, -72), _pending_death_info, sprite)
		var from := _pending_death_info.get("from_position", global_position) as Vector2
		var direction := signf(global_position.x - from.x)
		if direction == 0.0:
			direction = -float(facing)
		launch = Vector2(direction * movement.death_knockback.x, movement.death_knockback.y)
		HitFeedback.death_slowmo(0.3)
	_pending_death_info.clear()

	EventBus.player_died.emit()
	state_machine.change_state(&"Dead", {"launch": launch})

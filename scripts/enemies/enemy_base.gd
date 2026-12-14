# 敌人共享基类：统一 AI 状态机（AIState × MovePhase）/ 动画装配 / 表驱动招式 /
# 受击反馈 / 死亡流程 / 三色预警 / 韧性 / 精英词缀。
# 状态机全项目只有这一份：子类只实现「怎么移动」（_tick_state）与「选哪招」（_can_start_move），
# 不允许再定义 enum、state_timer 等自有状态字段。
class_name EnemyBase
extends CharacterBody2D

enum Tier { NORMAL, ELITE, BOSS }

## 宏观 AI 状态（全项目唯一枚举）。
enum AIState { IDLE, PATROL, CHASE, ATTACK, HURT, DEAD }
## 招式推进阶段（ATTACK 状态内细分）。
enum MovePhase { NONE, STARTUP, ACTIVE, RECOVERY }

## 招式计时过期容差：浮点帧累积残差量级 ~1e-17s，远小于 1 帧。
const MOVE_TIMER_EPSILON := 0.0001

const PROJECTILE_SCENE := preload("res://scenes/projectiles/projectile.tscn")

@export_group("身份")
@export var enemy_id: StringName = &"enemy"
## 敌人数据表编号（EM01–EM06），决定从 EnemyDataLibrary 加载哪些招式。
@export var data_id: StringName = &""
@export var manifest_path := ""
@export var tier: Tier = Tier.NORMAL
@export_enum("Light", "Heavy", "Grab") var attack_kind: int = CombatTypes.AttackKind.LIGHT
@export_enum("Normal", "Hard", "Armor", "Invincible") var guard: int = CombatTypes.HurtGuard.NORMAL
@export var target: Node2D

@export_group("生存")
@export var max_health := 45
## 怪物基础伤害（招式结算时作为 power，乘以招式倍率）。
@export var contact_damage := 12
@export var gravity := 4000.0
@export var max_fall_speed := 1680.0

@export_group("招式表驱动（《怪物表》+《敌人招式帧表》）")
## 怪物攻击冷却(s)：实际冷却 move_cooldown = max(招式冷却, 本值)。
@export var attack_cooldown := 1.2
## 基础移速（追击 / 前冲百分比基于本值）。
@export var move_speed := 240.0
## 韧性上限（0 = 无韧性条）；受到的 toughness_damage 累计满后破韧。
@export var toughness_max := 0
## RECOVERY / HURT 阶段水平减速度。
@export var recover_decel := 2200.0

@export_group("受击")
@export var stagger_time := 0.25
## 受击击飞（x 为速度大小，按受击方向取反）。
@export var hurt_knockback := Vector2(180.0, -90.0)
## 受击期间水平减速度。
@export var hurt_decel := 1200.0

@export_group("死亡")
## 小怪死亡击飞（x 为速度大小，按击杀方向取反）。
@export var death_launch := Vector2(360.0, -700.0)
## 死亡击飞期间水平减速度。
@export var death_decel := 520.0
## 精英 / Boss 播完死亡动画后的停留时长。
@export var death_anim_delay := 0.8
@export var fade_delay := 0.3
@export var fade_time := 0.35

@export_group("表现")
## SpriteFrame 元数据缺失时的兜底偏移。
@export var sprite_fallback_offset := Vector2(0, -85)
## 打击数字 / 火花的锚点（相对原点）。
@export var feedback_anchor := Vector2(0, -60)
## 十字预警放在正前方的偏移（x 按朝向镜像）。
@export var telegraph_front_offset := Vector2(100, -70)

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: Health = $Health
@onready var hitbox: Hitbox = $Hitbox
@onready var telegraph: Sprite2D = $Telegraph

var facing := 1
var is_dead := false
## 待机（定义 §5）：房间生成时布点隐藏激活，越入口缓冲线才激活；
## 期间不推进 AI、不受击（hurtbox 关闭），半透明可见便于策划走查布阵。
var is_standby := false
## 精英登场演出剩余时长（定义 §6，L 档 0.8s）：期间无敌、不可索敌、AI 冻结。
var intro_timer := 0.0

# --- 统一状态机字段（子类不得重复声明） -------------------------------------
## 当前宏观状态。
var state: AIState = AIState.IDLE
## HURT 等状态计时(s)。
var state_timer := 0.0
## 攻击冷却计时(s)，出招时置为 move_cooldown。
var cooldown_timer := 0.0
## 本次招式的实际冷却 = max(招式冷却, attack_cooldown)。
var move_cooldown := 0.0
## 当前招式（无招式时为 null）。
var current_move: EnemyMoveData
## 当前招式推进阶段。
var move_phase: MovePhase = MovePhase.NONE
## 当前阶段剩余时间(s)。
var move_timer := 0.0
## 多段招式当前段索引（0 起）。
var hit_index := 0
## 巡逻锚点 x（_ready 时记录出生点）。
var home_x := 0.0
## 巡逻方向。
var patrol_dir := 1

var _last_move_id := ""
var _segment_timer := 0.0

# --- 招式表与韧性 / 精英词缀 -----------------------------------------------
## 本怪可用招式（_ready 时按 data_id 装载）。
var moves: Array[EnemyMoveData] = []
## 调试开关：非空时 try_attack 只会出这一招。
var force_move_id := ""
var toughness := 0
var toughness_broken := false
## 当前精英词缀（&"" = 普通怪）。
var elite_affix: StringName = &""
## 攻速倍率（狂暴 1.4：帧推进 ×1.4，即时长 ÷1.4）。
var _speed_scale := 1.0
var _blink_timer := 0.0
var _skip_death_launch := false
var _split_spawned := false

var _pending_death_info: Dictionary = {}
var _dead_landed := false
var _dead_fade_started := false
var _fade_tween: Tween
var _outline_material: ShaderMaterial


func _ready() -> void:
	add_to_group(&"enemy")
	var meta := SpriteFrameLoader.read_meta(manifest_path)
	sprite.sprite_frames = SpriteFrameLoader.build(manifest_path)
	sprite.offset = meta.get("offset", sprite_fallback_offset)
	_outline_material = ShaderMaterial.new()
	_outline_material.shader = preload("res://shaders/guard_outline.gdshader")
	sprite.material = _outline_material
	sprite.play(&"idle")

	health.max_health = max_health
	health.current_health = max_health
	health.died.connect(_on_died)
	hurtbox.health = health
	hurtbox.guard = guard
	hurtbox.hit_received.connect(_on_hit_received)
	hurtbox.lethal_hit.connect(_on_lethal_hit)
	hurtbox.guarded.connect(_on_guarded)
	hitbox.source = self
	hitbox.hit_confirmed.connect(_on_move_hit_confirmed)

	# 表驱动招式装载。
	if data_id != &"":
		moves = EnemyDataLibrary.get_moves(data_id)
		if moves.is_empty():
			push_warning("EnemyBase[%s]: EnemyDataLibrary 没有招式数据" % data_id)

	telegraph.visible = false
	home_x = global_position.x
	state = _default_state()
	_ensure_target()


func _physics_process(delta: float) -> void:
	# 复活检测：死亡期间血量被外部恢复为正数 → 复活，重新回到 AI 循环（正常游玩不会发生，供测试复位）。
	if is_dead and health.current_health > 0.0:
		_revive()
	if is_dead:
		# 死亡后由基类接管：击飞 / 落地 / 淡出，不再推进子类 AI。
		_tick_dead(delta)
	elif intro_timer > 0.0:
		# 登场演出：AI 冻结、不索敌、无敌（hurtbox 已关），倒计时结束恢复。
		_tick_intro(delta)
	elif is_standby:
		# 待机：不推进 AI、不受击；重力照常，让怪落稳在布点地面。
		pass
	else:
		_tick_blink(delta)
		_ensure_target()
		_tick_ai(delta)

	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	move_and_slide()
	sprite.flip_h = facing < 0


## 进入 / 解除待机（m1 房间生成器在敌人入树后调用 set_standby(true)）。
func set_standby(enabled: bool) -> void:
	is_standby = enabled
	if is_dead:
		return
	hurtbox.enabled = not enabled
	sprite.modulate = Color(1.0, 1.0, 1.0, 0.55) if enabled else Color.WHITE


## 越线激活：解除待机并回满外观（配合波次激活时机，定义 §5）。
func activate_from_standby() -> void:
	set_standby(false)


## 精英登场演出（定义 §6）：期间玩家可动、精英无敌不索敌，结束后恢复正常。
func start_intro(duration: float) -> void:
	if is_dead or is_standby or intro_timer > 0.0:
		return
	intro_timer = duration
	hurtbox.enabled = false
	sprite.modulate = Color(1.15, 1.15, 1.2, 1.0)


func _tick_intro(delta: float) -> void:
	intro_timer = maxf(intro_timer - delta, 0.0)
	if intro_timer <= 0.0 and not is_dead:
		# 演出结束：恢复受击盒与外观（死亡时会另行关闭 hurtbox）。
		hurtbox.enabled = true
		sprite.modulate = Color.WHITE


# --- 统一状态机（子类不重写） -------------------------------------------------

## 通用 AI 主循环：计时扣减 → 按宏观状态分发。子类只实现 _tick_state。
func _tick_ai(delta: float) -> void:
	cooldown_timer = maxf(cooldown_timer - delta, 0.0)
	state_timer = maxf(state_timer - delta, 0.0)
	move_timer = maxf(move_timer - delta, 0.0)
	match state:
		AIState.IDLE, AIState.PATROL, AIState.CHASE:
			_tick_state(delta)
		AIState.ATTACK:
			_tick_move(delta)
		AIState.HURT:
			# 通用受击减速：结束后回默认状态。
			decelerate(delta, hurt_decel)
			if state_timer <= 0.0:
				_enter_state(_default_state())
		AIState.DEAD:
			# 死亡流程由 _tick_dead 接管，这里占位保持枚举完整。
			pass


## 招式推进：STARTUP → ACTIVE（多段按 hit_interval 递增 hit_index）→ RECOVERY。
func _tick_move(delta: float) -> void:
	if current_move == null:
		return
	match move_phase:
		MovePhase.STARTUP:
			if move_timer <= MOVE_TIMER_EPSILON:
				_enter_move_active()
		MovePhase.ACTIVE:
			_segment_timer -= delta
			if _segment_timer <= 0.0 and hit_index < current_move.hit_count - 1:
				hit_index += 1
				_on_move_active(current_move, hit_index)
				_segment_timer += _frames_to_sec(current_move.hit_interval_frames)
			if move_timer <= MOVE_TIMER_EPSILON:
				_enter_move_recovery()
		MovePhase.RECOVERY:
			# 后摇规则：恢复期水平速度清零并保持到恢复结束；不选招、不转向、不追击（子类 AI 不被调用）。
			velocity.x = 0.0
			# 攻击恢复期收纵向速度（飞行怪俯冲后回悬浮，地面怪无感）。
			velocity.y = move_toward(velocity.y, 0.0, 1200.0 * delta)
			if move_timer <= MOVE_TIMER_EPSILON:
				_finish_move()
		MovePhase.NONE:
			pass


func _enter_move_active() -> void:
	move_phase = MovePhase.ACTIVE
	var active_total := _frames_to_sec(current_move.active_frames) \
			+ _frames_to_sec(current_move.hit_interval_frames) * (current_move.hit_count - 1)
	move_timer = active_total
	telegraph.visible = false
	sprite.modulate = Color.WHITE
	_play(current_move.anim, true)
	# 前冲：恒速推进，保证 ACTIVE 期间位移精确等于前冲距离。
	if current_move.lunge_distance > 0.0 and active_total > 0.0:
		velocity.x = facing * current_move.lunge_distance / active_total
	elif current_move.attack_move_ratio > 0.0:
		velocity.x = facing * move_speed * current_move.attack_move_ratio
	# 第一段判定立即执行，后续段按 hit_interval_frames 排队。
	hit_index = 0
	if current_move.hit_count > 0:
		_on_move_active(current_move, 0)
		_segment_timer = _frames_to_sec(current_move.hit_interval_frames)


func _enter_move_recovery() -> void:
	move_phase = MovePhase.RECOVERY
	move_timer = _frames_to_sec(current_move.recovery_frames)
	hitbox.deactivate()
	# 前冲距离必须全部在 ACTIVE 帧内走完：进恢复直接清水平速度（飞行怪保留 velocity.y）。
	velocity.x = 0.0


func _finish_move() -> void:
	var finished := current_move
	current_move = null
	move_phase = MovePhase.NONE
	velocity.x = 0.0
	# 冷却从恢复结束开始计时（《怪物表》：max(招式冷却, attack_cooldown)）。
	cooldown_timer = move_cooldown
	_on_move_end(finished)
	_enter_state(_default_state())


## 状态切换统一入口：清预警、复原外观、非攻击态关判定盒。
func _enter_state(new: AIState) -> void:
	state = new
	telegraph.visible = false
	sprite.modulate = Color.WHITE
	if new != AIState.ATTACK:
		hitbox.deactivate()
		move_phase = MovePhase.NONE
		# 突进余速兜底：受击 / 恢复 / 切状态不得继承突进速度（阈值 1.5×移速）。
		if absf(velocity.x) > move_speed * 1.5:
			velocity.x = 0.0


## 出招入口：状态 / 冷却 / 选招 / 额外条件全过才起手。
func try_attack() -> bool:
	if is_dead or state == AIState.ATTACK or state == AIState.HURT or state == AIState.DEAD:
		return false
	if cooldown_timer > 0.0:
		return false
	var move := _select_move()
	if move == null:
		return false
	_begin_move(move)
	return true


func _begin_move(move: EnemyMoveData) -> void:
	current_move = move
	_last_move_id = move.id
	move_phase = MovePhase.STARTUP
	move_timer = _frames_to_sec(move.startup_frames)
	# 冷却额度在起手确定：max(招式冷却, 怪物攻击冷却)；实际起算在恢复结束（_finish_move）。
	move_cooldown = maxf(move.cooldown, attack_cooldown)
	velocity.x = 0.0
	hit_index = 0
	_segment_timer = 0.0
	_enter_state(AIState.ATTACK)
	# 三色预警按招式 attack_kind 取（无招式数据时兜底用节点 attack_kind）。
	_show_telegraph()
	_play(&"telegraph", true)
	_on_move_start(move)


## 默认选招：冷却与额外条件过滤后按权重随机；非唯一可用时不得连续重复。
func _select_move() -> EnemyMoveData:
	if moves.is_empty():
		return null
	# 调试强制招式：未就绪则不出招。
	if force_move_id != "":
		for move in moves:
			if move.id == force_move_id:
				return move if (cooldown_timer <= 0.0 and _can_start_move(move)) else null
		return null
	var candidates: Array[EnemyMoveData] = []
	if cooldown_timer <= 0.0:
		for move in moves:
			if _can_start_move(move):
				candidates.append(move)
	if candidates.is_empty():
		return null
	# 非唯一可用时不得连续重复：排除上一招再抽。
	if candidates.size() > 1 and _last_move_id != "":
		var filtered: Array[EnemyMoveData] = []
		for move in candidates:
			if move.id != _last_move_id:
				filtered.append(move)
		if not filtered.is_empty():
			candidates = filtered
	# 加权随机。
	var total := 0.0
	for move in candidates:
		total += move.weight
	var roll := randf() * total
	var acc := 0.0
	for move in candidates:
		acc += move.weight
		if roll < acc:
			return move
	return candidates[candidates.size() - 1]


func _frames_to_sec(frames: float) -> float:
	# 帧统一 60fps；狂暴词缀把帧推进 ×1.4（时长 ÷ 攻速倍率）。
	return frames / 60.0 / _speed_scale


# --- 招式钩子（子类只实现需要的） -------------------------------------------

## 移动 / 悬浮 / 保持距离：仅 IDLE / PATROL / CHASE 状态被调用。
func _tick_state(_delta: float) -> void:
	pass


## 招式额外条件（如 EM01 扑击需水平距离 ≥ 260）；_select_move 会按本钩子过滤。
func _can_start_move(_move: EnemyMoveData) -> bool:
	return true


## 默认状态：HURT / 攻击结束后回归；默认 CHASE。
func _default_state() -> AIState:
	return AIState.CHASE


func _on_move_start(_move: EnemyMoveData) -> void:
	pass


## 每个命中帧回调：默认执行段判定（近战开盒 / 投射发射 / 召唤），子类可叠加行为。
func _on_move_active(move: EnemyMoveData, _hit_index: int) -> void:
	match move.type:
		EnemyMoveData.MoveType.MELEE, EnemyMoveData.MoveType.BURST:
			hitbox.activate(move.attack_data, facing, contact_damage)
		EnemyMoveData.MoveType.PROJECTILE:
			_fire_move_projectile(move)
		EnemyMoveData.MoveType.SUMMON:
			_do_summon(move)


func _on_move_end(_move: EnemyMoveData) -> void:
	pass


## 受击硬直钩子（打断 / 击飞之后）。
func _on_staggered(_info: Dictionary) -> void:
	pass


## 破韧钩子：子类覆写（EM04 盾牌永久破碎）。
func _on_guard_broken() -> void:
	pass


## 招式命中钩子（如 EM05 自爆命中即自毁）。
func _on_move_hit_confirmed(_target: Node, _info: Dictionary) -> void:
	pass


## 召唤钩子：子类覆写（EM06 召唤 EM03）。
func _do_summon(_move: EnemyMoveData) -> void:
	pass


## 受击硬直是否打断当前招式；子类可覆写（EM05 自爆启动期不被硬直打断）。
func _should_interrupt_move() -> bool:
	return true


# --- 投射物 -----------------------------------------------------------------

## 发射招式表指定的投射物（直线 / 追踪由投射物表 cfg 决定）。
func _fire_move_projectile(move: EnemyMoveData) -> void:
	if move.projectile_id == "":
		return
	var cfg := EnemyDataLibrary.get_projectile(StringName(move.projectile_id))
	if cfg.is_empty():
		push_warning("EnemyBase[%s]: 投射物表没有 %s" % [data_id, move.projectile_id])
		return
	var direction := Vector2(facing, 0)
	if bool(cfg.get("homing", false)) and target != null:
		direction = (target.global_position - global_position).normalized()
	_spawn_projectile(cfg, global_position + Vector2(facing * maxf(move.hitbox_offset.x, 24.0), -44.0),
			direction, 0.0, move)


## 投射物实例化入口：子类（EM03 扇形 / EM04 贴地）可覆写调整位置与角度。
func _spawn_projectile(cfg: Dictionary, pos: Vector2, direction: Vector2,
		angle_deg: float, move: EnemyMoveData) -> void:
	var proj := PROJECTILE_SCENE.instantiate() as Projectile
	get_parent().add_child(proj)
	proj.global_position = pos
	proj.setup(cfg, move, self, contact_damage, direction, angle_deg)


# --- 通用辅助 -------------------------------------------------------------

func _ensure_target() -> void:
	if is_instance_valid(target):
		return
	target = get_tree().get_first_node_in_group(&"player")


func distance_to_target() -> float:
	if target == null:
		return INF
	return global_position.distance_to(target.global_position)


## 正面水平距离（前冲 / 扑击等按水平距离判定的招式使用）。
func horizontal_distance_to_target() -> float:
	if target == null:
		return INF
	return absf(target.global_position.x - global_position.x)


func _play(anim: StringName, restart := false) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim):
		return
	if restart or sprite.animation != anim:
		sprite.play(anim)
	elif not sprite.is_playing():
		sprite.play(anim)


## 水平减速工具：受击 / 恢复 / 尸体滑行共用。
func decelerate(delta: float, amount: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, amount * delta)


# --- 攻击预警 -------------------------------------------------------------

func _show_telegraph(kind: int = -1) -> void:
	# kind 缺省时取 current_move 的 attack_kind；无招式数据才兜底节点 attack_kind。
	if kind < 0:
		kind = current_move.attack_kind if current_move != null else attack_kind
	# 十字闪光放在怪物正前方，而不是头顶。
	telegraph.position = Vector2(facing * telegraph_front_offset.x, telegraph_front_offset.y)
	match kind:
		CombatTypes.AttackKind.LIGHT:
			# 轻攻击：只有红色闪光。
			telegraph.visible = false
			sprite.modulate = Color(1.8, 0.4, 0.4)
		CombatTypes.AttackKind.HEAVY:
			# 重攻击：黄色十字闪光。
			telegraph.visible = true
			telegraph.modulate = Color(1.0, 0.85, 0.2, 1.0)
			sprite.modulate = Color(1.3, 1.2, 0.7)
		CombatTypes.AttackKind.GRAB:
			# 抓取：紫色十字闪光。
			telegraph.visible = true
			telegraph.modulate = Color(0.8, 0.35, 1.0, 1.0)
			sprite.modulate = Color(1.3, 0.8, 1.6)


# --- 韧性 -------------------------------------------------------------------

func _accumulate_toughness(attack: AttackData) -> void:
	if toughness_max <= 0 or toughness_broken or attack == null:
		return
	toughness += attack.toughness_damage
	if toughness >= toughness_max:
		toughness = toughness_max
		toughness_broken = true
		_on_guard_broken()


# --- 精英词缀 ---------------------------------------------------------------

## 装备一条精英词缀（刷怪器在入树后调用）；同一实例只吃一条。
func apply_affix(affix: StringName) -> void:
	if affix == &"" or elite_affix != &"":
		return
	elite_affix = affix
	match affix:
		&"狂暴":
			# 攻速 +40%（帧推进 ×1.4）、移速 +20%。
			_speed_scale = 1.4
			move_speed *= 1.2
		&"磐石":
			# 生命 +80%、韧性 +100%。
			max_health = int(round(max_health * 1.8))
			if health != null:
				health.max_health = max_health
				health.current_health = max_health
			toughness_max *= 2
		&"瞬影":
			_blink_timer = 5.0
		_:
			pass


func _tick_blink(delta: float) -> void:
	if elite_affix != &"瞬影" or is_dead:
		return
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = 5.0
		_do_blink()


func _do_blink() -> void:
	# 瞬影：每 5 秒向玩家方向短距瞬移（不超过与玩家的距离）。
	if target == null:
		return
	var offset := target.global_position - global_position
	offset.y = 0.0
	global_position += offset.limit_length(240.0)


# --- 受击与无敌描边 ---------------------------------------------------------

func _apply_guard_outline() -> void:
	var color := Color.WHITE
	var alpha := 0.0
	match guard:
		CombatTypes.HurtGuard.HARD:
			color = Color(0.35, 0.65, 1.0)
			alpha = 1.0
		CombatTypes.HurtGuard.ARMOR:
			color = Color(1.0, 0.85, 0.2)
			alpha = 1.0
		CombatTypes.HurtGuard.INVINCIBLE:
			color = Color(0.8, 0.4, 1.0)
			alpha = 1.0
	_outline_material.set_shader_parameter("outline_color", color)
	_outline_material.set_shader_parameter("outline_alpha", alpha)


func _flash_guard() -> void:
	var color := Color.WHITE
	match guard:
		CombatTypes.HurtGuard.HARD:
			color = Color(0.5, 0.8, 2.2)
		CombatTypes.HurtGuard.ARMOR:
			color = Color(2.2, 1.8, 0.5)
		CombatTypes.HurtGuard.INVINCIBLE:
			color = Color(1.8, 0.7, 2.6)
	sprite.self_modulate = color
	var tween := create_tween()
	tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.14)


func _on_guarded(_info: Dictionary) -> void:
	# 无敌：紫色闪光，不扣血。
	sprite.self_modulate = Color(2.2, 0.9, 3.2)
	var tween := create_tween()
	tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.14)


# --- 受击与死亡管线 ---------------------------------------------------------

func _on_lethal_hit(info: Dictionary) -> void:
	_pending_death_info = info


func _on_hit_received(info: Dictionary) -> void:
	if is_dead:
		return
	CombatFeedback.hit(get_parent(), global_position + feedback_anchor, info, sprite)
	# 韧性累计（《怪物表》韧性列；破韧后不再累计）。
	_accumulate_toughness(info.get("attack") as AttackData)
	# 荆棘词缀：近战接触反伤 15%。
	if elite_affix == &"荆棘" and bool(info.get("melee", false)):
		_reflect_thorns(info)
	if not bool(info.get("stagger", true)):
		# 硬体 / 霸体：不掉硬直，只闪对应颜色的描边光。
		_flash_guard()
		return
	_on_stagger(info)


func _reflect_thorns(info: Dictionary) -> void:
	var attacker := info.get("source") as Node2D
	if attacker == null or attacker == self:
		return
	var hurt: Hurtbox = attacker.find_child("Hurtbox", true, false) as Hurtbox
	if hurt == null:
		return
	var reflected := maxi(1, int(round(float(info.get("amount", 0)) * 0.15)))
	hurt.receive_hit({
		"amount": reflected,
		"crit": false,
		"from_position": global_position,
		"attack": null,
		"attack_kind": CombatTypes.AttackKind.LIGHT,
		"source": self,
		"hitstop": 0.0,
		"shake": 0.0,
	})


## 受击硬直统一入口：打断招式 → 切 HURT → 应用击飞 → 子类钩子。
func _on_stagger(info: Dictionary) -> void:
	var interrupt := _should_interrupt_move()
	if interrupt:
		current_move = null
		move_phase = MovePhase.NONE
		_enter_state(AIState.HURT)
		state_timer = stagger_time
		hitbox.deactivate()
		telegraph.visible = false
		sprite.modulate = Color.WHITE
		_play(&"hurt", true)
	var direction := signf(global_position.x - (info.from_position as Vector2).x)
	if direction == 0.0:
		direction = -float(facing)
	velocity = Vector2(direction * hurt_knockback.x, hurt_knockback.y)
	if interrupt:
		_on_staggered(info)


func _on_died() -> void:
	# 粘性守卫：死亡流程只走一次；血量被外部恢复时会先经 _revive() 复活，再重新走这里。
	if is_dead:
		return
	is_dead = true
	state = AIState.DEAD
	move_phase = MovePhase.NONE
	current_move = null
	hitbox.deactivate()
	hurtbox.enabled = false
	_outline_material.set_shader_parameter("outline_alpha", 0.0)
	sprite.modulate = Color.WHITE
	_play(&"death", true)
	EventBus.enemy_died.emit(enemy_id, global_position)

	var info: Dictionary = _pending_death_info.duplicate()
	_pending_death_info.clear()
	if not info.is_empty():
		# 致死一击也要出伤害数字与火花。
		CombatFeedback.numbers(get_parent(), global_position + feedback_anchor, info, sprite)

	if tier == Tier.NORMAL and not _skip_death_launch:
		# 小怪：击飞，不进入慢动作；落地后淡出。
		var from := info.get("from_position", global_position) as Vector2
		var direction := signf(global_position.x - from.x)
		if direction == 0.0:
			direction = -float(facing)
		velocity = Vector2(direction * death_launch.x, death_launch.y)
		_dead_landed = false
		_dead_fade_started = false
	else:
		# 精英 / Boss / 即死：不击飞，完整播完死亡动画后再淡出。
		velocity = Vector2.ZERO
		_dead_landed = true
		_dead_fade_started = false
		if tier != Tier.NORMAL:
			_death_anim_then_fade()

	# 分裂词缀：死亡后生成 2 个小型体。
	if elite_affix == &"分裂" and not _split_spawned:
		_split_spawned = true
		_spawn_splits()

	_on_death_started()


## 即死入口（EM05 自爆命中）：不走击飞，直接进入淡出流程。
func die_instantly() -> void:
	if is_dead:
		return
	_skip_death_launch = true
	health.take_damage(health.current_health, false, global_position)


## 分裂词缀：死亡位置两侧各生成 1 个 0.7 缩放、半血、无词缀的小型体。
func _spawn_splits() -> void:
	var scene_path := scene_file_path
	if scene_path.is_empty():
		return
	var packed: PackedScene = load(scene_path)
	if packed == null:
		return
	for offset_x in [-40.0, 40.0]:
		var child := packed.instantiate() as EnemyBase
		child.position = global_position + Vector2(offset_x, 0)
		child.tier = Tier.NORMAL
		child.elite_affix = &""
		get_parent().add_child(child)
		child.max_health = maxi(1, int(round(max_health * 0.5)))
		var child_health := child.get_node_or_null("Health") as Health
		if child_health != null:
			child_health.max_health = child.max_health
			child_health.current_health = child.max_health
		child.scale = Vector2(0.7, 0.7)
		child.target = target


## 死亡入口钩子：子类用它做死亡时的收尾。
func _on_death_started() -> void:
	pass


func _tick_dead(delta: float) -> void:
	if tier != Tier.NORMAL or _skip_death_launch:
		velocity.x = 0.0
		if _skip_death_launch and not _dead_fade_started:
			_fade_and_free()
		return
	decelerate(delta, death_decel)
	if not _dead_landed and is_on_floor() and velocity.y >= 0.0:
		_dead_landed = true
		velocity = Vector2.ZERO
		_fade_and_free()


func _death_anim_then_fade() -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"death"):
		await sprite.animation_finished
	await get_tree().create_timer(death_anim_delay).timeout
	if is_instance_valid(self):
		_fade_and_free()


func _fade_and_free() -> void:
	if _dead_fade_started or not is_dead:
		return
	_dead_fade_started = true
	_fade_tween = create_tween()
	_fade_tween.tween_interval(fade_delay)
	_fade_tween.tween_property(sprite, "modulate:a", 0.0, fade_time)
	_fade_tween.tween_callback(queue_free)


## 外部把血量恢复为正数视为复活：清死亡状态、恢复受击盒与外观（正常游玩不会触发）。
func _revive() -> void:
	is_dead = false
	_dead_landed = false
	_dead_fade_started = false
	_skip_death_launch = false
	state = _default_state()
	move_phase = MovePhase.NONE
	current_move = null
	move_timer = 0.0
	state_timer = 0.0
	cooldown_timer = 0.0
	toughness = 0
	toughness_broken = false
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	hurtbox.enabled = true
	sprite.modulate = Color.WHITE
	_apply_guard_outline()

# 敌人招式数据（《游戏数据表.xlsx》「敌人招式帧表」+「判定盒 · 敌人攻击盒」）。
# 由 EnemyDataLibrary 从 data/enemies/enemy_moves.json 装载；数值一律来自表，不在脚本内硬编码。
class_name EnemyMoveData
extends Resource

## 类型：近战 / 投射 / 爆发 / 召唤。
enum MoveType { MELEE, PROJECTILE, BURST, SUMMON }

var id := ""
var enemy_id := ""
var enemy_name := ""
var move_name := ""
var type := MoveType.MELEE
var element := "物理"
## 动画名（帧表未单独给出时统一走 "attack"，由各怪 manifest 提供帧）。
var anim: StringName = &"attack"
# 帧数据统一 60 fps（§8.7）。
var startup_frames := 0
var active_frames := 0
var recovery_frames := 0
var hit_count := 1
var hit_interval_frames := 0
var damage_multiplier := 1.0
var stagger_frames := 0
var knockback_px := 0
## 冷却(s)；实际冷却 = max(本值, 怪物表攻击冷却)。
var cooldown := 0.0
var weight := 1.0
var note := ""

# 判定盒 · 敌人攻击盒。
var hitbox_size := Vector2.ZERO
## 前方偏移（x 按朝向镜像）；「中心」偏移记 0。
var hitbox_offset := Vector2.ZERO
var lunge_distance := 0.0
## 攻击移速百分比（怪物移速的倍率，0 = 不附加）。
var attack_move_ratio := 0.0
var projectile_id := ""

## 按 §7 映射：倍率 ≥ 1.4 或 类型 = 爆发 → Heavy；其余 Light。
var attack_kind: int = CombatTypes.AttackKind.LIGHT
## 帧数据合成的 AttackData（power 传怪物基础伤害，由 Hitbox / Projectile 结算）。
var attack_data: AttackData


func setup_attack_data() -> void:
	var data := AttackData.new()
	data.id = StringName(id)
	data.display_name = move_name
	data.animation = anim
	data.attack_kind = attack_kind
	data.startup_frames = startup_frames
	data.active_frames = active_frames
	data.recovery_frames = recovery_frames
	data.damage_multiplier = damage_multiplier
	data.hitbox_size = hitbox_size
	data.hitbox_offset = hitbox_offset
	data.lunge_distance = lunge_distance
	data.stagger_frames = stagger_frames
	data.knockback_px = knockback_px
	data.hits_air = false
	attack_data = data


static func from_dict(dict: Dictionary) -> EnemyMoveData:
	var move := EnemyMoveData.new()
	move.id = String(dict.get("id", ""))
	move.enemy_id = String(dict.get("enemy_id", ""))
	move.enemy_name = String(dict.get("enemy_name", ""))
	move.move_name = String(dict.get("move_name", ""))
	move.type = _parse_type(String(dict.get("type", "近战")))
	move.element = String(dict.get("element", "物理"))
	move.startup_frames = int(dict.get("startup_frames", 0))
	move.active_frames = int(dict.get("active_frames", 0))
	move.recovery_frames = int(dict.get("recovery_frames", 0))
	move.hit_count = int(dict.get("hit_count", 1))
	move.hit_interval_frames = int(dict.get("hit_interval_frames", 0))
	move.damage_multiplier = float(dict.get("damage_multiplier", 1.0))
	move.stagger_frames = int(dict.get("stagger_frames", 0))
	move.knockback_px = int(dict.get("knockback_px", 0))
	move.cooldown = float(dict.get("cooldown", 0.0))
	move.weight = float(dict.get("weight", 1.0))
	move.note = String(dict.get("note", ""))

	var hitbox: Dictionary = dict.get("hitbox", {})
	move.hitbox_size = Vector2(float(hitbox.get("width", 0)), float(hitbox.get("height", 0)))
	move.hitbox_offset = Vector2(float(hitbox.get("offset_front", 0)), 0)
	move.lunge_distance = float(hitbox.get("lunge_distance", 0))
	move.attack_move_ratio = float(hitbox.get("attack_move_ratio", 0)) / 100.0
	move.projectile_id = String(hitbox.get("projectile_id", ""))

	if move.damage_multiplier >= 1.4 or move.type == MoveType.BURST:
		move.attack_kind = CombatTypes.AttackKind.HEAVY
	else:
		move.attack_kind = CombatTypes.AttackKind.LIGHT
	move.setup_attack_data()
	return move


static func _parse_type(text: String) -> MoveType:
	match text:
		"投射":
			return MoveType.PROJECTILE
		"爆发":
			return MoveType.BURST
		"召唤":
			return MoveType.SUMMON
		_:
			return MoveType.MELEE

# 脚本编译检查：headless 加载全部新 / 改动脚本，失败则非零退出。
# 运行：godot --headless --path . --script res://tests/compile_check.gd
extends SceneTree

const SCRIPTS := [
	"res://autoload/game_state.gd",
	"res://autoload/run_manager.gd",
	"res://autoload/ui_director.gd",
	"res://scripts/ui/ui_theme.gd",
	"res://scripts/ui/ui_scrim.gd",
	"res://scripts/ui/ui_overlay.gd",
	"res://scripts/ui/ui_focus.gd",
	"res://scripts/ui/ui_card.gd",
	"res://scripts/ui/ui_choice_overlay.gd",
	"res://scripts/systems/loot_table.gd",
	"res://scripts/systems/event_table.gd",
	"res://scripts/ui/combat_hud.gd",
	"res://scripts/ui/map_view.gd",
	"res://scripts/ui/map_route_overlay.gd",
	"res://scripts/ui/inventory_screen.gd",
	"res://scripts/ui/map_screen.gd",
	"res://scripts/ui/pause_screen.gd",
	"res://scripts/ui/settings_screen.gd",
	"res://scripts/ui/relic_choice.gd",
	"res://scripts/ui/boon_choice.gd",
	"res://scripts/ui/shop_menu.gd",
	"res://scripts/ui/event_panel.gd",
	"res://scripts/ui/boss_health_bar.gd",
	"res://scripts/ui/interstitial.gd",
	"res://scripts/ui/death_summary.gd",
	"res://scripts/player/player.gd",
	"res://scripts/player/character_library.gd",
	"res://scripts/ui/character_select.gd",
	"res://data/enemies/enemy_move_data.gd",
	"res://scripts/enemies/enemy_data_library.gd",
	"res://scripts/enemies/enemy_base.gd",
	"res://scripts/enemies/enemy_registry.gd",
	"res://scripts/enemies/hound.gd",
	"res://scripts/enemies/em02_bone_archer.gd",
	"res://scripts/enemies/em03_soul_bat.gd",
	"res://scripts/enemies/em04_iron_guard.gd",
	"res://scripts/enemies/em05_plague_bug.gd",
	"res://scripts/enemies/em06_soul_priest.gd",
	"res://scripts/projectiles/projectile.gd",
	"res://scripts/components/hitbox.gd",
	"res://scripts/components/hurtbox.gd",
	"res://scripts/rooms/m0_room.gd",
	"res://scripts/ui/m0_debug.gd",
]


func _initialize() -> void:
	var failed := 0
	for path in SCRIPTS:
		var script = load(path)
		if script == null or not script.can_instantiate():
			push_error("LOAD FAIL %s" % path)
			failed += 1
	print("Compile check: %d/%d ok" % [SCRIPTS.size() - failed, SCRIPTS.size()])
	quit(1 if failed > 0 else 0)

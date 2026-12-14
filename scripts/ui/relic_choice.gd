# 遗物三选一（《设计文档》§14.5）：3 × 420 × 560、间距 48；候选按幕稀有度权重独立掷骰且去重。
class_name RelicChoice
extends UIChoiceOverlay

var _candidates: Array[LootTable.RelicDef] = []


## act_index：0 基；quality_boost：精英房品质提升；loot_seed：由 run_seed 派生，保证同 seed 可复现。
func setup_choice(act_index: int, quality_boost: bool, loot_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = loot_seed
	_candidates = LootTable.roll_relic_candidates(act_index, rng, GameState.relics, 3, quality_boost)


func _build(content: Control) -> void:
	var card_data_list: Array = []
	for relic in _candidates:
		card_data_list.append({
			"size": Vector2(420, 560),
			"rarity": relic.rarity,
			"name": relic.display_name,
			"badge": "%s · %s · %s" % [relic.label, relic.trigger, relic.rarity],
			"description": relic.effect,
			"footer": "E 拾取",
		})
	_build_choice(content, "选择一件遗物", card_data_list, 1)


func _card_spacing() -> float:
	return 48.0


func _pick(index: int) -> Dictionary:
	var relic := _candidates[index]
	GameState.add_relic(relic.id)
	return {"type": "relic", "id": relic.id, "name": relic.display_name}


func _feed_text(index: int) -> String:
	return "获得遗物：%s" % _candidates[index].display_name

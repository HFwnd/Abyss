# 祝福二选一（《设计文档》§14.6）：2 × 480 × 600、间距 64；候选来自当前路线祝福池并去重。
class_name BoonChoice
extends UIChoiceOverlay

var _candidates: Array[LootTable.BoonDef] = []

## 主角路线（绋 = 格挡反击；泠 = 连击位移；路线表待「开局路线」接入后替换）。
const CHARACTER_ROUTES := {
	&"ch01_fu": "格挡反击",
	&"ch02_ling": "连击位移",
}


func setup_choice(loot_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = loot_seed
	var route: String = CHARACTER_ROUTES.get(GameState.current_character, "格挡反击")
	_candidates = LootTable.roll_boon_candidates(route, rng, GameState.boons, 2)


func _build(content: Control) -> void:
	var card_data_list: Array = []
	for boon in _candidates:
		card_data_list.append({
			"size": Vector2(480, 600),
			"rarity": boon.rarity,
			"name": boon.display_name,
			"badge": "%s · %s" % [boon.target, boon.type],
			"description": boon.effect,
			"footer": "E 选择",
		})
	_build_choice(content, "选择一条祝福", card_data_list, 0)


func _card_spacing() -> float:
	return 64.0


func _pick(index: int) -> Dictionary:
	var boon := _candidates[index]
	GameState.add_boon(boon.id)
	return {"type": "boon", "id": boon.id, "name": boon.display_name}


func _feed_text(index: int) -> String:
	return "获得祝福：%s（%s）" % [_candidates[index].display_name, _candidates[index].effect]

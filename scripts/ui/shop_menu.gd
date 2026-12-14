# 商店（《设计文档》§14.7 / §10.5）：全屏压暗；顶部金币；4 个 300 × 380 货位。
# 货位构成：2 遗物、1 消耗品、1 钥匙 / 服务；E 购买，售罄灰显；重随刷新前 3 个货位（价格 +10/次）。
class_name ShopMenu
extends UIOverlay

const GOODS_PRICE_RANGE := Vector2i(40, 90)   # 经济表：商店商品 40–90 金币
const POTION_PRICE := 50
const CLEANSE_PRICE := 30
const KEY_PRICE := 25                          # 每店限购 1 把
const REROLL_BASE_PRICE := 15                  # 每次重随 +10

var _rng := RandomNumberGenerator.new()
var _slots: Array[Dictionary] = []
var _cards: Array[UICard] = []
var _focus: UIFocus
var _gold_label: Label
var _hint_label: Label
var _reroll_price := REROLL_BASE_PRICE


func setup_shop(shop_seed: int) -> void:
	_rng.seed = shop_seed
	_slots.clear()
	# 货位 1–2：遗物（稀有度按幕权重）。
	var relics := LootTable.roll_relic_candidates(_act_index(), _rng, GameState.relics, 2)
	for relic in relics:
		_slots.append({
			"kind": "relic", "id": relic.id, "name": relic.display_name,
			"price": _rng.randi_range(GOODS_PRICE_RANGE.x, GOODS_PRICE_RANGE.y),
			"rarity": relic.rarity, "description": relic.effect,
			"badge": "遗物 · %s" % relic.rarity, "sold": false,
		})
	# 货位 3：消耗品。
	if _rng.randf() < 0.5:
		_slots.append({"kind": "potion", "name": "生命药水", "price": POTION_PRICE,
			"description": "使用后回复 30% 生命（携带上限 3）", "badge": "消耗品", "sold": false})
	else:
		_slots.append({"kind": "cleanse", "name": "净化药剂", "price": CLEANSE_PRICE,
			"description": "使用后清除异常状态（携带上限 2）", "badge": "消耗品", "sold": false})
	# 货位 4：钥匙 / 服务。
	if _rng.randf() < 0.5:
		_slots.append({"kind": "key", "name": "深渊钥匙", "price": KEY_PRICE,
			"description": "开启宝藏房 / 事件选项（每店限购 1 把）", "badge": "钥匙", "sold": false})
	else:
		_slots.append({"kind": "reroll", "name": "重随服务", "price": _reroll_price,
			"description": "刷新前 3 个货位", "badge": "服务", "sold": false})


func _act_index() -> int:
	return clampi(RunManager.act_index, 0, 2)


func _build(content: Control) -> void:
	UIScrim.attach(content, 0.6)

	var title := UITheme.make_label("深渊商店", UITheme.SIZE_H1, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 120
	title.offset_bottom = 180
	content.add_child(title)

	# 顶部右对齐金币。
	var gold_row := HBoxContainer.new()
	gold_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gold_row.offset_left = -280
	gold_row.offset_top = 120
	gold_row.offset_right = -60
	gold_row.offset_bottom = 180
	gold_row.alignment = BoxContainer.ALIGNMENT_END
	gold_row.add_theme_constant_override("separation", 8)
	content.add_child(gold_row)
	gold_row.add_child(UITheme.make_icon_placeholder(Vector2(32, 32), UITheme.ACCENT_GOLD))
	_gold_label = UITheme.make_label(str(GameState.gold), UITheme.SIZE_BODY, UITheme.ACCENT_GOLD)
	gold_row.add_child(_gold_label)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 180
	content.add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	center.add_child(row)
	for i in _slots.size():
		var card := UICard.new()
		card.setup(_slot_card_data(i))
		row.add_child(card)
		_cards.append(card)
		card.selected.connect(_on_buy.bind(i))

	_hint_label = UITheme.make_label("E 购买 / Esc 离开", UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_top = -80
	_hint_label.offset_bottom = -40
	content.add_child(_hint_label)

	_focus = UIFocus.new()
	add_child(_focus)
	var focusables: Array[Control] = []
	focusables.assign(_cards)
	_focus.bind(focusables)
	_focus.focus(0)
	_focus.confirm_pressed.connect(_on_buy_focused)


func _slot_card_data(index: int) -> Dictionary:
	var slot := _slots[index]
	var footer := "E 购买 · %d 金币" % int(slot.price)
	if slot.sold:
		footer = "已售罄"
	return {
		"size": Vector2(300, 380),
		"rarity": slot.get("rarity", "普通"),
		"icon_color": UITheme.ACCENT_GOLD if slot.kind in ["potion", "key", "reroll"] else UITheme.rarity_color(slot.get("rarity", "普通")),
		"name": slot.name,
		"badge": slot.badge,
		"description": slot.description,
		"footer": footer,
	}


func _on_buy_focused(control: Control) -> void:
	_on_buy(_cards.find(control))


func _on_buy(index: int) -> void:
	if index < 0 or index >= _slots.size():
		return
	var slot := _slots[index]
	if slot.sold:
		_hint_label.text = "该货位已售罄"
		return
	var reason := _buy_fail_reason(slot)
	if not reason.is_empty():
		# 购买失败提示具体原因（§14.7）。
		_hint_label.text = reason
		return
	GameState.gold -= int(slot.price)
	_apply_purchase(slot)
	_gold_label.text = str(GameState.gold)
	_refresh_cards()


func _buy_fail_reason(slot: Dictionary) -> String:
	if GameState.gold < int(slot.price):
		return "金币不足：需要 %d，当前 %d" % [int(slot.price), GameState.gold]
	match slot.kind:
		"key":
			if slot.get("purchased", false):
				return "钥匙每店限购 1 把，本店已购"
		"potion":
			if int(GameState.consumables.get(&"potion", 0)) >= 3:
				return "生命药水已达携带上限（3）"
		"cleanse":
			if int(GameState.consumables.get(&"cleanse", 0)) >= 2:
				return "净化药剂已达携带上限（2）"
	return ""


func _apply_purchase(slot: Dictionary) -> void:
	match slot.kind:
		"relic":
			GameState.add_relic(slot.id)
			EventBus.feed.emit("购买遗物：%s" % slot.name)
		"potion":
			GameState.consumables[&"potion"] = int(GameState.consumables.get(&"potion", 0)) + 1
			EventBus.feed.emit("购买：生命药水")
		"cleanse":
			GameState.consumables[&"cleanse"] = int(GameState.consumables.get(&"cleanse", 0)) + 1
			EventBus.feed.emit("购买：净化药剂")
		"key":
			GameState.keys += 1
			slot.purchased = true  # 本店已购标志：每店限购 1 把，不依赖全局 GameState.keys。
			EventBus.feed.emit("购买：深渊钥匙")
		"reroll":
			_reroll()
	slot.sold = true
	if slot.kind == "reroll":
		# 重随货位本身不标记售罄，价格递增。
		slot.sold = false


func _reroll() -> void:
	_reroll_price += 10
	var relics := LootTable.roll_relic_candidates(_act_index(), _rng, GameState.relics, 2)
	for i in mini(3, _slots.size()):
		var slot := _slots[i]
		if i < relics.size():
			_slots[i] = {
				"kind": "relic", "id": relics[i].id, "name": relics[i].display_name,
				"price": _rng.randi_range(GOODS_PRICE_RANGE.x, GOODS_PRICE_RANGE.y),
				"rarity": relics[i].rarity, "description": relics[i].effect,
				"badge": "遗物 · %s" % relics[i].rarity, "sold": false,
			}
		else:
			_slots[i] = {
				"kind": "potion" if _rng.randf() < 0.5 else "cleanse",
				"name": "生命药水" if _rng.randf() < 0.5 else "净化药剂",
				"price": POTION_PRICE if _rng.randf() < 0.5 else CLEANSE_PRICE,
				"description": "消耗品", "badge": "消耗品", "sold": false,
			}
	# 服务货位价格刷新。
	for slot in _slots:
		if slot.kind == "reroll":
			slot.price = _reroll_price
	EventBus.feed.emit("重随：货位已刷新（%d 金币）" % _reroll_price)


func _refresh_cards() -> void:
	for i in _cards.size():
		var card := _cards[i]
		var data := _slot_card_data(i)
		card.data = data
		card.set_footer(data.footer)
		card.set_dimmed(_slots[i].sold)

class_name GameManager
extends Node

signal state_changed
signal hint_changed(text: String)

const COSTS := {
	"plate": 1,
	"bag": 10,
	"box": 50,
	"robot": 500,
}

const ROBOT_MAX_LEVEL := 5
const ROBOT_UPGRADE_COSTS := {
	1: 150,
	2: 225,
	3: 340,
	4: 510,
}
const LOTTERY_COST := 1000

const JOB_PLAYER_EXP := {
	"plate": 4,
	"bag": 10,
	"box": 22,
}
const FIRST_ORDER_DELAY_SECONDS := 35.0
const ORDER_INTERVAL_SECONDS := 120.0
const ORDER_TEMPLATES := [
	{"id": "clean_plate_order", "unlock": "", "target_id": "clean_plate", "target_name": "干净盘子", "required": 3, "reward_coins": 10, "reward_exp": 6},
	{"id": "can_order", "unlock": "bag", "target_id": "can", "target_name": "易拉罐", "required": 2, "reward_coins": 16, "reward_exp": 8},
	{"id": "old_shoe_order", "unlock": "bag", "target_id": "old_shoe", "target_name": "旧鞋", "required": 1, "reward_coins": 20, "reward_exp": 8},
	{"id": "wallet_order", "unlock": "box", "target_id": "wallet", "target_name": "旧钱包", "required": 1, "reward_coins": 35, "reward_exp": 12},
	{"id": "lucky_cat_order", "unlock": "box", "target_id": "lucky_cat", "target_name": "招财猫", "required": 1, "reward_coins": 60, "reward_exp": 16},
]

var coins := 2
var player_level := 1
var player_exp := 0
var player_exp_required := 24
var robot_purchased := false
var robot_level := 1
var ending_started := false
var active_order := {}
var order_time_remaining := FIRST_ORDER_DELAY_SECONDS
var last_order_countdown_second := -1

var completed_counts := {
	"plate": 0,
	"bag": 0,
	"box": 0,
}

var unlocked := {
	"plate": true,
	"bag": false,
	"box": false,
	"robot": false,
}

var skill_data := {
	"plate": {"name": "盘子清洗", "level": 1, "exp": 0, "required": 5, "reward": 3, "unlock": "bag"},
	"bag": {"name": "垃圾袋拆解", "level": 1, "exp": 0, "required": 5, "reward": 5, "unlock": "box"},
	"box": {"name": "纸箱开封", "level": 1, "exp": 0, "required": 5, "reward": 20, "unlock": ""},
}


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if not active_order.is_empty():
		return

	order_time_remaining = maxf(0.0, order_time_remaining - delta)
	var countdown_second := ceili(order_time_remaining)
	if countdown_second != last_order_countdown_second:
		last_order_countdown_second = countdown_second
		state_changed.emit()

	if order_time_remaining <= 0.0:
		_generate_next_order()


func can_buy(item_type: String) -> bool:
	if not COSTS.has(item_type):
		return false
	if item_type != "plate" and not unlocked.get(item_type, false):
		return false
	if item_type == "robot" and robot_purchased:
		return false
	return coins >= int(COSTS[item_type])


func buy_item(item_type: String) -> bool:
	if not unlocked.get(item_type, false):
		_set_hint("货架上还没有出现这种旧物。")
		return false

	var cost := int(COSTS.get(item_type, 0))
	if coins < cost:
		_set_hint("金币不足，还需要继续回收。")
		return false

	coins -= cost
	_refresh_robot_unlock()
	state_changed.emit()
	return true


func buy_robot() -> bool:
	if robot_purchased:
		_set_hint("机器人已经在桌面上待命。")
		return false
	if not unlocked["robot"]:
		_set_hint("你还没有攒够购买机器人的资本。")
		return false
	if coins < COSTS["robot"]:
		_set_hint("购买机器人需要 500 金币。")
		return false

	coins -= COSTS["robot"]
	robot_purchased = true
	_set_hint("小型机器人启动了。它一次最多排队 3 个任务。")
	state_changed.emit()
	return true


func get_robot_upgrade_cost() -> int:
	if robot_level >= ROBOT_MAX_LEVEL:
		return 0
	return int(ROBOT_UPGRADE_COSTS.get(robot_level, 0))


func can_upgrade_robot() -> bool:
	return robot_purchased and robot_level < ROBOT_MAX_LEVEL and coins >= get_robot_upgrade_cost()


func upgrade_robot() -> bool:
	if not robot_purchased:
		_set_hint("先购买小型机器人，才能升级。")
		return false
	if robot_level >= ROBOT_MAX_LEVEL:
		_set_hint("机器人已经满级。")
		return false

	var cost := get_robot_upgrade_cost()
	if coins < cost:
		_set_hint("升级机器人需要 %d 金币。" % cost)
		return false

	coins -= cost
	robot_level += 1
	_set_hint("机器人升到 Lv.%d，处理速度提升。" % robot_level)
	state_changed.emit()
	return true


func get_robot_speed_multiplier() -> float:
	return 1.0 + float(robot_level - 1) * 0.25


func can_buy_lottery() -> bool:
	return coins >= LOTTERY_COST


func buy_lottery() -> bool:
	if not can_buy_lottery():
		_set_hint("彩票需要 1000 金币，继续回收旧物再来试手气。")
		return false

	coins -= LOTTERY_COST
	ending_started = true
	state_changed.emit()
	return true


func get_save_data() -> Dictionary:
	return {
		"coins": coins,
		"player_level": player_level,
		"player_exp": player_exp,
		"player_exp_required": player_exp_required,
		"robot_purchased": robot_purchased,
		"robot_level": robot_level,
		"ending_started": ending_started,
		"active_order": active_order.duplicate(true),
		"order_time_remaining": order_time_remaining,
		"completed_counts": completed_counts.duplicate(true),
		"unlocked": unlocked.duplicate(true),
		"skill_data": skill_data.duplicate(true),
	}


func load_save_data(data: Dictionary) -> void:
	coins = int(data.get("coins", coins))
	player_level = int(data.get("player_level", player_level))
	player_exp = int(data.get("player_exp", player_exp))
	player_exp_required = int(data.get("player_exp_required", player_exp_required))
	robot_purchased = bool(data.get("robot_purchased", robot_purchased))
	robot_level = clampi(int(data.get("robot_level", robot_level)), 1, ROBOT_MAX_LEVEL)
	ending_started = bool(data.get("ending_started", ending_started))
	order_time_remaining = maxf(0.0, float(data.get("order_time_remaining", order_time_remaining)))

	if data.has("completed_counts") and data["completed_counts"] is Dictionary:
		var saved_counts := data["completed_counts"] as Dictionary
		completed_counts = saved_counts.duplicate(true)
	if data.has("unlocked") and data["unlocked"] is Dictionary:
		var saved_unlocked := data["unlocked"] as Dictionary
		unlocked = saved_unlocked.duplicate(true)
	if data.has("skill_data") and data["skill_data"] is Dictionary:
		var saved_skill_data := data["skill_data"] as Dictionary
		skill_data = saved_skill_data.duplicate(true)
	if data.has("active_order") and data["active_order"] is Dictionary:
		active_order = (data["active_order"] as Dictionary).duplicate(true)


func complete_job(item_type: String) -> Array:
	if not completed_counts.has(item_type):
		return []

	completed_counts[item_type] += 1
	_add_player_exp(int(JOB_PLAYER_EXP.get(item_type, 0)))
	_add_skill_exp(item_type, 1)

	var outputs: Array = []
	match item_type:
		"plate":
			outputs = [{"id": "clean_plate", "name": "干净盘子", "value": 2}]
			_set_hint("盘子洗干净了，把它拖进售卖箱。")
		"bag":
			outputs = LootTable.roll_bag()
			_set_hint("垃圾袋拆开了，回收物掉到了桌面上。")
		"box":
			outputs = LootTable.roll_box()
			_set_hint("纸箱打开了，值钱旧物掉到了桌面上。")

	var surprise_text := _apply_loot_events(outputs)
	_refresh_robot_unlock()
	if not surprise_text.is_empty():
		_set_hint("惊喜：%s" % surprise_text)
	state_changed.emit()
	return outputs


func sell_loot(item: Dictionary) -> int:
	var value := int(item.get("value", 0))
	if value <= 0:
		_set_hint("这个东西没有可回收价值。")
		return 0

	coins += value
	var order_text := _apply_order_delivery(item)
	var hint := "售卖 %s，获得 %d 金币。" % [String(item.get("name", "回收物")), value]
	if not order_text.is_empty():
		hint += " %s" % order_text
	_set_hint(hint)
	_refresh_robot_unlock()
	state_changed.emit()
	return value


func get_process_speed_multiplier() -> float:
	return 1.0 + float(min(player_level, 5) - 1) * 0.10


func get_skill_level(item_type: String) -> int:
	return int(skill_data.get(item_type, {}).get("level", 1))


func get_skill_exp(item_type: String) -> int:
	return int(skill_data.get(item_type, {}).get("exp", 0))


func get_skill_required(item_type: String) -> int:
	return int(skill_data.get(item_type, {}).get("required", 1))


func get_skill_name(item_type: String) -> String:
	return String(skill_data.get(item_type, {}).get("name", item_type))


func get_order_display_text() -> String:
	if active_order.is_empty():
		return "暂无委托\n新委托将在 %s 后送达" % _format_time(order_time_remaining)

	return "%s %d / %d\n奖励：%d 金币 + %d 经验" % [
		String(active_order.get("target_name", "回收物")),
		int(active_order.get("progress", 0)),
		int(active_order.get("required", 1)),
		int(active_order.get("reward_coins", 0)),
		int(active_order.get("reward_exp", 0)),
	]


func get_order_progress_ratio() -> float:
	if active_order.is_empty():
		return 0.0

	var required := maxf(1.0, float(active_order.get("required", 1)))
	return clampf(float(active_order.get("progress", 0)) / required, 0.0, 1.0)


func _add_player_exp(amount: int) -> void:
	if amount <= 0 or player_level >= 5:
		return

	player_exp += amount
	while player_level < 5 and player_exp >= player_exp_required:
		player_exp -= player_exp_required
		player_level += 1
		player_exp_required += 12
		_set_hint("角色升到 Lv.%d，处理速度提升了。" % player_level)

	if player_level >= 5:
		player_exp = min(player_exp, player_exp_required)


func _add_skill_exp(item_type: String, amount: int) -> void:
	if not skill_data.has(item_type):
		return

	var data: Dictionary = skill_data[item_type]
	data["exp"] = int(data["exp"]) + amount
	if int(data["exp"]) >= int(data["required"]):
		data["exp"] = 0
		data["level"] = int(data["level"]) + 1
		coins += int(data["reward"])

		var unlock_type := String(data.get("unlock", ""))
		if not unlock_type.is_empty() and not unlocked[unlock_type]:
			unlocked[unlock_type] = true
			_set_hint("%s升到 Lv.%d，奖励 %d 金币。新的回收物出现了。" % [String(data["name"]), int(data["level"]), int(data["reward"])])
		elif unlocked["box"] and not unlocked["robot"]:
			_set_hint("%s升到 Lv.%d，奖励 %d 金币。当前回收工具已开放，可以继续经营和升级。" % [String(data["name"]), int(data["level"]), int(data["reward"])])
		else:
			_set_hint("%s升到 Lv.%d，奖励 %d 金币。" % [String(data["name"]), int(data["level"]), int(data["reward"])])

	skill_data[item_type] = data


func _apply_loot_events(outputs: Array) -> String:
	var surprise_texts: Array[String] = []
	for loot in outputs:
		if not (loot is Dictionary):
			continue

		var event_type := String(loot.get("event_type", ""))
		var event_amount := int(loot.get("event_amount", 0))
		if event_type.is_empty() or event_amount <= 0:
			continue

		match event_type:
			"bonus_coins":
				coins += event_amount
			"bonus_exp":
				_add_player_exp(event_amount)
			_:
				continue

		var event_text := String(loot.get("event_text", ""))
		if event_text.is_empty():
			event_text = "%s触发了额外奖励。" % String(loot.get("name", "稀有物品"))
		surprise_texts.append(event_text)

	return "；".join(surprise_texts)


func _apply_order_delivery(item: Dictionary) -> String:
	if active_order.is_empty():
		return ""
	if String(item.get("id", "")) != String(active_order.get("target_id", "")):
		return ""

	active_order["progress"] = int(active_order.get("progress", 0)) + 1
	var progress := int(active_order.get("progress", 0))
	var required := int(active_order.get("required", 1))
	if progress < required:
		return "委托进度：%s %d/%d。" % [String(active_order.get("target_name", "回收物")), progress, required]

	var reward_coins := int(active_order.get("reward_coins", 0))
	var reward_exp := int(active_order.get("reward_exp", 0))
	coins += reward_coins
	_add_player_exp(reward_exp)
	var completed_name := String(active_order.get("target_name", "回收物"))
	active_order.clear()
	order_time_remaining = ORDER_INTERVAL_SECONDS
	last_order_countdown_second = -1
	return "委托完成：交付%s，额外获得 %d 金币和 %d 经验。" % [completed_name, reward_coins, reward_exp]


func _generate_next_order() -> void:
	var templates := _get_available_order_templates()
	if templates.is_empty():
		order_time_remaining = ORDER_INTERVAL_SECONDS
		last_order_countdown_second = -1
		state_changed.emit()
		return

	var template: Dictionary = templates.pick_random().duplicate(true)
	template["progress"] = 0
	active_order = template
	order_time_remaining = ORDER_INTERVAL_SECONDS
	last_order_countdown_second = -1
	_set_hint("新的回收委托来了：交付 %d 个%s。" % [int(active_order["required"]), String(active_order["target_name"])])
	state_changed.emit()


func _get_available_order_templates() -> Array:
	var templates := []
	for template in ORDER_TEMPLATES:
		var unlock := String(template.get("unlock", ""))
		if unlock.is_empty() or bool(unlocked.get(unlock, false)):
			templates.append(template)
	return templates


func _format_time(seconds: float) -> String:
	var total_seconds: int = maxi(0, ceili(seconds))
	var minutes: int = total_seconds / 60
	var remainder: int = total_seconds % 60
	return "%02d:%02d" % [minutes, remainder]


func _refresh_robot_unlock() -> void:
	if coins >= COSTS["robot"] and not unlocked["robot"]:
		unlocked["robot"] = true
		_set_hint("你已经攒够资本，小型机器人出现在货架上。")


func _set_hint(text: String) -> void:
	hint_changed.emit(text)

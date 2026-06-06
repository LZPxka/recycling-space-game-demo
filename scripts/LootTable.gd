class_name LootTable
extends RefCounted

const BAG_TABLE := [
	{"id": "rotten_apple", "name": "烂苹果", "value": 4, "weight": 48},
	{"id": "can", "name": "易拉罐", "value": 9, "weight": 34},
	{"id": "old_shoe", "name": "旧鞋", "value": 26, "weight": 14},
	{"id": "crumpled_wallet", "name": "皱巴巴的钱包", "value": 35, "weight": 4, "event_type": "bonus_coins", "event_amount": 8, "event_text": "钱包夹层里还藏着 8 枚金币"},
]

const BOX_TABLE := [
	{"id": "old_shoe", "name": "旧鞋", "value": 18, "weight": 28},
	{"id": "clock", "name": "旧闹钟", "value": 34, "weight": 26},
	{"id": "wallet", "name": "旧钱包", "value": 55, "weight": 22},
	{"id": "lucky_cat", "name": "招财猫", "value": 110, "weight": 14},
	{"id": "complete_lucky_cat", "name": "完整招财猫", "value": 140, "weight": 6, "event_type": "bonus_coins", "event_amount": 25, "event_text": "招财猫肚子里掉出 25 枚金币"},
	{"id": "robot_part", "name": "机器人零件", "value": 70, "weight": 4, "event_type": "bonus_exp", "event_amount": 10, "event_text": "研究零件后获得 10 点角色经验"},
]

static func roll_bag() -> Array:
	return [_roll_one(BAG_TABLE), _roll_one(BAG_TABLE)]


static func roll_box() -> Array:
	return [_roll_one(BOX_TABLE), _roll_one(BOX_TABLE), _roll_one(BOX_TABLE)]


static func _roll_one(table: Array) -> Dictionary:
	var total_weight := 0
	for entry in table:
		total_weight += int(entry["weight"])

	var roll := randi_range(1, total_weight)
	var accumulated := 0
	for entry in table:
		accumulated += int(entry["weight"])
		if roll <= accumulated:
			return entry.duplicate()

	return table.back().duplicate()

extends Control

const DRAGGABLE_ITEM_SCRIPT := preload("res://scripts/DraggableItem.gd")
const SELL_BIN_SCRIPT := preload("res://scripts/SellBin.gd")
const ROBOT_DROP_ZONE_SCRIPT := preload("res://scripts/RobotDropZone.gd")
const FOCUS_PROCESSOR_SCRIPT := preload("res://scripts/FocusProcessor.gd")
const SCRATCH_ENDING_SCRIPT := preload("res://scripts/ScratchEnding.gd")
const AUDIO_MANAGER_SCRIPT := preload("res://scripts/AudioManager.gd")
const SAVE_PATH := "user://savegame.json"

const WORK_ITEMS := {
	"plate": {
		"id": "plate",
		"name": "脏盘子",
		"asset": "res://assets/generated/plate_dirty.png",
		"size": Vector2(136, 136),
	},
	"bag": {
		"id": "bag",
		"name": "垃圾袋",
		"asset": "res://assets/generated/trash_bag.png",
		"size": Vector2(140, 140),
	},
	"box": {
		"id": "box",
		"name": "纸箱",
		"asset": "res://assets/generated/cardboard_box.png",
		"size": Vector2(146, 146),
	},
}

const LOOT_ASSETS := {
	"clean_plate": "res://assets/generated/clean_plate.png",
	"rotten_apple": "res://assets/generated/rotten_apple.png",
	"can": "res://assets/generated/can.png",
	"old_shoe": "res://assets/generated/old_shoe.png",
	"clock": "res://assets/generated/clock.png",
	"wallet": "res://assets/generated/wallet.png",
	"crumpled_wallet": "res://assets/generated/wallet.png",
	"lucky_cat": "res://assets/generated/lucky_cat.png",
	"complete_lucky_cat": "res://assets/generated/lucky_cat.png",
	"robot_part": "res://assets/generated/robot.png",
}

const DIALOG_LINES := [
	"你醒来时，面前是一张堆满旧物的回收桌。",
	"这里的规则很简单：买来旧物，亲手清理或拆解，再把有价值的东西卖掉。",
	"先买一个盘子。把它拖到顺手的位置，单击盘子进入清洗视图。",
]

var manager: GameManager
var desktop: Control
var sell_bin
var robot_zone
var lottery_panel: PanelContainer
var lottery_button: Button
var focus_processor
var scratch_ending
var audio_manager

var coin_label: Label
var level_label: Label
var count_label: Label
var hint_label: Label
var player_exp_bar: ProgressBar
var buttons := {}
var robot_upgrade_panel: PanelContainer
var robot_upgrade_label: Label
var robot_upgrade_button: Button
var skill_rows := {}
var skill_labels := {}
var skill_bars := {}
var current_goal_label: Label
var order_status_label: Label
var order_progress_bar: ProgressBar
var dialog_overlay: Control
var dialog_text: Label
var dialog_index := 0


func _ready() -> void:
	randomize()
	_build_scene()
	_setup_manager()
	_show_dialog()
	audio_manager.call_deferred("start_bgm")


func _setup_manager() -> void:
	manager = GameManager.new()
	add_child(manager)
	manager.state_changed.connect(_refresh_state)
	manager.hint_changed.connect(_set_hint)

	_refresh_state()
	_set_hint("购买盘子后，它会落到桌面上。拖动摆放，单击进入处理。")


func _build_scene() -> void:
	var background := TextureRect.new()
	background.texture = load("res://assets/generated/background.svg")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	root.add_child(_build_header())
	root.add_child(_build_play_area())

	focus_processor = FOCUS_PROCESSOR_SCRIPT.new()
	focus_processor.processing_finished.connect(_on_processing_finished)
	focus_processor.processing_cancelled.connect(_on_processing_cancelled)
	focus_processor.sfx_requested.connect(_play_sfx)
	add_child(focus_processor)

	scratch_ending = SCRATCH_ENDING_SCRIPT.new()
	scratch_ending.sfx_requested.connect(_play_sfx)
	scratch_ending.closed.connect(_on_scratch_closed)
	add_child(scratch_ending)

	audio_manager = AUDIO_MANAGER_SCRIPT.new()
	add_child(audio_manager)

	_build_dialog_overlay()


func _build_header() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 96)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.045, 0.055, 0.055, 0.82), Color(0.86, 0.69, 0.36, 0.82)))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	root.add_child(row)

	var coin_group := HBoxContainer.new()
	coin_group.custom_minimum_size = Vector2(122, 0)
	coin_group.add_theme_constant_override("separation", 6)
	var coin_icon := TextureRect.new()
	coin_icon.texture = load("res://assets/generated/coin.png")
	coin_icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.custom_minimum_size = Vector2(30, 30)
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_group.add_child(coin_icon)
	coin_label = _make_stat_label("2", 70)
	coin_group.add_child(coin_label)

	level_label = _make_stat_label("角色 Lv.1", 110)
	count_label = _make_stat_label("效率 1.00x", 100)

	row.add_child(coin_group)
	row.add_child(level_label)
	row.add_child(count_label)

	var hint_panel := PanelContainer.new()
	hint_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_panel.custom_minimum_size = Vector2(520, 42)
	hint_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.075, 0.065, 0.88), Color(0.62, 0.76, 0.58, 0.76), 8, 2))
	row.add_child(hint_panel)

	var hint_margin := MarginContainer.new()
	hint_margin.add_theme_constant_override("margin_left", 14)
	hint_margin.add_theme_constant_override("margin_right", 14)
	hint_margin.add_theme_constant_override("margin_top", 6)
	hint_margin.add_theme_constant_override("margin_bottom", 6)
	hint_panel.add_child(hint_margin)

	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", 18)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_margin.add_child(hint_label)

	var exp_row := HBoxContainer.new()
	exp_row.add_theme_constant_override("separation", 10)
	root.add_child(exp_row)

	var exp_label := Label.new()
	exp_label.text = "角色经验"
	exp_label.custom_minimum_size = Vector2(76, 0)
	exp_label.add_theme_font_size_override("font_size", 14)
	exp_row.add_child(exp_label)

	player_exp_bar = _make_progress_bar()
	exp_row.add_child(player_exp_bar)
	return panel


func _build_play_area() -> Control:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)

	var desk_panel := PanelContainer.new()
	desk_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desk_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desk_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.38, 0.22, 0.11, 0.76), Color(0.84, 0.58, 0.30, 0.88), 14, 2))
	row.add_child(desk_panel)

	var desk_margin := MarginContainer.new()
	desk_margin.add_theme_constant_override("margin_left", 14)
	desk_margin.add_theme_constant_override("margin_right", 14)
	desk_margin.add_theme_constant_override("margin_top", 14)
	desk_margin.add_theme_constant_override("margin_bottom", 14)
	desk_panel.add_child(desk_margin)

	desktop = Control.new()
	desktop.clip_contents = true
	desktop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desktop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desktop.resized.connect(_position_static_tools)
	desk_margin.add_child(desktop)

	var desk_texture := TextureRect.new()
	desk_texture.texture = load("res://assets/generated/desk_table.png")
	desk_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	desk_texture.stretch_mode = TextureRect.STRETCH_SCALE
	desk_texture.set_anchors_preset(Control.PRESET_FULL_RECT)
	desk_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desktop.add_child(desk_texture)

	var desk_label := Label.new()
	desk_label.text = "回收桌"
	desk_label.position = Vector2(8, 4)
	desk_label.add_theme_font_size_override("font_size", 24)
	desk_label.modulate = Color(1, 0.92, 0.68, 0.75)
	desktop.add_child(desk_label)

	lottery_panel = _build_lottery_panel()
	desktop.add_child(lottery_panel)

	sell_bin = SELL_BIN_SCRIPT.new()
	desktop.add_child(sell_bin)

	robot_zone = ROBOT_DROP_ZONE_SCRIPT.new()
	robot_zone.visible = false
	robot_zone.task_finished.connect(_on_robot_task_finished)
	robot_zone.robot_active_changed.connect(_on_robot_active_changed)
	desktop.add_child(robot_zone)

	row.add_child(_build_shop())
	return row


func _build_shop() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(330, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.07, 0.07, 0.82), Color(0.48, 0.67, 0.56, 0.82)))

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(margin)

	var shop := VBoxContainer.new()
	shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop.add_theme_constant_override("separation", 10)
	margin.add_child(shop)

	var title := Label.new()
	title.text = "旧物货架"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	shop.add_child(title)

	var tip := Label.new()
	tip.text = "购买后会落到桌面"
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.add_theme_font_size_override("font_size", 14)
	tip.modulate = Color(0.86, 0.91, 0.82, 0.78)
	shop.add_child(tip)

	current_goal_label = Label.new()
	current_goal_label.text = "当前目标：清洗 5 个盘子，解锁垃圾袋"
	current_goal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	current_goal_label.add_theme_font_size_override("font_size", 14)
	current_goal_label.modulate = Color(1.0, 0.91, 0.64, 0.95)
	shop.add_child(current_goal_label)

	shop.add_child(_build_order_panel())

	buttons["plate"] = _make_button("买盘子 -1", _on_buy_work.bind("plate"))
	buttons["bag"] = _make_button("垃圾袋未解锁", _on_buy_work.bind("bag"))
	buttons["box"] = _make_button("纸箱未解锁", _on_buy_work.bind("box"))
	buttons["robot"] = _make_button("机器人未解锁", _on_buy_robot)

	shop.add_child(buttons["plate"])
	shop.add_child(buttons["bag"])
	shop.add_child(buttons["box"])
	shop.add_child(buttons["robot"])

	shop.add_child(_build_skill_panel())
	shop.add_child(_build_robot_upgrade_panel())
	shop.add_child(_build_save_panel())

	var note := Label.new()
	note.text = "操作：拖动物件摆放。单击未处理物进入放大处理。把产物拖进售卖箱；垃圾袋/纸箱可拖给机器人。"
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 13)
	note.modulate = Color(0.88, 0.91, 0.84, 0.82)
	shop.add_child(note)

	return panel


func _build_order_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.055, 0.04, 0.82), Color(0.92, 0.72, 0.34, 0.82)))

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var title := Label.new()
	title.text = "回收委托"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	box.add_child(title)

	order_status_label = Label.new()
	order_status_label.text = "暂无委托"
	order_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_status_label.add_theme_font_size_override("font_size", 13)
	order_status_label.modulate = Color(0.96, 0.92, 0.76, 0.94)
	box.add_child(order_status_label)

	order_progress_bar = _make_progress_bar()
	order_progress_bar.custom_minimum_size = Vector2(0, 12)
	box.add_child(order_progress_bar)
	return panel


func _build_skill_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.05, 0.05, 0.78), Color(0.42, 0.62, 0.48, 0.65)))

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 7)
	margin.add_child(box)

	var title := Label.new()
	title.text = "熟练度"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	box.add_child(title)

	for item_type in ["plate", "bag", "box"]:
		var row := VBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 3)
		box.add_child(row)
		skill_rows[item_type] = row

		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 13)
		row.add_child(label)
		skill_labels[item_type] = label

		var bar := _make_progress_bar()
		bar.custom_minimum_size = Vector2(0, 12)
		row.add_child(bar)
		skill_bars[item_type] = bar

	return panel


func _build_robot_upgrade_panel() -> Control:
	robot_upgrade_panel = PanelContainer.new()
	robot_upgrade_panel.visible = false
	robot_upgrade_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	robot_upgrade_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.035, 0.055, 0.06, 0.84), Color(0.58, 0.87, 0.91, 0.82)))

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	robot_upgrade_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 7)
	margin.add_child(box)

	var title := Label.new()
	title.text = "机器人升级区"
	title.add_theme_font_size_override("font_size", 18)
	box.add_child(title)

	robot_upgrade_label = Label.new()
	robot_upgrade_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	robot_upgrade_label.add_theme_font_size_override("font_size", 13)
	box.add_child(robot_upgrade_label)

	robot_upgrade_button = _make_button("升级机器人", _on_upgrade_robot)
	robot_upgrade_button.custom_minimum_size = Vector2(0, 46)
	box.add_child(robot_upgrade_button)

	return robot_upgrade_panel


func _build_save_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.045, 0.05, 0.045, 0.78), Color(0.86, 0.69, 0.36, 0.72)))

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 7)
	margin.add_child(box)

	var title := Label.new()
	title.text = "存档"
	title.add_theme_font_size_override("font_size", 18)
	box.add_child(title)

	var save_button := _make_button("保存进度", _save_game)
	save_button.custom_minimum_size = Vector2(0, 44)
	box.add_child(save_button)

	var load_button := _make_button("读取进度", _load_game)
	load_button.custom_minimum_size = Vector2(0, 44)
	box.add_child(load_button)
	return panel


func _build_lottery_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.custom_minimum_size = Vector2(360, 148)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.055, 0.04, 0.94), Color(1.0, 0.82, 0.34, 0.96), 10, 2))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var title := Label.new()
	title.text = "彩票摊出现了"
	title.add_theme_font_size_override("font_size", 18)
	box.add_child(title)

	var tip := Label.new()
	tip.text = "你终于攒够了很多钱。要不要花 1000 金币试试手气？"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 13)
	tip.modulate = Color(0.96, 0.92, 0.76, 0.92)
	box.add_child(tip)

	lottery_button = _make_button("购买彩票\n1000 金币", _on_buy_lottery)
	lottery_button.custom_minimum_size = Vector2(0, 42)
	box.add_child(lottery_button)
	return panel


func _on_buy_work(item_type: String) -> void:
	if not manager.buy_item(item_type):
		_refresh_state()
		return

	var item_size: Vector2 = WORK_ITEMS[item_type].get("size", Vector2(140, 140))
	var item = _spawn_work_item(item_type, _random_desktop_position(item_size))
	_play_sfx("buy")
	_set_hint("%s落到桌面上了。拖动摆放，单击进入处理。" % item.display_name)
	_refresh_state()


func _on_buy_robot() -> void:
	if manager.buy_robot():
		robot_zone.visible = true
		robot_zone.set_speed_multiplier(manager.get_robot_speed_multiplier())
		_play_sfx("buy")
		_position_static_tools()
	_refresh_state()


func _on_upgrade_robot() -> void:
	if manager.upgrade_robot():
		robot_zone.set_speed_multiplier(manager.get_robot_speed_multiplier())
		_play_sfx("upgrade")
	_refresh_state()


func _spawn_work_item(item_type: String, item_position: Vector2) -> DraggableItem:
	var config: Dictionary = WORK_ITEMS[item_type].duplicate()
	config["kind"] = "work"
	config["processable"] = true
	config["sellable"] = false
	return _spawn_item(config, item_position)


func _spawn_loot_item(loot: Dictionary, item_position: Vector2) -> DraggableItem:
	var config := {
		"id": String(loot.get("id", "")),
		"name": String(loot.get("name", "未知物品")),
		"value": int(loot.get("value", 0)),
		"asset": String(LOOT_ASSETS.get(String(loot.get("id", "")), "res://assets/generated/can.png")),
		"size": Vector2(112, 112),
		"kind": "loot",
		"processable": false,
		"sellable": int(loot.get("value", 0)) > 0,
	}
	return _spawn_item(config, item_position)


func _spawn_item(config: Dictionary, item_position: Vector2) -> DraggableItem:
	var item: DraggableItem = DRAGGABLE_ITEM_SCRIPT.new()
	desktop.add_child(item)
	item.setup(config)
	item.set_drag_bounds(desktop)
	item.position = _clamp_desktop_position(item_position, item.size)
	item.item_clicked.connect(_on_item_clicked)
	item.item_dropped.connect(_on_item_dropped)
	_keep_static_tools_on_top()
	return item


func _on_item_clicked(item: DraggableItem) -> void:
	if item.item_kind == "work" and item.processable:
		focus_processor.set_speed_multiplier(manager.get_process_speed_multiplier())
		match item.item_type:
			"plate":
				focus_processor.start_plate(item)
			"bag":
				focus_processor.start_bag(item)
			"box":
				focus_processor.start_box(item)
		return

	_set_hint("%s，价值 %d 金币。拖进售卖箱出售。" % [item.display_name, item.value])


func _on_item_dropped(item: DraggableItem) -> void:
	if sell_bin.overlaps_item(item):
		if sell_bin.can_accept(item):
			manager.sell_loot(item.data)
			_play_sfx("sell")
			item.queue_free()
			_refresh_state()
			return
		_set_hint("这个物品暂时不能放进售卖箱。")
		_play_sfx("drop")
		return

	if robot_zone.visible and robot_zone.overlaps_item(item):
		if robot_zone.is_supported_item(item) and robot_zone.can_accept_item(item):
			robot_zone.set_speed_multiplier(manager.get_robot_speed_multiplier())
			if robot_zone.add_task(robot_zone.make_task_from_item(item)):
				_play_sfx("drop")
				_set_hint("%s放上机器人托盘。" % item.display_name)
				item.queue_free()
				return
		if robot_zone.is_supported_item(item):
			_bounce_item_to_desktop_center(item)
			_set_hint("机器人已经忙不过来了，先放回桌面中央。")
			_play_sfx("drop")
			return
		_bounce_item_to_desktop_center(item)
		_set_hint("机器人只会处理垃圾袋和纸箱。")
		_play_sfx("drop")
		return

	_play_sfx("drop")


func _on_processing_finished(item_type: String, origin_position: Vector2, source_item) -> void:
	if is_instance_valid(source_item):
		source_item.queue_free()

	var unlocked_before := manager.unlocked.duplicate()
	var outputs: Array = manager.complete_job(item_type)
	_spawn_outputs(outputs, origin_position)
	if _unlocked_changed(unlocked_before):
		_play_sfx("unlock")
	else:
		_play_sfx("drop")
	_refresh_state()


func _on_processing_cancelled(item_type: String, source_item) -> void:
	if source_item != null and is_instance_valid(source_item):
		_set_hint("%s先放回桌面，处理进度已保留。" % source_item.display_name)
	else:
		_set_hint("处理已暂停。")


func _on_robot_task_finished(item_type: String, _spawn_position: Vector2) -> void:
	var unlocked_before := manager.unlocked.duplicate()
	var outputs: Array = manager.complete_job(item_type)
	_spawn_outputs(outputs, desktop.size * 0.5)
	if _unlocked_changed(unlocked_before):
		_play_sfx("unlock")
	else:
		_play_sfx("drop")
	_set_hint("机器人处理完成，产物掉到了桌面上。")
	_refresh_state()


func _spawn_outputs(outputs: Array, origin_position: Vector2) -> void:
	for index in range(outputs.size()):
		var angle := randf_range(0.0, TAU)
		var distance := randf_range(42.0, 118.0)
		var offset := Vector2(cos(angle), sin(angle)) * distance
		var loot: Dictionary = outputs[index] as Dictionary
		var item := _spawn_loot_item(loot, origin_position + offset)
		item.rotation_degrees = randf_range(-8.0, 8.0)


func _bounce_item_to_desktop_center(item: DraggableItem) -> void:
	var angle := randf_range(0.0, TAU)
	var distance := randf_range(28.0, 92.0)
	var center: Vector2 = desktop.size * 0.5 - item.size * 0.5
	item.position = _clamp_desktop_position(center + Vector2(cos(angle), sin(angle)) * distance, item.size)
	item.z_index = 0


func _refresh_state() -> void:
	if manager == null:
		return

	coin_label.text = "%d" % manager.coins
	level_label.text = "角色 Lv.%d" % manager.player_level
	count_label.text = "效率 %.2fx" % manager.get_process_speed_multiplier()
	player_exp_bar.max_value = manager.player_exp_required
	player_exp_bar.value = manager.player_exp

	buttons["plate"].text = "盘子\n1 金币"
	buttons["bag"].text = "垃圾袋\n10 金币" if manager.unlocked["bag"] else "？？？\n新的旧物"
	buttons["box"].text = "纸箱\n50 金币" if manager.unlocked["box"] else "？？？\n新的旧物"
	buttons["robot"].text = "小型机器人\n500 金币" if manager.unlocked["robot"] else "？？？\n自动工具"

	buttons["plate"].disabled = not manager.can_buy("plate")
	buttons["bag"].disabled = not manager.can_buy("bag")
	buttons["box"].disabled = not manager.can_buy("box")
	buttons["robot"].disabled = not manager.can_buy("robot")
	buttons["robot"].visible = not manager.robot_purchased

	robot_zone.visible = manager.robot_purchased
	robot_zone.set_speed_multiplier(manager.get_robot_speed_multiplier())
	current_goal_label.text = "当前目标：%s" % _get_current_goal_text()
	_refresh_order_panel()
	_refresh_skill_bars()
	_refresh_robot_upgrade_panel()
	_refresh_lottery_panel()
	_position_static_tools()


func _refresh_skill_bars() -> void:
	for item_type in ["plate", "bag", "box"]:
		var row = skill_rows[item_type]
		var is_known: bool = bool(manager.unlocked[item_type]) or item_type == "plate"
		row.visible = is_known
		if not is_known:
			continue

		var label: Label = skill_labels[item_type]
		var bar: ProgressBar = skill_bars[item_type]
		label.text = "%s Lv.%d" % [manager.get_skill_name(item_type), manager.get_skill_level(item_type)]
		bar.max_value = manager.get_skill_required(item_type)
		bar.value = manager.get_skill_exp(item_type)


func _get_current_goal_text() -> String:
	if not manager.unlocked["bag"]:
		return "清洗 5 个盘子，解锁垃圾袋"
	if not manager.unlocked["box"]:
		return "拆解 5 个垃圾袋，解锁纸箱"
	if not manager.unlocked["robot"]:
		return "攒到 500 金币，解锁机器人"
	if manager.robot_purchased:
		if manager.ending_started:
			return "Demo 体验完毕，可以继续自由经营；攒够 1000 金币还能再买彩票"
		return "升级机器人，攒到 1000 金币后在桌面购买彩票"
	return "购买小型机器人，开启自动处理"


func _refresh_order_panel() -> void:
	if order_status_label == null or order_progress_bar == null:
		return

	order_status_label.text = manager.get_order_display_text()
	order_progress_bar.value = manager.get_order_progress_ratio()


func _refresh_robot_upgrade_panel() -> void:
	if robot_upgrade_panel == null:
		return

	robot_upgrade_panel.visible = manager.robot_purchased
	if not manager.robot_purchased:
		return

	var multiplier := manager.get_robot_speed_multiplier()
	var cost := manager.get_robot_upgrade_cost()
	if cost <= 0:
		robot_upgrade_label.text = "机器人 Lv.%d\n速度 %.2fx\n已满级" % [manager.robot_level, multiplier]
		robot_upgrade_button.text = "已满级"
		robot_upgrade_button.disabled = true
	else:
		robot_upgrade_label.text = "机器人 Lv.%d\n速度 %.2fx\n下次升级：%d 金币" % [manager.robot_level, multiplier, cost]
		robot_upgrade_button.text = "升级机器人\n%d 金币" % cost
		robot_upgrade_button.disabled = not manager.can_upgrade_robot()


func _refresh_lottery_panel() -> void:
	if lottery_panel == null:
		return
	lottery_panel.visible = manager.can_buy_lottery()
	if lottery_button != null:
		lottery_button.disabled = not manager.can_buy_lottery()


func _on_buy_lottery() -> void:
	if manager.buy_lottery():
		scratch_ending.start()
		_play_sfx("unlock")
		_set_hint("你买下了一张彩票。刮开看看今天的回收命运。")
		_refresh_state()


func _on_scratch_closed() -> void:
	_refresh_state()
	_set_hint("运气不太好。攒够 1000 金币后，可以再买一张彩票。")


func _save_game() -> void:
	var save_data := {
		"version": 2,
		"manager": manager.get_save_data(),
		"items": _collect_desktop_items(),
		"robot": robot_zone.get_save_data(),
	}

	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_set_hint("保存失败，无法写入存档。")
		return

	file.store_string(JSON.stringify(save_data))
	_set_hint("进度已保存。")


func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_set_hint("还没有保存过进度。")
		return

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		_set_hint("读取失败，无法打开存档。")
		return

	var parsed = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		_set_hint("读取失败，存档格式不正确。")
		return

	var save_data := parsed as Dictionary
	if save_data.has("manager") and save_data["manager"] is Dictionary:
		manager.load_save_data(save_data["manager"])
	if save_data.has("items") and save_data["items"] is Array:
		_restore_desktop_items(save_data["items"])
	var robot_data: Variant = save_data.get("robot", {})
	robot_zone.load_save_data(robot_data if robot_data is Dictionary else {})

	robot_zone.visible = manager.robot_purchased
	robot_zone.set_speed_multiplier(manager.get_robot_speed_multiplier())
	_refresh_state()
	_set_hint("进度已读取。")


func _collect_desktop_items() -> Array:
	var items: Array = []
	for child in desktop.get_children():
		if child is DraggableItem:
			items.append(child.get_save_data())
	return items


func _restore_desktop_items(items: Array) -> void:
	for child in desktop.get_children():
		if child is DraggableItem:
			desktop.remove_child(child)
			child.queue_free()

	for item_data in items:
		if not (item_data is Dictionary):
			continue
		var data := item_data as Dictionary
		var size := _array_to_vector2(data.get("size", [96, 96]), Vector2(96, 96))
		var position_value := _array_to_vector2(data.get("position", [0, 0]), Vector2.ZERO)
		var config := {
			"id": String(data.get("id", "")),
			"name": String(data.get("name", "")),
			"value": int(data.get("value", 0)),
			"asset": String(data.get("asset", "res://assets/generated/can.png")),
			"size": size,
			"kind": String(data.get("kind", "loot")),
			"processable": bool(data.get("processable", false)),
			"sellable": bool(data.get("sellable", false)),
		}
		var item = _spawn_item(config, position_value)
		item.rotation_degrees = float(data.get("rotation_degrees", 0.0))
		if data.has("process_state") and data["process_state"] is Dictionary:
			item.load_process_state(data["process_state"] as Dictionary)


func _array_to_vector2(value, fallback: Vector2) -> Vector2:
	if value is Array and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return fallback


func _unlocked_changed(previous: Dictionary) -> bool:
	for key in manager.unlocked.keys():
		if bool(previous.get(key, false)) != bool(manager.unlocked[key]):
			return true
	return false


func _on_robot_active_changed(active: bool) -> void:
	if audio_manager == null:
		return
	if active:
		audio_manager.start_robot_loop()
	else:
		audio_manager.stop_robot_loop()


func _position_static_tools() -> void:
	if desktop == null or sell_bin == null or robot_zone == null or lottery_panel == null:
		return
	if desktop.size.x <= 0 or desktop.size.y <= 0:
		return

	sell_bin.size = Vector2(180, 110)
	sell_bin.position = Vector2(24, desktop.size.y - sell_bin.size.y - 24)

	lottery_panel.size = Vector2(360, 148)
	lottery_panel.position = Vector2(24, 52)

	robot_zone.size = Vector2(310, 220)
	robot_zone.position = Vector2(desktop.size.x - robot_zone.size.x - 24, desktop.size.y - robot_zone.size.y - 24)
	_keep_static_tools_on_top()


func _keep_static_tools_on_top() -> void:
	if lottery_panel != null:
		desktop.move_child(lottery_panel, desktop.get_child_count() - 1)
	if sell_bin != null:
		desktop.move_child(sell_bin, desktop.get_child_count() - 1)
	if robot_zone != null:
		desktop.move_child(robot_zone, desktop.get_child_count() - 1)


func _random_desktop_position(item_size: Vector2) -> Vector2:
	var width: float = maxf(260.0, desktop.size.x - item_size.x - 320.0)
	var height: float = maxf(160.0, desktop.size.y - item_size.y - 170.0)
	return Vector2(randf_range(90.0, width), randf_range(80.0, height))


func _clamp_desktop_position(item_position: Vector2, item_size: Vector2) -> Vector2:
	return Vector2(
		clamp(item_position.x, 0.0, max(0.0, desktop.size.x - item_size.x)),
		clamp(item_position.y, 0.0, max(0.0, desktop.size.y - item_size.y))
	)


func _build_dialog_overlay() -> void:
	dialog_overlay = Control.new()
	dialog_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialog_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dialog_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.03, 0.24)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog_overlay.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 220)
	margin.add_theme_constant_override("margin_right", 220)
	margin.add_theme_constant_override("margin_top", 0)
	margin.add_theme_constant_override("margin_bottom", 36)
	dialog_overlay.add_child(margin)

	var stack := VBoxContainer.new()
	margin.add_child(stack)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(spacer)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 172)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.05, 0.045, 0.88), Color(0.88, 0.71, 0.42, 0.92), 12, 2))
	stack.add_child(card)

	var card_margin := MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 24)
	card_margin.add_theme_constant_override("margin_right", 24)
	card_margin.add_theme_constant_override("margin_top", 18)
	card_margin.add_theme_constant_override("margin_bottom", 18)
	card.add_child(card_margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	card_margin.add_child(box)

	dialog_text = Label.new()
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialog_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialog_text.add_theme_font_size_override("font_size", 24)
	dialog_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(dialog_text)

	var next_button := _make_button("继续", _advance_dialog)
	next_button.custom_minimum_size = Vector2(0, 48)
	box.add_child(next_button)


func _show_dialog() -> void:
	dialog_index = 0
	dialog_overlay.visible = true
	dialog_text.text = DIALOG_LINES[dialog_index]


func _advance_dialog() -> void:
	dialog_index += 1
	if dialog_index >= DIALOG_LINES.size():
		dialog_overlay.visible = false
		return
	dialog_text.text = DIALOG_LINES[dialog_index]


func _set_hint(text: String) -> void:
	if hint_label != null:
		hint_label.text = text


func _play_sfx(name: String) -> void:
	if audio_manager != null:
		audio_manager.play_sfx(name)


func _make_button(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 56)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_stylebox_override("normal", _make_panel_style(Color(0.15, 0.18, 0.15, 0.92), Color(0.76, 0.60, 0.35, 0.82)))
	button.add_theme_stylebox_override("hover", _make_panel_style(Color(0.20, 0.24, 0.19, 0.96), Color(0.98, 0.80, 0.42, 0.95)))
	button.add_theme_stylebox_override("disabled", _make_panel_style(Color(0.06, 0.07, 0.07, 0.72), Color(0.28, 0.32, 0.28, 0.65)))
	button.pressed.connect(func():
		_play_sfx("ui_click")
		callable.call()
	)
	return button


func _make_stat_label(text: String, width: float) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(width, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 17)
	return label


func _make_progress_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 1
	bar.value = 0
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 14)
	return bar


func _make_panel_style(fill: Color, border: Color, radius: int = 8, border_width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style

class_name RobotDropZone
extends PanelContainer

signal task_finished(item_type: String, spawn_position: Vector2)
signal robot_active_changed(active: bool)

const QUEUE_CAPACITY := 3
const DURATIONS := {
	"bag": 18.0,
	"box": 32.0,
}
const TASK_NAMES := {
	"bag": "垃圾袋",
	"box": "纸箱",
}
const TASK_ASSETS := {
	"bag": "res://assets/generated/trash_bag.png",
	"box": "res://assets/generated/cardboard_box.png",
}

var queue: Array[Dictionary] = []
var current_task: Dictionary = {}
var current_duration := 0.0
var remaining := 0.0
var speed_multiplier := 1.0
var robot_active := false

var status_label: Label
var progress_bar: ProgressBar
var tray_icons: Array[TextureRect] = []
var tray_labels: Array[Label] = []


func _ready() -> void:
	custom_minimum_size = Vector2(280, 190)
	add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.13, 0.14, 0.94), Color(0.58, 0.87, 0.91, 0.95)))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 7)
	margin.add_child(root)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	root.add_child(top_row)

	var icon := TextureRect.new()
	icon.texture = load("res://assets/generated/robot.png")
	icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(62, 72)
	top_row.add_child(icon)

	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 4)
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(info_box)

	var title := Label.new()
	title.text = "小型机器人"
	title.add_theme_font_size_override("font_size", 18)
	info_box.add_child(title)

	status_label = Label.new()
	status_label.text = "状态：待机"
	status_label.add_theme_font_size_override("font_size", 13)
	info_box.add_child(status_label)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0
	progress_bar.max_value = 1
	progress_bar.value = 0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(0, 12)
	progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_child(progress_bar)

	var tray_row := HBoxContainer.new()
	tray_row.add_theme_constant_override("separation", 6)
	root.add_child(tray_row)

	for index in range(QUEUE_CAPACITY):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(78, 76)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.05, 0.05, 0.82), Color(0.58, 0.87, 0.91, 0.55), 7, 2))
		tray_row.add_child(slot)

		var slot_margin := MarginContainer.new()
		slot_margin.add_theme_constant_override("margin_left", 5)
		slot_margin.add_theme_constant_override("margin_right", 5)
		slot_margin.add_theme_constant_override("margin_top", 4)
		slot_margin.add_theme_constant_override("margin_bottom", 4)
		slot.add_child(slot_margin)

		var slot_box := VBoxContainer.new()
		slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
		slot_box.add_theme_constant_override("separation", 2)
		slot_margin.add_child(slot_box)

		var tray_icon := TextureRect.new()
		tray_icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		tray_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tray_icon.custom_minimum_size = Vector2(42, 38)
		slot_box.add_child(tray_icon)
		tray_icons.append(tray_icon)

		var tray_label := Label.new()
		tray_label.text = "空"
		tray_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tray_label.add_theme_font_size_override("font_size", 11)
		slot_box.add_child(tray_label)
		tray_labels.append(tray_label)

	_update_labels()
	set_process(false)


func can_accept_item(item) -> bool:
	return item.item_kind == "work" and item.item_type in ["bag", "box"] and _task_count() < QUEUE_CAPACITY


func is_supported_item(item) -> bool:
	return item.item_kind == "work" and item.item_type in ["bag", "box"]


func overlaps_item(item) -> bool:
	return visible and get_global_rect().intersects(item.get_global_rect())


func make_task_from_item(item) -> Dictionary:
	return {
		"type": item.item_type,
		"name": item.display_name,
		"asset": String(item.data.get("asset", TASK_ASSETS.get(item.item_type, ""))),
	}


func add_task(task: Dictionary) -> bool:
	var item_type := String(task.get("type", ""))
	if not DURATIONS.has(item_type) or _task_count() >= QUEUE_CAPACITY:
		return false

	queue.append(_normalize_task(task))
	if current_task.is_empty():
		_start_next_task()
	_update_labels()
	return true


func set_speed_multiplier(multiplier: float) -> void:
	var old_multiplier := speed_multiplier
	speed_multiplier = maxf(0.2, multiplier)
	if not current_task.is_empty() and old_multiplier > 0.0:
		remaining = remaining * old_multiplier / speed_multiplier
		current_duration = current_duration * old_multiplier / speed_multiplier
	if not current_task.is_empty():
		_update_labels()


func get_progress() -> float:
	if current_task.is_empty() or current_duration <= 0.0:
		return 0.0
	return clampf(1.0 - remaining / current_duration, 0.0, 1.0)


func get_save_data() -> Dictionary:
	return {
		"version": 2,
		"queue": queue.duplicate(true),
		"current_task": current_task.duplicate(true),
		"current_duration": current_duration,
		"remaining": remaining,
		"speed_multiplier": speed_multiplier,
	}


func load_save_data(data: Dictionary) -> void:
	queue.clear()
	for entry in data.get("queue", []):
		var task := _task_from_save_entry(entry)
		if not task.is_empty():
			queue.append(task)

	current_task = _task_from_save_entry(data.get("current_task", data.get("current_task_type", "")))
	remaining = maxf(0.0, float(data.get("remaining", 0.0)))
	speed_multiplier = maxf(0.2, float(data.get("speed_multiplier", speed_multiplier)))
	if current_task.is_empty():
		current_duration = 0.0
	else:
		var default_duration := float(DURATIONS[String(current_task.get("type", ""))]) / speed_multiplier
		current_duration = maxf(remaining, float(data.get("current_duration", default_duration)))

	set_process(not current_task.is_empty())
	_set_robot_active(not current_task.is_empty())
	_update_labels()


func _process(delta: float) -> void:
	if current_task.is_empty():
		set_process(false)
		return

	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		var finished_type := String(current_task.get("type", ""))
		current_task.clear()
		current_duration = 0.0
		task_finished.emit(finished_type, position + Vector2(size.x * 0.45, 18))
		_start_next_task()

	_update_labels()


func _start_next_task() -> void:
	if queue.is_empty():
		set_process(false)
		_set_robot_active(false)
		return

	current_task = queue.pop_front()
	var item_type := String(current_task.get("type", ""))
	current_duration = float(DURATIONS[item_type]) / speed_multiplier
	remaining = current_duration
	set_process(true)
	_set_robot_active(true)


func _task_count() -> int:
	var count := queue.size()
	if not current_task.is_empty():
		count += 1
	return count


func _update_labels() -> void:
	if current_task.is_empty():
		status_label.text = "状态：待机"
	else:
		status_label.text = "%s处理中..." % _task_name(String(current_task.get("type", "")))
	progress_bar.value = get_progress()

	var display_tasks := _get_display_tasks()
	for index in range(QUEUE_CAPACITY):
		if index < display_tasks.size():
			var task: Dictionary = display_tasks[index]
			tray_icons[index].texture = load(String(task.get("asset", "")))
			tray_icons[index].visible = true
			tray_labels[index].text = _task_name(String(task.get("type", "")))
		else:
			tray_icons[index].texture = null
			tray_icons[index].visible = false
			tray_labels[index].text = "空"


func _get_display_tasks() -> Array[Dictionary]:
	var tasks: Array[Dictionary] = []
	if not current_task.is_empty():
		tasks.append(current_task)
	for task in queue:
		tasks.append(task)
	return tasks


func _normalize_task(task: Dictionary) -> Dictionary:
	var item_type := String(task.get("type", ""))
	return {
		"type": item_type,
		"name": String(task.get("name", TASK_NAMES.get(item_type, item_type))),
		"asset": String(task.get("asset", TASK_ASSETS.get(item_type, ""))),
	}


func _task_from_save_entry(entry) -> Dictionary:
	if entry is Dictionary:
		var task := _normalize_task(entry)
		if DURATIONS.has(String(task.get("type", ""))):
			return task
	if entry is String:
		var item_type := String(entry)
		if DURATIONS.has(item_type):
			return _normalize_task({"type": item_type})
	return {}


func _task_name(item_type: String) -> String:
	return String(TASK_NAMES.get(item_type, "未知"))


func _set_robot_active(active: bool) -> void:
	if robot_active == active:
		return

	robot_active = active
	robot_active_changed.emit(robot_active)


func _make_panel_style(fill: Color, border: Color, radius: int = 8, border_width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style

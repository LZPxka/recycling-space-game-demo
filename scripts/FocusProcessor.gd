class_name FocusProcessor
extends Control

signal processing_finished(item_type: String, origin_position: Vector2, source_item)
signal processing_cancelled(item_type: String, source_item)
signal sfx_requested(name: String)

const PLATE_SPOTS := [
	{"pos": Vector2(160, 125), "size": Vector2(115, 64), "need": 170.0},
	{"pos": Vector2(305, 112), "size": Vector2(126, 70), "need": 170.0},
	{"pos": Vector2(225, 210), "size": Vector2(150, 74), "need": 190.0},
	{"pos": Vector2(385, 240), "size": Vector2(118, 70), "need": 170.0},
	{"pos": Vector2(140, 285), "size": Vector2(135, 74), "need": 180.0},
]

const BAG_LINES := [
	{"pos": Vector2(185, 170), "size": Vector2(235, 22), "rot": -12.0, "need": 115.0},
	{"pos": Vector2(185, 285), "size": Vector2(245, 22), "rot": 14.0, "need": 120.0},
]

const BOX_LINES := [
	{"pos": Vector2(126, 120), "size": Vector2(390, 24), "rot": 13.0, "need": 180.0},
	{"pos": Vector2(126, 332), "size": Vector2(390, 24), "rot": -13.0, "need": 180.0},
	{"pos": Vector2(188, 185), "size": Vector2(255, 22), "rot": 90.0, "need": 165.0},
	{"pos": Vector2(315, 185), "size": Vector2(255, 22), "rot": 90.0, "need": 165.0},
]
const SURFACE_PROGRESS_NEEDED := {
	"bag": 240.0,
	"box": 420.0,
}
const SURFACE_SWIPE_GAIN := {
	"bag": 0.085,
	"box": 0.075,
}

var current_type := ""
var current_source
var origin_position := Vector2.ZERO
var work_canvas: Control
var title_label: Label
var instruction_label: Label
var image_rect: TextureRect
var progress_label: Label
var surface_progress_bar: ProgressBar
var close_tip_label: Label
var knife_cursor: Control
var active_nodes: Array = []
var active_progress: Array = []
var active_needs: Array = []
var destruction_marks: Array = []
var surface_mode := false
var surface_progress := 0.0
var surface_needed := 1.0
var finishing := false
var speed_multiplier := 1.0
var last_sfx_msec := 0


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	set_process(true)


func _exit_tree() -> void:
	_set_knife_cursor(false)


func _process(_delta: float) -> void:
	if knife_cursor != null and knife_cursor.visible:
		knife_cursor.global_position = get_global_mouse_position() + Vector2(10, 8)


func start_plate(item) -> void:
	_start("plate", item, "清洗盘子", "按住鼠标擦过带金色描边的污垢。污垢完全变淡后才算洗干净。", "res://assets/generated/plate_dirty.png", PLATE_SPOTS, true)


func start_bag(item) -> void:
	_start("bag", item, "拆开垃圾袋", "按住鼠标在垃圾袋本体上来回划。底部进度满后，物品会掉回桌面。", "res://assets/generated/trash_bag.png", BAG_LINES, false)


func start_box(item) -> void:
	_start("box", item, "打开纸箱", "按住鼠标在纸箱本体上来回划。纸箱更结实，进度满后才会打开。", "res://assets/generated/cardboard_box.png", BOX_LINES, false)


func set_speed_multiplier(multiplier: float) -> void:
	speed_multiplier = maxf(0.2, multiplier)


func _input(event: InputEvent) -> void:
	if not visible or finishing:
		return
	if not (event is InputEventMouseMotion):
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return

	var motion := event as InputEventMouseMotion
	var mouse_pos := get_global_mouse_position()

	if surface_mode:
		if work_canvas.get_global_rect().has_point(mouse_pos):
			var gain := float(SURFACE_SWIPE_GAIN.get(current_type, 0.08))
			surface_progress = min(surface_needed, surface_progress + motion.relative.length() * gain * speed_multiplier)
			_update_surface_feedback()
			_request_process_sfx()
		if _is_complete():
			_finish()
		return

	var touched_mark := false
	for index in range(active_nodes.size()):
		var node := active_nodes[index] as Control
		if node.get_global_rect().has_point(mouse_pos):
			active_progress[index] = min(float(active_needs[index]), float(active_progress[index]) + motion.relative.length() * 0.10 * speed_multiplier)
			_update_mark(index)
			touched_mark = true

	if touched_mark:
		_request_process_sfx()

	if _is_complete():
		_finish()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.025, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 590)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.09, 0.09, 0.98), Color(0.89, 0.73, 0.41, 0.95)))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 30)
	root.add_child(title_label)

	instruction_label = Label.new()
	instruction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction_label.add_theme_font_size_override("font_size", 18)
	root.add_child(instruction_label)

	work_canvas = Control.new()
	work_canvas.custom_minimum_size = Vector2(640, 410)
	work_canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(work_canvas)

	image_rect = TextureRect.new()
	image_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	image_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work_canvas.add_child(image_rect)

	progress_label = Label.new()
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress_label.add_theme_font_size_override("font_size", 18)
	root.add_child(progress_label)

	surface_progress_bar = ProgressBar.new()
	surface_progress_bar.min_value = 0
	surface_progress_bar.max_value = 1
	surface_progress_bar.value = 0
	surface_progress_bar.show_percentage = false
	surface_progress_bar.custom_minimum_size = Vector2(0, 16)
	surface_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(surface_progress_bar)

	close_tip_label = Label.new()
	close_tip_label.text = "提示：这里不是点一下完成，要按住鼠标在痕迹上来回移动。"
	close_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_tip_label.add_theme_font_size_override("font_size", 14)
	root.add_child(close_tip_label)

	var close_button := Button.new()
	close_button.text = "先放一边"
	close_button.custom_minimum_size = Vector2(0, 42)
	close_button.add_theme_font_size_override("font_size", 16)
	close_button.pressed.connect(_cancel)
	root.add_child(close_button)

	_build_knife_cursor()


func _start(item_type: String, item, title: String, instruction: String, asset: String, marks: Array, is_dirt: bool) -> void:
	current_type = item_type
	current_source = item
	origin_position = item.get_center_position()
	finishing = false
	visible = true
	surface_mode = not is_dirt
	surface_progress = 0.0
	surface_needed = float(SURFACE_PROGRESS_NEEDED.get(item_type, 1.0))
	title_label.text = title
	instruction_label.text = instruction
	if close_tip_label != null:
		close_tip_label.text = "提示：划本体区域即可推进进度，不需要对准红色裂痕。" if surface_mode else "提示：污渍有金色描边，按住鼠标擦过每一块污渍。"
	image_rect.texture = load(asset)
	_clear_marks()
	_set_knife_cursor(surface_mode)

	var saved_progress: Array = []
	if item.process_state.has("progress"):
		saved_progress = item.process_state["progress"]

	if surface_mode:
		if saved_progress.size() > 0:
			surface_progress = clampf(float(saved_progress[0]), 0.0, surface_needed)
		_build_surface_feedback(marks)
		_update_surface_feedback()
		return

	for index in range(marks.size()):
		var mark: Dictionary = marks[index]
		var node := Panel.new()
		node.position = mark["pos"]
		node.size = mark["size"]
		node.rotation_degrees = float(mark.get("rot", 0.0))
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_dirt:
			node.add_theme_stylebox_override("panel", _make_panel_style(Color(0.24, 0.13, 0.035, 0.92), Color(1.0, 0.86, 0.34, 0.95), 999, 3))
		else:
			node.add_theme_stylebox_override("panel", _make_panel_style(Color(0.94, 0.34, 0.24, 0.92), Color(1.0, 0.83, 0.42, 0.9), 5))
		work_canvas.add_child(node)
		active_nodes.append(node)
		var saved_value := 0.0
		if index < saved_progress.size():
			saved_value = float(saved_progress[index])
		active_progress.append(saved_value)
		active_needs.append(float(mark["need"]))
		_update_mark(index)

	_update_progress_text()


func _clear_marks() -> void:
	for node in active_nodes:
		if is_instance_valid(node):
			node.queue_free()
	active_nodes.clear()
	active_progress.clear()
	active_needs.clear()
	for node in destruction_marks:
		if is_instance_valid(node):
			node.queue_free()
	destruction_marks.clear()
	if image_rect != null:
		image_rect.modulate = Color.WHITE
	if surface_progress_bar != null:
		surface_progress_bar.value = 0


func _update_mark(index: int) -> void:
	var node := active_nodes[index] as Panel
	var percent: float = clampf(float(active_progress[index]) / float(active_needs[index]), 0.0, 1.0)
	if current_type == "plate":
		node.modulate.a = 1.0 - percent
	else:
		var fill := Color(0.94, 0.34, 0.24, 0.92).lerp(Color(0.48, 0.95, 0.62, 0.75), percent)
		node.add_theme_stylebox_override("panel", _make_panel_style(fill, Color(1.0, 0.83, 0.42, 0.9), 5))
		node.scale.x = 1.0 + percent * 0.12
	_update_progress_text()


func _save_current_progress() -> void:
	if current_source != null and is_instance_valid(current_source):
		if surface_mode:
			current_source.save_process_state([surface_progress], [surface_needed])
		else:
			current_source.save_process_state(active_progress, active_needs)


func _request_process_sfx() -> void:
	var now := Time.get_ticks_msec()
	if now - last_sfx_msec < 130:
		return

	last_sfx_msec = now
	if current_type == "plate":
		sfx_requested.emit("scrub")
	else:
		sfx_requested.emit("cut")


func _update_progress_text() -> void:
	if surface_mode:
		var percent := int(round(clampf(surface_progress / surface_needed, 0.0, 1.0) * 100.0))
		var action := "拆解" if current_type == "bag" else "开封"
		progress_label.text = "%s进度 %d%%" % [action, percent]
		if surface_progress_bar != null:
			surface_progress_bar.value = clampf(surface_progress / surface_needed, 0.0, 1.0)
		return

	var completed := 0
	for index in range(active_progress.size()):
		if float(active_progress[index]) >= float(active_needs[index]):
			completed += 1
	progress_label.text = "完成痕迹 %d / %d" % [completed, active_nodes.size()]
	if surface_progress_bar != null:
		surface_progress_bar.value = float(completed) / maxf(1.0, float(active_nodes.size()))


func _is_complete() -> bool:
	if surface_mode:
		return surface_progress >= surface_needed

	for index in range(active_progress.size()):
		if float(active_progress[index]) < float(active_needs[index]):
			return false
	return true


func _finish() -> void:
	finishing = true
	_set_knife_cursor(false)
	if current_source != null and is_instance_valid(current_source):
		current_source.clear_process_state()
	title_label.text = "处理完成"
	instruction_label.text = "物品会回到桌面。"
	await get_tree().create_timer(0.35).timeout
	visible = false
	_clear_marks()
	processing_finished.emit(current_type, origin_position, current_source)


func _cancel() -> void:
	if not visible or finishing:
		return
	_save_current_progress()
	_set_knife_cursor(false)
	visible = false
	_clear_marks()
	processing_cancelled.emit(current_type, current_source)


func _build_surface_feedback(marks: Array) -> void:
	for index in range(marks.size()):
		var mark: Dictionary = marks[index]
		var node := Panel.new()
		node.position = mark["pos"]
		node.size = mark["size"]
		node.rotation_degrees = float(mark.get("rot", 0.0))
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.modulate.a = 0.0
		node.add_theme_stylebox_override("panel", _make_panel_style(Color(0.96, 0.22, 0.16, 0.92), Color(1.0, 0.84, 0.42, 0.95), 5, 2))
		work_canvas.add_child(node)
		destruction_marks.append(node)


func _update_surface_feedback() -> void:
	var percent := clampf(surface_progress / surface_needed, 0.0, 1.0)
	image_rect.modulate = Color.WHITE.lerp(Color(0.82, 0.82, 0.82, 1.0), percent * 0.35)

	for index in range(destruction_marks.size()):
		var node := destruction_marks[index] as Control
		var local_start := float(index) / maxf(1.0, float(destruction_marks.size()))
		var local_progress := clampf((percent - local_start) * float(destruction_marks.size()), 0.0, 1.0)
		node.modulate.a = 0.0 if local_progress <= 0.0 else 0.18 + local_progress * 0.82
		node.scale.x = 0.55 + local_progress * 0.55

	_update_progress_text()


func _build_knife_cursor() -> void:
	knife_cursor = Control.new()
	knife_cursor.visible = false
	knife_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knife_cursor.z_index = 1000
	knife_cursor.custom_minimum_size = Vector2(48, 48)
	add_child(knife_cursor)

	var blade := ColorRect.new()
	blade.color = Color(0.92, 0.94, 0.90, 0.95)
	blade.position = Vector2(14, 6)
	blade.size = Vector2(30, 7)
	blade.rotation_degrees = 38.0
	blade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knife_cursor.add_child(blade)

	var edge := ColorRect.new()
	edge.color = Color(0.55, 0.72, 0.78, 0.92)
	edge.position = Vector2(15, 12)
	edge.size = Vector2(26, 3)
	edge.rotation_degrees = 38.0
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knife_cursor.add_child(edge)

	var handle := ColorRect.new()
	handle.color = Color(0.20, 0.11, 0.06, 0.98)
	handle.position = Vector2(4, 25)
	handle.size = Vector2(20, 8)
	handle.rotation_degrees = 38.0
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knife_cursor.add_child(handle)


func _set_knife_cursor(enabled: bool) -> void:
	if knife_cursor != null:
		knife_cursor.visible = enabled
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN if enabled else Input.MOUSE_MODE_VISIBLE)


func _make_panel_style(fill: Color, border: Color, radius: int = 8, border_width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style

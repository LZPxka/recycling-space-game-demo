class_name DraggableItem
extends Control

signal item_clicked(item)
signal item_dropped(item)

var item_type := ""
var item_kind := "work"
var display_name := ""
var value := 0
var sellable := false
var processable := false
var data: Dictionary = {}
var process_state: Dictionary = {}

var drag_bounds: Control
var icon: TextureRect
var name_label: Label
var dragging := false
var drag_offset := Vector2.ZERO
var moved_distance := 0.0
var last_global_position := Vector2.ZERO


func setup(config: Dictionary) -> void:
	if icon == null:
		_build()

	data = config.duplicate()
	item_type = String(config.get("id", ""))
	item_kind = String(config.get("kind", "work"))
	display_name = String(config.get("name", item_type))
	value = int(config.get("value", 0))
	sellable = bool(config.get("sellable", false))
	processable = bool(config.get("processable", false))
	size = config.get("size", Vector2(96, 96))
	custom_minimum_size = size
	icon.custom_minimum_size = Vector2(size.x * 0.78, size.y * 0.62)
	icon.texture = load(String(config.get("asset", "")))
	name_label.text = display_name
	name_label.add_theme_font_size_override("font_size", 15 if size.x >= 120.0 else 13)
	tooltip_text = _make_tooltip()


func save_process_state(progress: Array, needs: Array) -> void:
	process_state = {
		"progress": progress.duplicate(),
		"needs": needs.duplicate(),
	}


func clear_process_state() -> void:
	process_state.clear()


func get_save_data() -> Dictionary:
	return {
		"id": item_type,
		"kind": item_kind,
		"name": display_name,
		"value": value,
		"sellable": sellable,
		"processable": processable,
		"asset": String(data.get("asset", "")),
		"size": [size.x, size.y],
		"position": [position.x, position.y],
		"rotation_degrees": rotation_degrees,
		"process_state": process_state.duplicate(true),
	}


func load_process_state(saved_state: Dictionary) -> void:
	process_state = saved_state.duplicate(true)


func set_drag_bounds(bounds: Control) -> void:
	drag_bounds = bounds


func _ready() -> void:
	_build()


func _process(_delta: float) -> void:
	if not dragging:
		set_process(false)
		return

	var target := get_global_mouse_position() - drag_offset
	target = _clamp_global_position(target)
	moved_distance += target.distance_to(last_global_position)
	global_position = target
	last_global_position = target


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			moved_distance = 0.0
			drag_offset = get_global_mouse_position() - global_position
			last_global_position = global_position
			z_index = 50
			set_process(true)
			accept_event()
		else:
			if dragging:
				dragging = false
				set_process(false)
				z_index = 0
				if moved_distance < 10.0:
					item_clicked.emit(self)
				else:
					item_dropped.emit(self)
				accept_event()


func get_center_position() -> Vector2:
	return position + size * 0.5


func _build() -> void:
	if icon != null:
		return

	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(96, 96)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.95, 0.91, 0.80, 0.18), Color(0.95, 0.82, 0.45, 0.55)))
	add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)

	icon = TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(82, 68)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)

	name_label = Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)


func _clamp_global_position(target: Vector2) -> Vector2:
	if drag_bounds == null:
		return target

	var rect := drag_bounds.get_global_rect()
	target.x = clamp(target.x, rect.position.x, rect.position.x + rect.size.x - size.x)
	target.y = clamp(target.y, rect.position.y, rect.position.y + rect.size.y - size.y)
	return target


func _make_tooltip() -> String:
	if sellable:
		return "%s，价值 %d 金币。拖进售卖箱出售。" % [display_name, value]
	if processable:
		return "%s。单击进入放大处理。" % display_name
	return display_name


func _make_panel_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	return style

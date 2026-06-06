class_name ScratchEnding
extends Control

signal closed
signal sfx_requested(name: String)

const TICKET_TEXTURE := "res://assets/generated/scratch_ticket.png"
const SKULL_TEXTURE := "res://assets/generated/skull.png"
const REAPER_TEXTURE := "res://assets/generated/grim_reaper.png"
const SCRATCH_SLOTS := [
	Rect2(Vector2(100.125, 135.0), Vector2(108.0, 92.25)),
	Rect2(Vector2(232.875, 135.0), Vector2(108.0, 92.25)),
	Rect2(Vector2(365.625, 135.0), Vector2(108.0, 92.25)),
]

var scratch_panels: Array[Panel] = []
var scratch_progress: Array[float] = []
var ticket_area: Control
var final_panel: PanelContainer
var close_button: Button
var last_scratch_sfx_msec := 0


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func start() -> void:
	visible = true
	ticket_area.visible = true
	last_scratch_sfx_msec = 0
	for index in range(scratch_progress.size()):
		scratch_progress[index] = 0.0
		_update_scratch(index)
	final_panel.visible = false
	close_button.visible = false


func _input(event: InputEvent) -> void:
	if not visible or final_panel.visible:
		return
	if not (event is InputEventMouseMotion):
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return

	var motion := event as InputEventMouseMotion
	var mouse_pos := get_global_mouse_position()
	for index in range(scratch_panels.size()):
		var panel := scratch_panels[index]
		if panel.get_global_rect().has_point(mouse_pos):
			scratch_progress[index] = minf(1.0, scratch_progress[index] + motion.relative.length() * 0.012)
			_update_scratch(index)
			_request_scratch_sfx()

	if _is_complete():
		_show_final()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.018, 0.018, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(860, 640)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.045, 0.05, 0.048, 0.96), Color(0.86, 0.68, 0.34, 0.96), 14, 2))
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	card.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	var title := Label.new()
	title.text = "命运彩票"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	root.add_child(title)

	var tip := Label.new()
	tip.text = "按住鼠标刮开三个区域。"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 17)
	tip.modulate = Color(0.93, 0.90, 0.78, 0.86)
	root.add_child(tip)

	ticket_area = Control.new()
	ticket_area.custom_minimum_size = Vector2(576, 360)
	ticket_area.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(ticket_area)

	var ticket := TextureRect.new()
	ticket.texture = load(TICKET_TEXTURE)
	ticket.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ticket.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ticket.set_anchors_preset(Control.PRESET_FULL_RECT)
	ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticket_area.add_child(ticket)

	for index in range(SCRATCH_SLOTS.size()):
		var slot_rect: Rect2 = SCRATCH_SLOTS[index] as Rect2
		var slot := Control.new()
		slot.position = slot_rect.position
		slot.size = slot_rect.size
		slot.clip_contents = true
		ticket_area.add_child(slot)

		var skull := TextureRect.new()
		skull.texture = load(SKULL_TEXTURE)
		skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		skull.position = Vector2((slot.size.x - 64.0) * 0.5, (slot.size.y - 64.0) * 0.5)
		skull.size = Vector2(64, 64)
		skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(skull)

		var cover := Panel.new()
		cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.add_theme_stylebox_override("panel", _make_panel_style(Color(0.58, 0.58, 0.55, 0.98), Color(0.93, 0.93, 0.84, 0.9), 12, 2))
		slot.add_child(cover)
		scratch_panels.append(cover)
		scratch_progress.append(0.0)

	final_panel = PanelContainer.new()
	final_panel.visible = false
	final_panel.custom_minimum_size = Vector2(0, 132)
	final_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.09, 0.09, 0.92), Color(0.58, 0.88, 0.86, 0.92), 12, 2))
	root.add_child(final_panel)

	var final_margin := MarginContainer.new()
	final_margin.add_theme_constant_override("margin_left", 18)
	final_margin.add_theme_constant_override("margin_right", 18)
	final_margin.add_theme_constant_override("margin_top", 14)
	final_margin.add_theme_constant_override("margin_bottom", 14)
	final_panel.add_child(final_margin)

	var final_row := HBoxContainer.new()
	final_row.add_theme_constant_override("separation", 18)
	final_margin.add_child(final_row)

	var reaper := TextureRect.new()
	reaper.texture = load(REAPER_TEXTURE)
	reaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	reaper.custom_minimum_size = Vector2(76, 92)
	final_row.add_child(reaper)

	var message := Label.new()
	message.text = "三枚骷髅。你运气不太好，等攒够 1000 金币再买一张吧。\n\n死神：Demo 体验完毕。可以点击回到桌面继续游玩，但后期内容还没有更新。"
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message.add_theme_font_size_override("font_size", 18)
	final_row.add_child(message)

	close_button = Button.new()
	close_button.text = "回到桌面继续游玩"
	close_button.visible = false
	close_button.custom_minimum_size = Vector2(0, 46)
	close_button.add_theme_font_size_override("font_size", 17)
	close_button.pressed.connect(_close)
	root.add_child(close_button)


func _update_scratch(index: int) -> void:
	var panel := scratch_panels[index]
	panel.modulate.a = 1.0 - scratch_progress[index]
	if scratch_progress[index] >= 1.0:
		panel.visible = false
	else:
		panel.visible = true


func _is_complete() -> bool:
	for progress in scratch_progress:
		if float(progress) < 1.0:
			return false
	return true


func _show_final() -> void:
	ticket_area.visible = false
	final_panel.visible = true
	close_button.visible = true
	sfx_requested.emit("ending")


func _close() -> void:
	sfx_requested.emit("ui_click")
	visible = false
	closed.emit()


func _request_scratch_sfx() -> void:
	var now := Time.get_ticks_msec()
	if now - last_scratch_sfx_msec < 120:
		return

	last_scratch_sfx_msec = now
	sfx_requested.emit("scratch")


func _make_panel_style(fill: Color, border: Color, radius: int = 8, border_width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style

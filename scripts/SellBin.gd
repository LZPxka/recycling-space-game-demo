class_name SellBin
extends PanelContainer


func _ready() -> void:
	custom_minimum_size = Vector2(180, 110)
	add_theme_stylebox_override("panel", _make_panel_style(Color(0.19, 0.13, 0.08, 0.92), Color(0.96, 0.74, 0.36, 0.95)))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(box)

	var icon := TextureRect.new()
	icon.texture = load("res://assets/generated/sell_bin.png")
	icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(96, 48)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)

	var title := Label.new()
	title.text = "售卖箱"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)

	var tip := Label.new()
	tip.text = "把回收物拖进来"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 13)
	box.add_child(tip)


func can_accept(item) -> bool:
	return item.item_kind == "loot" and item.sellable and item.value > 0


func overlaps_item(item) -> bool:
	return get_global_rect().intersects(item.get_global_rect())


func _make_panel_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	return style

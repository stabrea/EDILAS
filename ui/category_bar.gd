extends ScrollContainer
## Optional inventory categories. Filtering remains the parent's responsibility.
signal selected(value: String)
var value := ""
var buttons: Array[Button] = []
var _row: HBoxContainer

func setup(filters: Array, initial: String, font_scale: float, compact_pixel_ratio: float) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	buttons.clear()
	var choices: Array[String] = []
	for entry: Variant in filters:
		if entry is String and not entry.is_empty() and entry not in choices:
			choices.append(entry)
	value = initial if initial in choices else (choices[0] if not choices.is_empty() else "")
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation",8)
	add_child(_row)
	var px := maxf(1.0,compact_pixel_ratio)
	custom_minimum_size.y = 48.0 * px
	for choice: String in choices:
		var b := Button.new()
		b.name = "Category" + str(buttons.size()+1)
		b.text = choice
		b.accessibility_name = choice + " category"
		b.tooltip_text = "Show " + choice.to_lower() + " items"
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(48.0 * px,48.0 * px)
		b.add_theme_font_size_override("font_size",maxi(roundi(16.0 * font_scale),roundi(11.0 * compact_pixel_ratio)))
		for style_name: String in ["normal","hover","pressed","focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("#385054") if style_name == "pressed" else Color("#1a343ac9")
			style.border_color = Color("#f0c77e") if style_name != "normal" else Color("#64736a")
			style.set_border_width_all(2 if style_name == "focus" else 1)
			style.set_content_margin_all(10)
			b.add_theme_stylebox_override(style_name,style)
		for color_name: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			b.add_theme_color_override(color_name,Color("#fff0cf"))
		b.toggle_mode = true
		b.button_pressed = choice == value
		b.pressed.connect(_choose.bind(choice))
		_row.add_child(b)
		buttons.append(b)
	_update_descriptions()

func _choose(choice: String) -> void:
	if choice == value:
		_update_buttons()
		return
	value = choice
	_update_buttons()
	selected.emit(choice)

func _update_buttons() -> void:
	for b: Button in buttons:
		b.set_pressed_no_signal(b.text == value)
	_update_descriptions()

func _update_descriptions() -> void:
	for b: Button in buttons:
		b.accessibility_description = "Selected category" if b.text == value else "Show " + b.text.to_lower() + " items"

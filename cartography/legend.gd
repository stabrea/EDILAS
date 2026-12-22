extends Button
## The key doubles as direct filter selection. Glyphs match the survey markers.
const Ink = preload("res://cartography/ink.gd")
const Chart = preload("res://cartography/chart.gd")

var sample := ""
var current := false

func setup(kind: String, title: String, font_px: int, active: bool) -> void:
	sample = kind
	current = active
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 44
	text = title
	add_theme_font_size_override("font_size", font_px)
	add_theme_color_override("font_color", Ink.color(sample))
	for variant: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("112431") if variant == "normal" else Color("234151")
		style.border_color = Chart.GOLD if current or variant != "normal" else Color("284759")
		style.set_border_width_all(1)
		style.content_margin_left = 41
		style.content_margin_right = 6
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		add_theme_stylebox_override(variant, style)

func _draw() -> void:
	Ink.marker(self, Vector2(21, size.y / 2.0), sample, 12, false, false, false, false)

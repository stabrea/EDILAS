extends PanelContainer
## One settings surface for the title and the paused game. Only the active
## section participates in focus navigation. Each tab owns its contents.
signal chosen(id: String)
signal change_tab(name: String)
signal volume(bus: String, value: float)
signal back_requested

const DISPLAY = preload("res://fonts/Cinzel.ttf")
const Bindings = preload("res://ui/control_bindings.gd")
const Update = preload("res://ui/update_panel.gd")
const GOLD := Color("#ffda90")
const PAPER := Color("#fff1d5")
const MIST := Color("#c1d2d2")
const INK := Color("#091924fa")
const DIVIDER := Color("#384548")
const GROUPS := ["Display","Audio","Play","Controls","Update"]

var rows: Array[Button] = []
var tabs: Array[Button] = []
var active_tab: Button
var back: Button
var scroll: ScrollContainer
var content: VBoxContainer
var note: Label
var _scale := 1.0
var _side := 48.0
var _playing := false
var _stacked := false
var _group := ""
var _bounds := Rect2()

static func _style(fill: Color, edge: Color = Color.TRANSPARENT, radius: int = 4) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_content_margin_all(0)
	box.set_corner_radius_all(radius)
	if edge.a:
		box.set_border_width_all(1)
		box.border_color = edge
	return box

func _label(text: String, points: int, tint: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",roundi(points*_scale))
	l.add_theme_color_override("font_color",tint)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _button(text: String, pts: int, active: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_filter = MOUSE_FILTER_PASS
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(_side,_side)
	b.add_theme_font_size_override("font_size",roundi(pts*_scale))
	b.add_theme_stylebox_override("normal",_style(Color("#eaca8a") if active else Color.TRANSPARENT))
	b.add_theme_stylebox_override("hover",_style(Color("#ffdfa1") if active else Color("#203b43")))
	b.add_theme_stylebox_override("pressed",_style(Color("#e0ba73") if active else Color("#355055")))
	b.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,GOLD))
	for key: String in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(key,INK if active else (PAPER if key=="font_color" else GOLD))
	return b

func place(bounds: Rect2) -> void:
	_bounds = bounds
	var pad := minf(56.0, bounds.size.x * 0.047)
	if bounds.size.x < 740 or _scale >= 2.5:
		pad = 12.0
	var width := minf(bounds.size.x-2.0*pad, 466.0*_scale)
	# Keep tabs in the same place as the player moves between short and long lists.
	var y := minf(80.0,bounds.size.y * (0.035 if _scale>1.2 or _side>48 else 0.11))
	var available := bounds.size.y-2.0*y
	var overhead := 44.0 + 2.0 * _side
	if is_instance_valid(note) and note.visible:
		overhead += 8.0+note.get_combined_minimum_size().y
	# Large type can make the heading taller than a standard touch target.
	# Account for the actual chrome before allowing the list to scroll.
	if is_instance_valid(content):
		overhead = maxf(overhead,get_combined_minimum_size().y+5.0)
	var list_height := content.get_combined_minimum_size().y if is_instance_valid(content) else available
	var height := minf(available, overhead+list_height)
	position = (bounds.position + Vector2((bounds.size.x-width)*.5 if _playing else pad, y)).round()
	size = Vector2(width,height).floor()

func build(data: Dictionary, group: String, factor: float, target: float, bounds: Rect2) -> void:
	_group = group if group in GROUPS else "Display"
	_playing = data.get("in_game",false)
	_scale = factor
	_side = target
	place(bounds)
	_stacked = size.x < 440.0*_scale or size.x < _side*6.7
	var edge := _style(INK,Color("#b78c51"),7)
	edge.shadow_size = 12
	edge.shadow_color = Color("#00000048")
	for side: Side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		edge.set_content_margin(side,22.0 if side in [SIDE_LEFT,SIDE_RIGHT] else 12.0)
	add_theme_stylebox_override("panel",edge)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	add_child(body)
	var top := HBoxContainer.new()
	body.add_child(top)
	var title := _label("Settings",26,GOLD)
	title.add_theme_font_override("font",DISPLAY)
	title.add_theme_font_size_override("font_size",roundi(26*minf(_scale,1.6)))
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	back = _button("Back",16)
	back.name = "Back"
	back.size_flags_horizontal = SIZE_SHRINK_END
	back.custom_minimum_size.x = maxf(_side,65*_scale)
	back.add_theme_color_override("font_color",GOLD)
	back.pressed.connect(back_requested.emit)
	top.add_child(back)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",4)
	body.add_child(bar)
	for category: String in GROUPS:
		var tab := _button(category,15,category==_group)
		tab.name = category
		tab.accessibility_name = category + " settings"
		tab.set_meta("id",{"Controls":"page:keys","Update":"page:updates"}.get(category,"settings_tab:"+category))
		if category == "Update" and data.get("update_available",false):
			tab.accessibility_description = "Update available"
			tab.draw.connect(_available.bind(tab))
		tab.pressed.connect(change_tab.emit.bind(category))
		tabs.append(tab)
		bar.add_child(tab)
		if category==_group:
			active_tab = tab
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation",0)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(content)
	match _group:
		"Controls":
			Bindings.build(self,data)
		"Update":
			Update.build(self,data)
		_:
			for row: Dictionary in data.rows:
				if section(row.id)==_group:
					_add_row(row)
	note = _label("",15,MIST)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.max_lines_visible = 2
	note.hide()
	body.add_child(note)
	content.minimum_size_changed.connect(_fit_panel)
	note.minimum_size_changed.connect(_fit_panel)
	_fit_panel.call_deferred()
	_wire_navigation()

func _available(tab: Button) -> void:
	tab.draw_circle(Vector2(tab.size.x-7,7),3.0,INK if tab==active_tab else GOLD)

func _wire_navigation() -> void:
	var actions: Array[Button] = []
	for row: Button in rows:
		if not row.disabled:
			actions.append(row)
		else:
			row.focus_mode = FOCUS_NONE
	for i: int in tabs.size():
		var tab := tabs[i]
		tab.focus_neighbor_top = tab.get_path_to(back)
		tab.focus_neighbor_left = tab.get_path_to(tabs[posmod(i-1,tabs.size())])
		tab.focus_neighbor_right = tab.get_path_to(tabs[(i+1)%tabs.size()])
		tab.focus_neighbor_bottom = tab.get_path_to(actions[0] if actions else back)
	for i: int in actions.size():
		var row := actions[i]
		row.focus_neighbor_top = row.get_path_to(active_tab if i==0 else actions[i-1])
		row.focus_neighbor_bottom = row.get_path_to(back if i==actions.size()-1 else actions[i+1])
		# Arrow keys navigate the movement cluster spatially.
		if row.has_meta("movement"):
			row.focus_neighbor_top = row.get_path_to(active_tab)
			for next: Button in actions:
				if not next.has_meta("movement"):
					row.focus_neighbor_bottom = row.get_path_to(next)
					break
	back.focus_neighbor_top = back.get_path_to(actions.back() if actions else active_tab)
	back.focus_neighbor_bottom = back.get_path_to(active_tab)

func _fit_panel() -> void:
	if is_inside_tree():
		place(_bounds)

static func section(id: String) -> String:
	if id.begins_with("sound:"):
		return "Audio"
	return "Display" if id in ["font","dungeon_view","motion","contrast"] else "Play"

func _add_row(entry: Dictionary) -> void:
	var id: String = entry.id
	var kind: String = entry.get("kind","")
	var b := _button("",17)
	b.set_meta("id",id)
	b.name = "Setting%d" % rows.size()
	b.accessibility_name = entry.label
	b.accessibility_description = entry.get("detail","")
	var line := ColorRect.new()
	line.color = DIVIDER
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = 1
	content.add_child(line)
	content.add_child(b)
	rows.append(b)
	var stack := (_stacked and kind in ["choice","slider"])
	var layout: BoxContainer = VBoxContainer.new() if stack else HBoxContainer.new()
	b.add_child(layout)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layout.offset_left = 10
	layout.offset_right = -10
	layout.offset_top = 4
	layout.offset_bottom = -4
	layout.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation",4 if stack else 9)
	var label := _label(entry.label,17,PAPER)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	layout.add_child(label)
	match kind:
		"choice":
			var segments := HBoxContainer.new()
			layout.add_child(segments)
			segments.add_theme_constant_override("separation",3)
			segments.mouse_filter = MOUSE_FILTER_IGNORE
			var count: int = entry.options.size()
			segments.custom_minimum_size.x = maxf(244*_scale,_side*count+3*(count-1))
			b.set_meta("option_count",count)
			b.set_meta("option_index",int(entry.value))
			b.accessibility_description = str(entry.options[entry.value])+". "+b.accessibility_description
			for i: int in count:
				var pick := _button(str(entry.options[i]),15,i==entry.value)
				pick.focus_mode = FOCUS_NONE
				pick.accessibility_name = str(entry.label)+" "+pick.text
				pick.size_flags_vertical = SIZE_SHRINK_CENTER
				pick.mouse_filter = MOUSE_FILTER_STOP
				pick.pressed.connect(chosen.emit.bind(id+":"+str(i)))
				segments.add_child(pick)
		"toggle":
			b.toggle_mode = true
			b.set_pressed_no_signal(entry.value)
			b.add_theme_stylebox_override("pressed",_style(Color.TRANSPARENT))
			b.add_theme_stylebox_override("hover_pressed",_style(Color("#203b43")))
			layout.add_child(_label("On" if entry.value else "Off",15,GOLD if entry.value else MIST))
			var track := Panel.new()
			track.size_flags_vertical = SIZE_SHRINK_CENTER
			track.custom_minimum_size = Vector2(44,24)*_scale
			track.mouse_filter = MOUSE_FILTER_IGNORE
			track.add_theme_stylebox_override("panel",_style(GOLD if entry.value else Color("#304451"),Color.TRANSPARENT,roundi(12*_scale)))
			layout.add_child(track)
			var knob := Panel.new()
			knob.mouse_filter = MOUSE_FILTER_IGNORE
			knob.size = Vector2(18,18)*_scale
			knob.position = Vector2(23 if entry.value else 3,3)*_scale
			knob.add_theme_stylebox_override("panel",_style(INK if entry.value else MIST,Color.TRANSPARENT,roundi(9*_scale)))
			track.add_child(knob)
		"slider":
			_slider(layout,b,entry)
		_:
			layout.add_child(_label("›",25,GOLD))
	if kind != "slider":
		b.pressed.connect(chosen.emit.bind(id))
	layout.minimum_size_changed.connect(_fit.bind(layout,b))
	_fit(layout,b)
	if id == "assist":
		var help := _label(entry.detail,15,MIST)
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var indent := MarginContainer.new()
		indent.add_theme_constant_override("margin_left",10)
		indent.add_theme_constant_override("margin_bottom",8)
		content.add_child(indent)
		indent.add_child(help)

func _fit(layout: Control, b: Button) -> void:
	b.custom_minimum_size.y = maxf(maxf(56.0*_scale, _side+6.0), layout.get_combined_minimum_size().y+8.0)

func _slider(layout: BoxContainer, b: Button, entry: Dictionary) -> void:
	var slider := HSlider.new()
	slider.name = "VolumeSlider"
	slider.value = entry.value
	slider.step = 1
	slider.min_value = 0
	slider.max_value = 100
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(170*_scale,maxf(_side,48*_scale))
	slider.focus_mode = FOCUS_NONE
	slider.mouse_filter = MOUSE_FILTER_STOP
	slider.accessibility_name = str(entry.label)+" volume"
	for part: String in ["slider","grabber_area","grabber_area_highlight"]:
		var track := _style(Color("#3c5259") if part=="slider" else GOLD)
		track.set_content_margin_all(3)
		slider.add_theme_stylebox_override(part,track)
	layout.add_child(slider)
	var amount := _label("%d%%" % slider.value,16,MIST)
	amount.custom_minimum_size.x = 55*_scale
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(amount)
	b.set_meta("slider",slider)
	b.accessibility_description = "Volume %d percent. Use left and right to adjust." % roundi(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
		amount.text = "%d%%" % roundi(value)
		b.accessibility_description = "Volume %d percent. Use left and right to adjust." % roundi(value)
		volume.emit(str(entry.id).trim_prefix("sound:"),value/100.0)
	)

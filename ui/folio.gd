extends Control
## One focus scope per open page. Visible rows are real buttons in one scroll view.
const HearthDialogue=preload("res://ui/hearth_dialogue.gd")
const HearthPause=preload("res://ui/hearth_pause.gd")
const Vignette = preload("res://story/vignette.gd")
const Touch = preload("res://ui/touch.gd")
const CategoryBar = preload("res://ui/category_bar.gd")
const PackPanel = preload("res://ui/pack_panel.gd")
const RecordPicker = preload("res://title/record_picker.gd")
const SettingsPanel = preload("res://ui/settings_panel.gd")
const SETTINGS_ROUTES := ["root:settings","root:keys","root:keys_keyboard","root:updates"]
var _settings_group := "Display"
const TITLE_SHEETS := ["root:load","root:new","root:credits"]
var reduced := false
var touch_mode := false
var gamepad_mode := false
const DISPLAY = preload("res://fonts/Cinzel.ttf")
const GOLD := Color("#f0c77e")
const PEARL := Color("#fff0cf")
const SAGE := Color("#a3cfc0")
const SILVER := Color("#c3d1cf")
const INK := Color("#0e1d24")
const EDGE := Color("#846f4b")
const SEA := Color("#122b32")
signal selected(id: String)
signal volume_changed(bus: String, value: float)
signal dismissed
var font_scale := 1.0
var compact := false
var _compact_pixel_ratio := 0.0
var scroll: ScrollContainer
var rows: Array[Button] = []
var content: Control
var footer: Label
var book: PanelContainer
var _last := ""
var _focus_id := ""
var _serial := 0
var _reading := false
var _default_hint := ""
var _art: RefCounted
var _faces: RefCounted
var _source_data: Dictionary = {}
var _source_factor := 1.0
var _source_receipt := ""
var _category_filter := "All"
var _category_focus := false

static func box(fill: Color, line: Color, width: int = 1, inset: int = 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = line
	b.set_border_width_all(width)
	b.set_content_margin_all(inset)
	b.set_corner_radius_all(7)
	b.anti_aliasing = true
	return b

static func ink(value: String, pixels: int, color: Color, ornamental: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",pixels)
	if ornamental:
		l.add_theme_font_override("font",DISPLAY)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l

static func framed(c: Control, fill: Color = INK) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := box(fill,EDGE,1,0)
	style.shadow_color = Color(0.005,0.008,0.012,0.48)
	style.shadow_size = 9
	panel.add_theme_stylebox_override("panel",style)
	c.add_child(panel)
	return panel

static func button(label: String, pixels: int, minimal: bool = false) -> Button:
	var b := Button.new()
	b.text = label
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",pixels)
	b.add_theme_stylebox_override("normal",box(Color("#0a171b83") if minimal else Color("#193840e8"),Color("#667e75"),1,10))
	b.add_theme_stylebox_override("hover",box(Color("#264044"),GOLD,1,10))
	b.add_theme_stylebox_override("pressed",box(Color("#594930"),PEARL,2,10))
	b.add_theme_stylebox_override("focus",box(Color(0,0,0,0),GOLD,2))
	for key: String in ["font_focus_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(key,PEARL)
	b.add_theme_color_override("font_color",SILVER)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.custom_minimum_size.y = 43
	return b

func _hint(reading: bool) -> String:
	if touch_mode and _station():return ""
	if _last=="root:pause" and is_instance_valid(book) and book.has_method("place_hearth"):return ""
	if _last in SETTINGS_ROUTES or _last in TITLE_SHEETS or (_last=="craft:bag" and _source_data.has("pack")):
		return ""
	if touch_mode:
		return "Swipe to read  •  Tap a choice  •  Back to return  •  Paused" if reading else "Tap a choice  •  Swipe to scroll  •  Back to return  •  Paused"
	if gamepad_mode:
		return "A  Read on  •  LB/RB  Scroll  •  B  Back  •  Paused" if reading else "D-pad  Choose  •  A  Select  •  LB/RB  Scroll  •  B  Back  •  Paused"
	return "Enter    Read on      Page Down    Scroll      Esc    Back" if reading else "Up / Down    Choose       Enter    Select       Esc    Back     •     Paused"

func set_touch_mode(value: bool) -> void:
	var old_hint := _default_hint
	var old_reading := _hint(true)
	touch_mode = value
	if is_instance_valid(book) and book is PackPanel:
		book.set_shortcuts(not touch_mode and not gamepad_mode)
	_default_hint = _hint(false)
	if is_instance_valid(footer) and footer.text in [old_hint,old_reading]:
		footer.text = _hint(_reading)

func set_gamepad_mode(value: bool) -> void:
	var old_hint := _default_hint
	var old_reading := _hint(true)
	gamepad_mode = value
	if is_instance_valid(book) and book is PackPanel:
		book.set_shortcuts(not touch_mode and not gamepad_mode)
	_default_hint = _hint(false)
	if is_instance_valid(footer) and footer.text in [old_hint,old_reading]:
		footer.text = _hint(_reading)

func setup(art: RefCounted, faces: RefCounted) -> void:
	_art = art
	_faces = faces
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func _station()->bool:
	return _last in ["root:rest","water:well","water:wash","puzzle:shrine"] and (_source_data.get("beside_world",false) or _source_data.get("bank_view",false))

func _resize() -> void:
	if not is_instance_valid(book):
		return
	if book.has_method("place_hearth"):
		book.place_hearth()
		return
	if book is HearthDialogue:
		book.place(_settings_bounds())
		return
	if book is SettingsPanel or book is PackPanel:
		book.place(_settings_bounds())
		return
	if _last in TITLE_SHEETS:
		_place_title_sheet()
		return
	var width := minf(size.x-64, 800.0 + 260.0 * (font_scale-1.0))
	var pad := 32.0 if font_scale > 1.1 else 54.0
	if _last == "eco:fish" or _source_data.get("bank_view",false) or _source_data.get("beside_world",false):
		if size.x >= size.y:
			width = minf(width,size.x*0.54)
			book.position = Vector2(size.x-width-8,8)
			book.size = Vector2(width,size.y-16)
		else:
			book.position = Vector2(8,size.y*0.40)
			book.size = Vector2(size.x-16,size.y*0.60-8)
		return
	book.position = Vector2(floorf((size.x-width)/2.0), pad)
	book.size = Vector2(width, size.y - pad*2.0)

func _place_title_sheet() -> void:
	if not is_instance_valid(book) or not book.is_inside_tree() or _last not in TITLE_SHEETS:
		return
	var safe := _settings_bounds()
	var gap := minf(56.0,safe.size.x*0.047)
	var base_width := 466.0 if _last == "root:credits" else 520.0
	var width := minf(base_width*font_scale,safe.size.x-gap*2.0)
	var height := safe.size.y*0.90
	if is_instance_valid(content) and content.is_inside_tree():
		height = minf(height,book.get_combined_minimum_size().y+content.get_combined_minimum_size().y+6.0)
	book.position = (safe.position+Vector2(gap,(safe.size.y-height)*0.5)).round()
	book.size = Vector2(width,height).floor()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_resize()
		_update_compact_on_resize.call_deferred()

func _update_compact_on_resize() -> void:
	if not visible or not is_instance_valid(book) or _source_data.is_empty():
		return
	if not is_equal_approx(_compact_ratio(),_compact_pixel_ratio):
		open_panel(_last,_source_data,_source_factor,_source_receipt,_focus_id)

func _clear() -> void:
	_serial += 1
	_reading = false
	rows.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _wrap(text: String, pts: int, tint: Color, display: bool = false) -> Label:
	var l := ink(text,roundi(pts*font_scale),tint,display)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l

func _line(parent: Control, color: Color = EDGE) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = color
	line.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(line)

func _texture(texture: Texture2D, width: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(width,width)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	return icon

func _compact_ratio() -> float:
	if not Touch.compact_window():
		return 0.0
	var window := Vector2(DisplayServer.window_get_size())
	return size.x / maxf(window.x,1.0)

func _effective_scale(requested: float, pixel_ratio: float) -> float:
	# The smallest reading font is 15 units. Preserve larger user choices.
	return maxf(requested,11.0*pixel_ratio/15.0*maxf(1.0,requested/1.5)) if pixel_ratio > 0.0 else requested

func open_panel(route: String, data: Dictionary, factor: float, receipt: String = "", focus: String = "") -> void:
	var same := _last == route and visible
	if data.get("settings",false):
		var group := str(data.get("section","Display"))
		same = same and _settings_group == group
		_settings_group = group
	if not same:
		_category_filter = "All"
		_category_focus = false
	var old_scroll := scroll.scroll_vertical if same and is_instance_valid(scroll) else 0
	var chosen := _focus_id if same and focus == "" else focus
	_last = route
	_source_data = data.duplicate(true)
	_source_factor = factor
	_source_receipt = receipt
	_compact_pixel_ratio = _compact_ratio()
	compact = _compact_pixel_ratio > 0.0
	font_scale = _effective_scale(factor,_compact_pixel_ratio)
	_clear()
	show()
	if touch_mode and route=="root:pause":
		_focus_id = chosen
		HearthPause.build(self,data)
		return
	if touch_mode and HearthDialogue.accepts(route,data):
		HearthDialogue.build(self,data)
		return
	var sheet := route in TITLE_SHEETS
	var shade := ColorRect.new()
	shade.color = Color("#020c1218") if sheet or route == "eco:fish" or data.get("bank_view",false) or data.get("beside_world",false) or (data.get("settings",false) and not data.get("in_game",false)) else Color("#020c128c")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if route=="craft:bag" and data.has("pack"):
		_open_pack(data,receipt,chosen,old_scroll,same)
		return
	if route in SETTINGS_ROUTES and data.get("settings",false):
		_open_settings(data,receipt,chosen,old_scroll,same)
		return
	if touch_mode and _station():
		var veil:=TextureRect.new()
		veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		veil.mouse_filter=MOUSE_FILTER_IGNORE
		var mist:=GradientTexture2D.new()
		mist.gradient=Gradient.new()
		mist.gradient.colors=PackedColorArray([Color("04151b00"),Color("071921f5"),Color("06131afc")])
		mist.gradient.offsets=PackedFloat32Array([0.,.35,1.])
		var landscape:=size.x>=size.y
		mist.fill_to=Vector2.RIGHT if landscape else Vector2.DOWN
		veil.texture=mist
		add_child(veil)
		veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		veil.anchor_left=.32 if landscape else 0.
		veil.anchor_top=0. if landscape else .18
	book = framed(self,SettingsPanel.INK if sheet or route=="eco:fish" else Color("#0c2029ed"))
	if touch_mode and _station():book.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_resize()
	var margin := MarginContainer.new()
	for edge: String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,24 if edge in ["left","right"] else 16)
	book.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	margin.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",14)
	column.add_child(header)
	var symbol: Texture2D = _art.get_icon({"craft":"craft","combat":"gear","social":"town","mark":"mark","story":"journal","root":"mark","eco":"map"}.get(route.get_slice(":",0),"quest"))
	if route=="eco:fish":
		symbol = _art.get_icon("fish")
	if symbol and not sheet and not (touch_mode and _station()):
		header.add_child(_texture(symbol,44))
	var title_pts := maxi(roundi(29*minf(1.35,font_scale)),roundi(11.0*_compact_pixel_ratio))
	var title := ink(str(data.get("title","")),title_pts,GOLD,true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	if route=="family:evening" or route.begins_with("expedition:market_"):
		# A folded screen can leave only half the width for a station.
		# Keep the name and the Back target visible on separate lines if needed.
		title.name = "ConversationTitle"
		title.clip_text = false
		title.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.tooltip_text = title.text
	header.add_child(title)
	var back_pts := maxi(roundi(16*minf(font_scale,1.6)),roundi(11.0*_compact_pixel_ratio))
	var back := button("  Back   ×  ",back_pts,true)
	if touch_mode and _station():
		back.text=""
		back.accessibility_name="Back"
		back.icon=preload("res://ui/hearth_ink.gd").icon("close")
		back.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		back.expand_icon=true
		back.add_theme_constant_override("icon_max_width",34)
		back.custom_minimum_size=Vector2.ONE*82.
		var ring:=box(Color("#10242bde"),Color("#ffda8972"),1,8)
		ring.set_corner_radius_all(41)
		back.add_theme_stylebox_override("normal",ring)
		back.add_theme_color_override("icon_normal_color",GOLD)
	elif sheet or route=="eco:fish":
		back.text = "Back"
		back.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		back.add_theme_color_override("font_color",GOLD)
		back.custom_minimum_size = Vector2(68,48)
	if compact:
		back.custom_minimum_size.y = 48.0*_compact_pixel_ratio
	if route in ["root:new","root:load","root:branch"]:
		back.custom_minimum_size = back.custom_minimum_size.max(Vector2.ONE*_record_target())
	back.name = "Back"
	back.pressed.connect(_back)
	header.add_child(back)
	_line(column)
	if data.has("pilgrim_style"):
		var preview := preload("res://ui/pilgrim_preview.gd").new()
		preview.style = data.pilgrim_style
		preview.heading = data.preview_heading
		preview.custom_minimum_size.y = clampf(size.y*0.21,74,156)
		column.add_child(preview)
	var categories: CategoryBar
	var filters: Variant = data.get("filters",[])
	if filters is Array and filters.size() > 1:
		categories = CategoryBar.new()
		categories.name = "Categories"
		column.add_child(categories)
		categories.setup(filters,_category_filter,font_scale,_compact_pixel_ratio)
		_category_filter = categories.value
		categories.selected.connect(_category_selected)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",8)
	scroll.add_child(content)
	if data.has("tension"):
		var reel := preload("res://ui/reel.gd").new()
		reel.setup(data.tension,font_scale)
		content.add_child(reel)
	if data.has("counterweight"):
		var gauge := preload("res://ui/counterweight.gd").new()
		gauge.load_value = data.counterweight[0]
		gauge.target_value = data.counterweight[1]
		content.add_child(gauge)
	if data.has("vignette"):
		var illustration := Vignette.new()
		illustration.setup(str(data.vignette),reduced)
		content.add_child(illustration)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation",20)
	content.add_child(body)
	if data.has("sigil"):
		body.add_child(_texture(data.sigil,116))
	if not str(data.get("portrait","")).is_empty():
		var portrait: Texture2D = _faces.portrait(data.portrait)
		if portrait:
			body.add_child(_texture(portrait,116))
	if not str(data.get("body","")).is_empty():
		var prose := _wrap(str(data.body),19,PEARL)
		prose.add_theme_constant_override("line_spacing",4)
		prose.add_theme_constant_override("paragraph_spacing",6)
		body.add_child(prose)
		var gap := Control.new()
		gap.custom_minimum_size.y = 4
		content.add_child(gap)
	var diagram: Variant = data.get("diagram",[])
	if diagram is Array:
		var flow := HFlowContainer.new()
		flow.name = "Diagram"
		flow.add_theme_constant_override("h_separation",8)
		flow.add_theme_constant_override("v_separation",8)
		flow.size_flags_horizontal = SIZE_EXPAND_FILL
		for cell: Variant in diagram:
			if cell is not Dictionary or cell.get("label") is not String or cell.get("value") is not String or cell.get("active") is not bool:
				continue
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel",box(Color("#18383d") if cell.active else Color("#101e25"),GOLD if cell.active else EDGE,2 if cell.active else 1,10))
			card.custom_minimum_size.x = 120 * minf(font_scale,1.5)
			flow.add_child(card)
			var text := VBoxContainer.new()
			card.add_child(text)
			text.add_child(_wrap(cell.label,15,SAGE))
			text.add_child(_wrap(cell.value,18,PEARL))
		if flow.get_child_count() > 0:
			content.add_child(flow)
		else:
			flow.free()
	var current: Button
	var empty_slots: RecordPicker
	var portraits := {}
	if route in ["root:new","root:branch"]:
		empty_slots = RecordPicker.new()
		empty_slots.configure(back,font_scale,_record_target())
		content.add_child(empty_slots)
	elif route == "root:load":
		portraits = RecordPicker.portraits(self,data.rows)
	for entry: Dictionary in data.get("rows",[]):
		var category := str(entry.get("category",""))
		if _category_filter != "All" and not category.is_empty() and category != _category_filter:
			continue
		var tile := empty_slots != null and str(entry.id).begins_with("slot:")
		var b := _record_tile(entry) if tile else _row(entry,rows.size(),portraits.get(entry.id))
		rows.append(b)
		if tile:
			empty_slots.add_child(b)
		else:
			content.add_child(b)
		if entry.id == chosen:
			current = b
	if current == null and rows.size() > 0:
		current = rows[0]
	if not sheet and not (touch_mode and _station()):
		_line(column,Color("#485249"))
	footer = _wrap("",15,SAGE)
	footer.max_lines_visible = 3
	column.add_child(footer)
	_default_hint = _hint(false)
	message(receipt)
	if sheet:
		content.minimum_size_changed.connect(_place_title_sheet)
		_place_title_sheet.call_deferred()
	if current == null:
		current = back
	var first_neighbor: Control = back
	if categories and not categories.buttons.is_empty():
		var chosen_category: Button = categories.buttons[0]
		for tab: Button in categories.buttons:
			if tab.text == _category_filter:
				chosen_category = tab
			tab.focus_neighbor_top = tab.get_path_to(back)
			if not rows.is_empty():
				tab.focus_neighbor_bottom = tab.get_path_to(rows.front())
		first_neighbor = chosen_category
		if _category_focus:
			current = chosen_category
		_category_focus = false
	for i: int in rows.size():
		rows[i].focus_neighbor_top = rows[i].get_path_to(first_neighbor if i == 0 else rows[i-1])
		rows[i].focus_neighbor_bottom = rows[i].get_path_to(back if i == rows.size()-1 else rows[i+1])
	if not rows.is_empty():
		back.focus_neighbor_bottom = back.get_path_to(first_neighbor if categories else rows.front())
		back.focus_neighbor_top = back.get_path_to(rows.back())
	if empty_slots:
		empty_slots.arrange.call_deferred()
	_setup_focus.call_deferred(_serial,current,old_scroll,same or not chosen.is_empty())

func _settings_bounds() -> Rect2:
	return Touch.safe_bounds(size) if OS.has_feature("mobile") else Rect2(Vector2.ZERO,size)

func _open_pack(data: Dictionary, receipt: String, chosen: String, offset: int, same: bool) -> void:
	var panel := PackPanel.new()
	book = panel
	add_child(panel)
	panel.build(data,_art,_category_filter,font_scale,_record_target(),compact,
		not touch_mode and not gamepad_mode,chosen,_category_focus,_settings_bounds())
	panel.action.connect(_choose)
	panel.category.connect(_category_selected)
	panel.dismissed.connect(_back)
	_category_filter = panel.tabs.value
	_category_focus = false
	scroll = panel.scroll
	content = panel.grid
	footer = panel.note
	_default_hint = ""
	message(receipt)
	rows.assign(panel.rows)
	for b: Button in rows:
		b.focus_entered.connect(_focused.bind(b.get_meta("id")))
	_setup_focus.call_deferred(_serial,panel.initial,offset,same)

func _open_settings(data: Dictionary, receipt: String, chosen: String, old_scroll: int, same: bool) -> void:
	var panel := SettingsPanel.new()
	book = panel
	add_child(panel)
	var side := 48.0 * maxf(1.0,_compact_pixel_ratio)
	if OS.has_feature("mobile"):
		side = maxf(side,48.0 * size.x/maxf(DisplayServer.window_get_size().x,1.0))
	panel.build(data,_settings_group,font_scale,side,_settings_bounds())
	panel.chosen.connect(_settings_choose)
	panel.volume.connect(_settings_volume)
	panel.back_requested.connect(_back)
	panel.change_tab.connect(_change_settings_group)
	scroll = panel.scroll
	content = panel.content
	footer = panel.note
	_default_hint = ""
	message(receipt)
	rows.assign(panel.rows)
	var selected_row: Button = panel.active_tab
	for b: Button in rows:
		var id: String = b.get_meta("id")
		b.focus_entered.connect(_focused.bind(id))
		if not b.disabled and (id == chosen or selected_row == panel.active_tab):
			selected_row = b
	_setup_focus.call_deferred(_serial,selected_row,old_scroll,same)

func _settings_choose(id: String) -> void:
	_focus_id = id.get_slice(":",0) if id.get_slice(":",0) in ["font","difficulty","dungeon_view"] else id
	_choose(id)

func capture_key(action: String) -> void:
	for b: Button in rows:
		if b.get_meta("id","") == "bind:"+action and b.has_meta("keycap"):
			var cap := b.get_meta("keycap") as Label
			cap.text = "…"
			cap.add_theme_color_override("font_color",INK)
			cap.add_theme_stylebox_override("normal",SettingsPanel._style(GOLD))
			b.grab_focus()
			scroll.ensure_control_visible(b)
			break
	message("Press a key for %s. Back cancels." % action.capitalize())

func _settings_volume(bus: String, value: float) -> void:
	# Dragging changes the live mix without rebuilding the controls. Keep
	# the next section switch or window resize in sync with the same level.
	for entry: Dictionary in _source_data.rows:
		if entry.id=="sound:"+bus:
			entry.value = roundi(value*100)
			break
	volume_changed.emit(bus,value)

func _change_settings_group(group: String) -> void:
	_focus_id = ""
	scroll.scroll_vertical = 0
	_choose("settings_tab:"+group)

func _category_selected(value: String) -> void:
	_category_filter = value
	_category_focus = true
	_focus_id = ""
	if is_instance_valid(scroll):
		scroll.scroll_vertical = 0
	open_panel(_last,_source_data,_source_factor,_source_receipt)

func _setup_focus(token: int, b: Button, offset: int, reuse: bool) -> void:
	if token != _serial or not visible or not is_instance_valid(b):
		return
	b.grab_focus()
	await get_tree().process_frame
	if token == _serial and visible:
		if reuse:
			scroll.scroll_vertical = offset
			if scroll.is_ancestor_of(b):
				scroll.ensure_control_visible(b)
		else:
			scroll.scroll_vertical = 0
			await get_tree().process_frame
			if token != _serial or not visible or not is_instance_valid(b):
				return
			if scroll.is_ancestor_of(b) and not scroll.get_global_rect().has_point(b.get_global_rect().get_center()):
				_reading = true
				if footer.text == _default_hint:
					footer.text = _hint(true)

func _record_target() -> float:
	var ratio := _compact_pixel_ratio
	if OS.has_feature("mobile"):
		ratio = maxf(ratio,size.x/maxf(1.0,DisplayServer.window_get_size().x))
	return ceilf(48.0*maxf(1.0,ratio))

func _record_tile(entry: Dictionary) -> Button:
	var b := button("",16)
	var id: String = entry.id
	b.set_meta("id",id)
	b.accessibility_name = entry.label + ", empty"
	b.accessibility_description = "Create a pilgrim in this record."
	b.mouse_filter = MOUSE_FILTER_PASS
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = maxf(74*font_scale,_record_target())
	b.add_theme_stylebox_override("normal",box(Color("#102733"),Color("#42555a"),1))
	b.add_theme_stylebox_override("hover",box(Color("#1d3a42"),GOLD,1))
	b.add_theme_stylebox_override("focus",box(Color("#f5c06b0a"),GOLD,2))
	b.pressed.connect(_choose.bind(id))
	b.focus_entered.connect(_focused.bind(id))
	b.draw.connect(RecordPicker.draw_slot.bind(b,"%02d" % int(id.get_slice(":",1)),font_scale))
	return b

func _row(entry: Dictionary, index: int, portrait: Texture2D = null) -> Button:
	var b := button("",18)
	var sheet := _last in TITLE_SHEETS or _last=="eco:fish"
	if sheet:
		b.add_theme_stylebox_override("normal",box(Color("#142b35"),Color("#2a4047"),1))
		b.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,GOLD,1))
	# Allow touch drags on rows to reach the containing ScrollContainer.
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var id: String = entry.id
	b.set_meta("id",id)
	b.name = "Choice%d" % (index+1)
	if entry.get("kind", "") != "slider":
		b.pressed.connect(_choose.bind(id))
	b.focus_entered.connect(_focused.bind(id))
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	var padding := MarginContainer.new()
	padding.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	padding.add_theme_constant_override("margin_left",12)
	padding.add_theme_constant_override("margin_right",12)
	padding.add_theme_constant_override("margin_top",8)
	padding.add_theme_constant_override("margin_bottom",8)
	padding.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(padding)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation",12)
	padding.add_child(line)
	if index < 9 and not touch_mode and (not sheet or (_last=="eco:fish" and not touch_mode and not gamepad_mode)):
		var hint := ink("%02d" % (index+1),15,GOLD)
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(hint)
	var asset: Texture2D = _art.get_icon(str(entry.get("icon","")))
	if touch_mode and _station():
		var edge:=Color("#f9d391b0") if not index else Color("#e0c47f40")
		b.add_theme_stylebox_override("normal",box(Color("#204446de") if not index else Color("#0e232bd9"),edge,1,9))
		b.custom_minimum_size.y=maxf(96.,48.*_compact_pixel_ratio)
		var glyph:=_texture(preload("res://ui/hearth_ink.gd").icon("arrow" if not index else "right"),32)
		glyph.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		glyph.modulate=GOLD
		line.add_child(glyph)
	elif portrait:
		var bust := _texture(portrait,roundi(82*minf(font_scale,1.65)))
		bust.texture_filter = TEXTURE_FILTER_LINEAR
		bust.name = "Pilgrim"
		line.add_child(bust)
	elif asset:
		line.add_child(_texture(asset,36))
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",1)
	line.add_child(words)
	if portrait:
		words.add_child(_wrap(str(entry.label).to_upper(),14,GOLD))
		words.add_child(_wrap(str(entry.location),18,PEARL))
	else:
		words.add_child(_wrap(str(entry.label),18,PEARL))
	if entry.get("kind", "") == "slider":
		var level := HBoxContainer.new()
		level.mouse_filter = MOUSE_FILTER_PASS
		level.add_theme_constant_override("separation",12)
		words.add_child(level)
		var bar := HSlider.new()
		bar.name = "VolumeSlider"
		bar.min_value = 0
		bar.max_value = 100
		bar.step = 1
		bar.value = clampf(float(entry.get("value",0)),0,100)
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(100,48.0 * maxf(_compact_pixel_ratio,1.0))
		bar.focus_mode = Control.FOCUS_NONE
		bar.mouse_filter = Control.MOUSE_FILTER_STOP
		bar.accessibility_name = str(entry.label) + " volume"
		level.add_child(bar)
		var amount := ink("%d%%" % roundi(bar.value),roundi(16*font_scale),SILVER)
		amount.custom_minimum_size.x = 56
		level.add_child(amount)
		bar.value_changed.connect(_volume_adjusted.bind(id.trim_prefix("sound:"),amount,b))
		b.set_meta("slider",bar)
		b.accessibility_description = "Volume %d percent. Use left and right to adjust." % roundi(bar.value)
	if not str(entry.get("detail","")).is_empty():
		words.add_child(_wrap(str(entry.detail),16,Color("#ffad91") if entry.get("risk",false) else SILVER))
	b.tooltip_text = ""
	b.accessibility_name = entry.label
	if entry.get("kind", "") != "slider":
		b.accessibility_description = str(entry.get("detail",""))
		if portrait:
			b.accessibility_description = str(entry.location) + ". " + b.accessibility_description
	padding.minimum_size_changed.connect(_fit.bind(padding,b))
	_fit.call_deferred(padding,b)
	return b

func _fit(padding: MarginContainer,b: Button) -> void:
	if is_instance_valid(b):
		var target := _record_target() if _last in ["root:load","eco:fish"] else 48.0 * maxf(_compact_pixel_ratio,1.0)
		b.custom_minimum_size.y = maxf(target,padding.get_combined_minimum_size().y)

func _volume_adjusted(value: float, bus: String, amount: Label, row: Button) -> void:
	amount.text = "%d%%" % roundi(value)
	row.accessibility_description = "Volume %d percent. Use left and right to adjust." % roundi(value)
	volume_changed.emit(bus,value/100.0)

func _back() -> void:
	dismissed.emit()

func _focused(id: String) -> void:
	_focus_id = id

func _choose(id: String) -> void:
	selected.emit(id)

func message(value: String) -> void:
	if is_instance_valid(footer):
		footer.text = value if value else _default_hint
		if book is SettingsPanel or book is PackPanel or book.has_method("place_hearth") or _last in TITLE_SHEETS or (_last=="eco:fish" and touch_mode):
			footer.visible = not value.is_empty()

func close() -> void:
	hide()
	_clear()

func _active_scroll() -> ScrollContainer:
	if book is PackPanel and book.commit.has_focus():
		return book._reader
	return scroll

func shortcut(event: InputEvent) -> bool:
	if book is HearthDialogue and book.handle(event):return true
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var current := get_viewport().gui_get_focus_owner() as Button
		if current and current.has_meta("option_count"):
			var direction := -1 if event.is_action_pressed("ui_left") else 1
			var index := int(current.get_meta("option_index"))+direction
			if index >= 0 and index < int(current.get_meta("option_count")):
				_settings_choose(str(current.get_meta("id"))+":"+str(index))
			return true
		if current and current.has_meta("slider"):
			var bar := current.get_meta("slider") as HSlider
			if is_instance_valid(bar):
				bar.value = clampf(bar.value + (-5.0 if event.is_action_pressed("ui_left") else 5.0),bar.min_value,bar.max_value)
				current.accessibility_description = "Volume %d percent. Use left and right to adjust." % roundi(bar.value)
				return true
	if event.is_action_pressed("ui_accept"):
		var focused := get_viewport().gui_get_focus_owner()
		if focused and scroll.is_ancestor_of(focused) and not scroll.get_global_rect().has_point(focused.get_global_rect().get_center()):
			if focused.get_global_rect().position.y < scroll.get_global_rect().position.y:
				scroll.ensure_control_visible(focused)
			else:
				scroll.scroll_vertical += roundi(scroll.size.y * 0.74)
			return true
		if book is PackPanel and focused in rows:
			book._use_selected()
			return true
		if _reading:
			_reading = false
			message("")
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		var active_scroll := _active_scroll()
		active_scroll.scroll_vertical += roundi(active_scroll.size.y * 0.7) * (-1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
		return true
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ed_pause"):
		_back()
		return true
	if event is InputEventKey and event.pressed:
		var n: int = event.keycode - KEY_1
		if n>=0 and n<9 and _last in ["root:new","root:load","root:branch"]:
			# Hidden, occupied or empty slots must never shift a number shortcut.
			var wanted := ("load:" if _last=="root:load" else "slot:") + str(n+1)
			var review := "recover:open:" + str(n+1) if _last=="root:load" else ""
			n = rows.find_custom(func(row: Button) -> bool:
				var action: String = row.get_meta("id","")
				return action == wanted or (review != "" and action == review))
			if n<0:
				return true
		if n >= 0 and n < mini(9,rows.size()) and not book is SettingsPanel:
			if not event.echo:
				var b := rows[n]
				var id: String = b.get_meta("id")
				if b.has_meta("slider"):
					b.grab_focus()
					scroll.ensure_control_visible(b)
					message("Use left and right to adjust the selected volume.")
					return true
				if not scroll.get_global_rect().has_point(b.get_global_rect().get_center()) and not id.begins_with("page:"):
					b.grab_focus()
					scroll.ensure_control_visible(b)
					message("Check the selected action. Press Enter to confirm.")
				else:
					_choose(id)
			return true
		if event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			var active_scroll := _active_scroll()
			active_scroll.scroll_vertical += roundi(active_scroll.size.y*0.75) * (1 if event.keycode == KEY_PAGEDOWN else -1)
			return true
	return false

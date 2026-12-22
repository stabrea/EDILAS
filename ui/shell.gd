extends Control
## Title controls and non-blocking HUD. Field coordinates never enter Control layout.
const F = preload("res://ui/folio.gd")
const Touch = preload("res://ui/touch.gd")
const State = preload("res://core/state.gd")
const MIST := Color("#0a1c23ec")
const PARCHMENT := Color("#fbe6b8")
const SEASONS := ["Spring","Summer","Autumn","Winter"]
const TOOLS := ["inventory","gear","craft","build","map","journal","mark","pause"]
const GLYPHS := ["bag","gear","craft","build","map","journal","mark","settings"]
signal action(id: String)
signal notice_requested(text: String)
var _menu: GridContainer
var _tools: HBoxContainer
var _tool_scroll: ScrollContainer
var _tool_prev: Button
var _tool_next: Button
var _held: Button
var _held_id := ""
var _held_art: Texture2D
var _task: Label
var _prompt: Button
var _text: Label
var _alert: Label
var _icons: RefCounted
var progress := 0.0
var _s: State
var _title := true
var _title_settings: Button
var _mobile := false
var _compact := false
var _compact_safe := Rect2()
var _compact_scale := 1.0
var _compact_title := false
var _theme_scale := 1.0
var _goal := Vector2.ZERO
var _heading := ""
var _target := ""
var _toast_left := 0.0
var _queue: Array[String] = []
var _buttons: Array[Button] = []
var _notice_buttons: Array[Button] = []
var _frame_style: StyleBoxFlat
var _mark_key_text := ""
var _mark_key_hint := ""

# Translucent ink, warm trim and a soft edge evoke glass while keeping text legible.
# This uses flat 2D styles rather than a screen-reading blur shader.
static func glass_style(fill: Color, line: Color, inset: int = 0) -> StyleBoxFlat:
	var style := F.box(fill,line,1,inset)
	style.set_corner_radius_all(7)
	style.corner_detail = 4
	style.anti_aliasing = true
	style.shadow_color = Color(0.015,0.03,0.035,0.38)
	style.shadow_size = 4
	return style

func setup(icons: RefCounted) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_icons = icons
	_held = Button.new()
	_held.flat = true
	_held.expand_icon = true
	_held.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_held.focus_mode = FOCUS_NONE
	_held.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_held.pressed.connect(_press.bind("inventory"))
	add_child(_held)
	_held.hide()
	_frame_style = glass_style(Color("#10272fed"),Color("#9b8864"))
	_menu = GridContainer.new()
	_menu.columns = 1
	_menu.add_theme_constant_override("v_separation",9)
	_menu.add_theme_constant_override("h_separation",9)
	add_child(_menu)
	_tool_scroll = ScrollContainer.new()
	_tool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_tool_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tool_scroll.follow_focus = true
	add_child(_tool_scroll)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation",4)
	_tool_scroll.add_child(_tools)
	_tool_prev = F.button("‹",24,true)
	_tool_prev.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tool_prev.pressed.connect(_scroll_tools.bind(-1))
	add_child(_tool_prev)
	_tool_next = F.button("›",24,true)
	_tool_next.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tool_next.pressed.connect(_scroll_tools.bind(1))
	add_child(_tool_next)
	for n: int in TOOLS.size():
		var b := F.button("",15)
		b.custom_minimum_size = Vector2(70,50)
		b.icon = icons.get_icon(GLYPHS[n])
		b.add_theme_constant_override("icon_max_width",26)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(_press.bind(TOOLS[n]))
		b.focus_mode = FOCUS_NONE
		_tools.add_child(b)
		_buttons.append(b)
	_task = _label(F.PEARL)
	_text = _label(F.SAGE)
	_alert = _label(F.GOLD)
	for label: Label in [_task,_text,_alert]:
		label.gui_input.connect(_notice_label_input.bind(label))
		var detail := F.button("…",20,true)
		detail.alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.pressed.connect(_open_notice.bind(label))
		detail.hide()
		add_child(detail)
		_notice_buttons.append(detail)
	_prompt = F.button("",18)
	_prompt.pressed.connect(_press.bind("interact"))
	_prompt.focus_mode = FOCUS_NONE
	_prompt.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_stylebox_override("normal",glass_style(Color("#10282bf0"),F.GOLD,11))
	_prompt.add_theme_color_override("font_color",PARCHMENT)
	add_child(_prompt)
	resized.connect(_layout)
	_layout()

func _label(color: Color) -> Label:
	var label := F.ink("",18,color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_stylebox_override("normal",glass_style(MIST,Color("#8c815f"),10))
	add_child(label)
	return label

func _layout() -> void:
	_layout_in(Touch.safe_bounds(size) if _mobile else Rect2(Vector2.ZERO,size))

func _layout_in(safe: Rect2) -> void:
	var window := Vector2(DisplayServer.window_get_size())
	if _title and Touch.compact_window():
		_layout_compact_title(safe,size.x / maxf(window.x,1.0))
		return
	if _compact_title:
		for button: Button in _menu.get_children():
			button.custom_minimum_size = Vector2(0,43)
			button.add_theme_font_size_override("font_size",roundi(21*minf(_theme_scale,1.43)))
	_compact_title = false
	_menu.columns = 1
	_menu.add_theme_constant_override("v_separation",9)
	if _mobile and not _title and Touch.compact_window():
		var pixel_scale := size.x / maxf(window.x,1.0)
		_layout_compact(safe,pixel_scale)
		return
	_compact = false
	_held.position = Vector2(28,21)
	_held.size = Vector2(160,108 if _mobile else 40)*minf(_theme_scale,1.35)
	if not _title:
		_tool_scroll.show()
	for label: Label in [_task,_text,_alert]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.max_lines_visible = -1
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_prompt.clip_text = false
	for detail: Button in _notice_buttons:
		detail.hide()
	for label: Label in [_task,_text,_alert]:
		label.add_theme_font_size_override("font_size",roundi(17*_theme_scale))
	_prompt.add_theme_font_size_override("font_size",roundi(18*_theme_scale))
	_menu.position = Vector2(roundf(size.x*0.081),roundf(size.y*0.48))
	_menu.size = Vector2(roundf(clampf(size.x*0.27,336,440)),0)
	var tool_side := Touch.toolbar_side(safe) if _mobile else 50.0
	var tool_button_width := tool_side if _mobile else 70.0
	for button: Button in _buttons:
		var wanted := Vector2(tool_button_width,tool_side)
		if button.custom_minimum_size != wanted:
			button.custom_minimum_size = wanted
	var full_width := tool_button_width * TOOLS.size() + 4.0 * (TOOLS.size()-1)
	var overflowing := full_width > safe.size.x-16.0
	var arrows := 2.0*(tool_side+4.0) if overflowing else 0.0
	var tool_width := minf(maxf(1.0,safe.size.x-16.0-arrows),full_width)
	var group_width := tool_width + arrows
	var start_x := safe.position.x+(safe.size.x-group_width)*0.5
	var y := safe.end.y-tool_side-12.0
	_tool_prev.visible = overflowing and not _title
	_tool_next.visible = overflowing and not _title
	_tool_prev.size = Vector2(tool_side,tool_side)
	_tool_next.size = Vector2(tool_side,tool_side)
	_tool_prev.position = Vector2(start_x,y).round()
	_tool_scroll.size = Vector2(tool_width,tool_side)
	_tool_scroll.position = Vector2(start_x+(tool_side+4.0 if overflowing else 0.0),y).round()
	_tool_next.position = Vector2(_tool_scroll.position.x+tool_width+4.0,y).round()
	# Keep messages within the usable horizontal area, even in narrow windows.
	var inset := minf(22.0,safe.size.x*0.05)
	var available := maxf(1.0,safe.size.x-inset*2.0)
	_task.position = Vector2(safe.position.x+inset,safe.position.y+145.0)
	_task.size = Vector2(minf(clampf(350*_theme_scale,350,490),available),0)
	_alert.size = Vector2(minf(390.0,available),0)
	_alert.position = Vector2(safe.end.x-inset-_alert.size.x,safe.position.y+96.0)
	_text.size = Vector2(minf(available,clampf(safe.size.x-675*minf(_theme_scale,1.35),minf(240.0,available),680.0)),0)
	_text.position = Vector2(safe.position.x+(safe.size.x-_text.size.x)*0.5,safe.position.y+24.0).round()
	_prompt.size = _prompt.get_combined_minimum_size()
	_prompt.position = Vector2(safe.position.x+(safe.size.x-_prompt.size.x)*0.5,_tool_scroll.position.y-10.0-_prompt.size.y).round()
	queue_redraw()

func _layout_compact_title(safe: Rect2, pixel_scale: float) -> void:
	pixel_scale = minf(pixel_scale,minf(safe.size.x/200.0,safe.size.y/180.0))
	_compact_title = true
	_compact_scale = pixel_scale
	_menu.columns = 2
	_menu.add_theme_constant_override("v_separation",roundi(3.0*pixel_scale))
	_menu.add_theme_constant_override("h_separation",roundi(3.0*pixel_scale))
	_menu.position = safe.position + Vector2(8.0,56.0)*pixel_scale
	_menu.size = Vector2(safe.size.x-16.0*pixel_scale,0)
	for button: Button in _menu.get_children():
		button.custom_minimum_size = Vector2(0,48.0*pixel_scale)
		button.add_theme_font_size_override("font_size",roundi(11.0*pixel_scale))
	queue_redraw()

func _layout_compact(safe: Rect2, pixel_scale: float) -> void:
	pixel_scale = minf(pixel_scale,minf(safe.size.x/200.0,safe.size.y/100.0))
	_compact = true
	_compact_safe = safe
	_compact_scale = pixel_scale
	_tool_scroll.hide()
	_tool_prev.hide()
	_tool_next.hide()
	var edge := 4.0 * pixel_scale
	var left_width := 96.0 * pixel_scale
	var status_width := (166.0 if not mark_points_text().is_empty() else 130.0) * pixel_scale
	_held.position = safe.position + Vector2(4,4)*pixel_scale
	_held.size = Vector2(status_width,48*pixel_scale)
	var right_x := safe.position.x + status_width + 2.0*edge
	var right_width := maxf(1.0,safe.end.x - edge - right_x)
	var font_px := roundi(11.0 * maxf(1.0,_theme_scale/1.5) * pixel_scale)
	for label: Label in [_task,_text,_alert]:
		label.add_theme_font_size_override("font_size",font_px)
	for label: Label in [_task,_text,_alert]:
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.max_lines_visible = 1
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_prompt.clip_text = true
	var detail_side := 38.0*pixel_scale
	_task.position = Vector2(right_x,safe.position.y+edge)
	_task.size = Vector2(maxf(1.0,right_width-detail_side-edge),0)
	var sharing := _text.visible and _alert.visible
	var half := maxf(1.0,(right_width-edge)*0.5)
	_text.position = Vector2(right_x,safe.position.y+46.0*pixel_scale)
	_text.size = Vector2(maxf(1.0,(half if sharing else right_width)-detail_side-edge),0)
	_alert.position = Vector2(right_x+half+edge if sharing else right_x,safe.position.y+46.0*pixel_scale)
	_alert.size = Vector2(maxf(1.0,(half if sharing else right_width)-detail_side-edge),0)
	for i: int in 3:
		var label: Label = [_task,_text,_alert][i]
		var detail: Button = _notice_buttons[i]
		detail.custom_minimum_size = Vector2(detail_side,detail_side)
		detail.size = Vector2(detail_side,detail_side)
		detail.position = Vector2(label.get_rect().end.x+edge,label.position.y)
		detail.add_theme_font_size_override("font_size",font_px)
		detail.visible = label.visible and not label.text.is_empty()
	_prompt.add_theme_font_size_override("font_size",font_px)
	_prompt.size = Vector2(left_width,0)
	_prompt.position = Vector2(safe.position.x+edge,safe.position.y+46.0*pixel_scale)
	queue_redraw()

func _notice_label_input(event: InputEvent, label: Label) -> void:
	if _compact and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		label.accept_event()
		_open_notice(label)

func _open_notice(label: Label) -> void:
	if _compact and label.visible and not label.text.is_empty():
		notice_requested.emit(label.text)

func _scroll_tools(direction: int) -> void:
	_tool_scroll.scroll_horizontal += roundi(direction * _tool_scroll.size.x * 0.8)

func _press(id: String) -> void:
	action.emit(id)

func show_title(resume: bool, factor: float) -> void:
	_title = true
	_held.hide()
	_s = null
	_theme_scale = factor
	_queue.clear()
	_toast_left = 0
	for control: Control in [_tool_scroll,_tool_prev,_tool_next,_task,_text,_alert,_prompt]:
		control.hide()
	_menu.show()
	for child in _menu.get_children():
		_menu.remove_child(child)
		child.queue_free()
	var entries: Dictionary = {"start":"New pilgrimage","transfer":"Transfer records","options":"Settings","credits":"Credits"}
	if resume:
		entries = {"continue":"Continue","start":"New pilgrimage","transfer":"Transfer records","options":"Settings","credits":"Credits"}
	var entry_icons := {"continue":"continue", "start":"new", "transfer":"return", "options":"settings", "credits":"book"}
	for id: String in entries:
		var b := F.button("  " + entries[id],roundi(21*minf(factor,1.43)),true)
		b.icon = _icons.get_icon(entry_icons[id])
		b.add_theme_constant_override("icon_max_width",26)
		b.add_theme_color_override("font_color",F.PEARL)
		b.add_theme_stylebox_override("normal",glass_style(Color("#10272de8"),Color("#a58d60"),13))
		b.add_theme_stylebox_override("hover",glass_style(Color("#36585af5"),F.GOLD,13))
		b.pressed.connect(_press.bind(id))
		if id == "options":
			_title_settings = b
		_menu.add_child(b)
	focus_title.call_deferred()
	_layout()

func set_update_available(available: bool) -> void:
	if is_instance_valid(_title_settings):
		_title_settings.text = "Settings\nUpdate available" if available else "  Settings"
		_title_settings.tooltip_text = "A game update is available in Settings." if available else ""

func focus_title() -> void:
	if visible and _title and _menu.get_child_count():
		_menu.get_child(0).grab_focus()

func play(factor: float, keys: Dictionary, mobile: bool = false) -> void:
	_mobile = mobile
	_title = false
	_held.show()
	_menu.hide()
	_theme_scale = factor
	_tool_scroll.show()
	for n: int in TOOLS.size():
		_buttons[n].custom_minimum_size = Vector2(108,108) if mobile else Vector2(70,50)
		_buttons[n].add_theme_font_size_override("font_size",22 if mobile else 15)
		_buttons[n].add_theme_constant_override("icon_max_width",36 if mobile else 26)
		var key: String = keys.get(TOOLS[n],"")
		# Long controller routes remain readable in tooltips and do not imply a button exists.
		_buttons[n].text = "Menu" if key.begins_with("Start >") else ("Esc" if key == "Escape" else (key if key in ["D-down","D-up"] else (key.left(4) if key.length() > 2 else key)))
		_buttons[n].tooltip_text = "%s  ·  %s" % [TOOLS[n].capitalize(), key]
		if TOOLS[n] == "mark":
			_mark_key_text = _buttons[n].text
			_mark_key_hint = _buttons[n].tooltip_text
	for label: Label in [_task, _text, _alert]:
		label.add_theme_font_size_override("font_size",roundi(17*factor))
	_prompt.add_theme_font_size_override("font_size",roundi(18*factor))
	_layout()
	_layout.call_deferred()

func quiet() -> bool:
	return _queue.is_empty() and _toast_left <= 0.0

func toast(text: String) -> void:
	if text and text not in _queue:
		if _queue.size() >= 4:
			_queue.pop_front()
		_queue.append(text)

# Remove an obsolete context-specific notice without dropping other messages.
func dismiss_toast(text: String) -> void:
	while _queue.has(text):
		_queue.erase(text)
	if _toast_left > 0.0 and _text.text == text:
		_toast_left = 0.0
		_text.hide()

func mark_points_text() -> String:
	if _s == null or _s.level < 3:
		return ""
	var points := int(_s.mark.get("points",0))
	return "Mark +%d" % points if points > 0 else ""

func refresh(s: State, title: String, goal: Vector2, objective: String, prompt: String, warning: String, dt: float) -> void:
	_s = s
	if _held_id != s.weapon:
		_held_id = s.weapon
		_held_art = _icons.get_icon(s.weapon)
		_held.tooltip_text = "Held: %s  ·  Open pack" % s.weapon.capitalize()
		_held.accessibility_name = _held.tooltip_text
	if _buttons.size() > 6:
		var cue := mark_points_text()
		_buttons[6].text = _mark_key_text + (" +%d" % int(s.mark.get("points",0)) if not cue.is_empty() else "")
		_buttons[6].tooltip_text = _mark_key_hint + (" · %d unspent attribute points" % int(s.mark.points) if not cue.is_empty() else "")
	_heading = title
	_goal = goal
	_target = objective
	_task.visible = objective != ""
	_task.text = objective
	_prompt.visible = prompt != ""
	_prompt.text = "   " + prompt + "   "
	_alert.visible = warning != ""
	_alert.text = warning
	_toast_left -= dt
	if _toast_left <= 0.0 and _queue.size():
		_text.text = _queue.pop_front()
		_toast_left = clampf(_text.text.length()*0.045,2.1,5.0)
	_text.visible = _toast_left > 0.0
	if _text.visible:
		_text.add_theme_font_size_override("font_size", roundi(17 * minf(_theme_scale,1.4)))
	_layout()

func _phrase(pos: Vector2, text: String, color: Color, pts: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, special: bool = false) -> void:
	var font: Font = F.DISPLAY if special else get_theme_default_font()
	draw_string(font,pos.round(),text,align,width,pts,color)

func _frame(rect: Rect2) -> void:
	if _frame_style == null:
		return
	draw_style_box(_frame_style,rect)
	# A fine inner highlight suggests a polished surface without motion or blur.
	draw_line(rect.position + Vector2(8,3),Vector2(rect.end.x-8,rect.position.y+3),Color("#d3e8d746"),1.0)

func _draw() -> void:
	if _title:
		if _compact_title:
			var origin := _menu.position
			_phrase(origin - Vector2(0,20)*_compact_scale,"EDILAS",Color("#ffde9e"),roundi(30*_compact_scale),HORIZONTAL_ALIGNMENT_LEFT,-1,true)
			return
		var x := _menu.position.x
		var y := _menu.position.y
		var w := _menu.size.x
		var font_size := roundi(w*0.276)
		_phrase(Vector2(x,y-92),"EDILAS",Color("#ffde9e"),font_size,HORIZONTAL_ALIGNMENT_LEFT,-1,true)
		draw_line(Vector2(x+3,y-72),Vector2(x+w-4,y-72),Color("#c29c5e"),1)
		return
	if not _s:
		return
	if _compact:
		_draw_compact()
		return
	var factor := minf(_theme_scale,1.35)
	var p := roundi(16*factor)
	_frame(Rect2(22,20,310*factor,112))
	if _held_art:
		draw_texture_rect(_held_art,Rect2(Vector2(31,25),Vector2.ONE*28*factor),false)
	_phrase(Vector2(32+36*factor,48),"Lv. %d   ·   %s" % [_s.level,_s.weapon.capitalize()],PARCHMENT,p)
	_phrase(Vector2(22,48),"%d g" % _s.gold,F.GOLD,p,HORIZONTAL_ALIGNMENT_RIGHT,292*factor)
	for i: int in 2:
		var current := _s.hp if i == 0 else _s.stamina
		var cap := _s.max_hp if i == 0 else _s.max_stamina
		var tint := Color("#ed8064") if i == 0 else Color("#6ac6b5")
		var y := 67 + i*31
		_phrase(Vector2(38,y+9),"HP" if i == 0 else "SP",PARCHMENT,p)
		var bar := Rect2(38+34*factor,y-4,146*factor,11)
		draw_rect(bar,Color("#384441"))
		bar.size.x = floorf(bar.size.x*clampf(current/maxf(cap,1.0),0,1))
		draw_rect(bar,tint)
		draw_rect(Rect2(bar.position,Vector2(bar.size.x,2)),Color(1,1,1,0.3))
		_phrase(Vector2(22,y+9),"%d/%d" % [ceili(current),int(cap)],PARCHMENT,p-1,HORIZONTAL_ALIGNMENT_RIGHT,292*factor)
	draw_rect(Rect2(38,122,279*factor,3),Color("#384441"))
	draw_rect(Rect2(38,122,279*factor*progress,3),F.GOLD)
	var effects: Dictionary = _s.craft.get("buffs",{})
	if not effects.is_empty():
		var x := 22
		for effect: Dictionary in effects.values():
			var item: Texture2D = _icons.get_icon(str(effect.get("item","")).get_slice("@",0))
			if item:
				var y := size.y-67.0
				_frame(Rect2(x,y,81,48))
				draw_texture_rect(item,Rect2(x+4,y+8,32,32),false)
				_phrase(Vector2(x+36,y+30),"%ds" % ceili(effect.get("left",0)),PARCHMENT,14)
				x += 85
	var right := 305*factor
	_frame(Rect2(size.x-right-22,20,right,68))
	_phrase(Vector2(size.x-right-22,47),_heading,F.GOLD,p+1,HORIZONTAL_ALIGNMENT_CENTER,right)
	_phrase(Vector2(size.x-right-22,73),"%s %d  ·  %02d:%02d  ·  %s" % [SEASONS[((_s.day-1)/7)%4],(_s.day-1)%7+1,_s.minute/60,_s.minute%60,_s.weather.capitalize()],F.SILVER,p-1,HORIZONTAL_ALIGNMENT_CENTER,right)
	if _goal.length() > 80 and _target != "":
		var u := _goal.normalized()
		var axis := u.orthogonal()
		var pos := size*0.5 + u*90.0
		var vertices := PackedVector2Array([pos+u*13,pos-u*7+axis*9,pos-u*3,pos-u*7-axis*9])
		draw_colored_polygon(vertices,F.GOLD)
		draw_polyline(PackedVector2Array([vertices[0],vertices[1],vertices[2],vertices[3],vertices[0]]),F.INK,2)

func _draw_compact() -> void:
	var k := _compact_scale
	var start := _compact_safe.position + Vector2(4,4)*k
	var cue := mark_points_text()
	var frame := Rect2(start,Vector2(166 if not cue.is_empty() else 130,38)*k)
	_frame(frame)
	if _held_art:
		draw_texture_rect(_held_art,Rect2(start+Vector2(3,6)*k,Vector2.ONE*28*k),false)
	start.x += 34*k
	var pts := roundi(10.0*k)
	_phrase(start + Vector2(5,15)*k,"HP %d/%d" % [ceili(_s.hp),int(_s.max_hp)],PARCHMENT,pts)
	_phrase(start + Vector2(5,31)*k,"SP %d/%d" % [ceili(_s.stamina),int(_s.max_stamina)],PARCHMENT,pts)
	if not cue.is_empty():
		_phrase(start + Vector2(100,15)*k,"Mark",F.GOLD,roundi(10.0*k))
		_phrase(start + Vector2(100,31)*k,"+%d" % int(_s.mark.points),F.GOLD,roundi(10.0*k))
	if _goal.length() > 80 and _target != "":
		var u := _goal.normalized()
		var axis := u.orthogonal()
		var pos := size*0.5 + u*90.0
		var vertices := PackedVector2Array([pos+u*13,pos-u*7+axis*9,pos-u*3,pos-u*7-axis*9])
		draw_colored_polygon(vertices,F.GOLD)
		draw_polyline(PackedVector2Array([vertices[0],vertices[1],vertices[2],vertices[3],vertices[0]]),F.INK,2)

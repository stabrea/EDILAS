extends Control
## Title controls and non-blocking HUD. Field coordinates never enter Control layout.
const F = preload("res://ui/folio.gd")
const TitleMenu = preload("res://title/menu.gd")
const Touch = preload("res://ui/touch.gd")
const State = preload("res://core/state.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Vitals = preload("res://ui/vitals.gd")
const Stock = preload("res://craft/stock.gd")
const MIST := Color("#0a1c23ec")
const PARCHMENT := Color("#fbe6b8")
const TOOLS := ["inventory","gear","craft","build","map","journal","mark","pause"]
const GLYPHS := ["bag","gear","craft","build","map","journal","mark","settings"]
const TOUCH_NAMES := ["Bag","Gear","Craft","Build","Map","Journal","Mark","Pause"]
signal action(id: String)
signal notice_requested(text: String)
var _menu: TitleMenu
var relief := preload("res://ui/relief_map.gd").new()
var _tools: HBoxContainer
var _tool_scroll: ScrollContainer
var _tool_prev: Button
var _tool_next: Button
var _held: Button
var _held_id := ""
var _held_art: Texture2D
var _vitals: Vitals
var _meal: Button
var _meal_art: Texture2D
var _quick_id := ""
var _fullness := 100.0
var _region := Rect2()
var _status := Rect2()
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
var _theme_scale := 1.0
var _goal := Vector2.ZERO
var _heading := ""
var _target := ""
var _toast_left := 0.0
var _teaching := false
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
	add_child(relief)
	relief.map_requested.connect(_press.bind("map"))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_icons = icons
	_vitals = Vitals.new(get_theme_default_font(),icons)
	_meal = Button.new()
	_meal.name = "QuickSnack"
	_meal.flat = true
	_meal.focus_mode = FOCUS_NONE
	_meal.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_meal.pressed.connect(_press.bind("eat_quick"))
	_meal.mouse_entered.connect(queue_redraw)
	_meal.mouse_exited.connect(queue_redraw)
	for style: String in ["normal","hover","pressed"]:
		_meal.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	add_child(_meal)
	_meal.hide()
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
	_menu = TitleMenu.new()
	_menu.selected.connect(_press)
	add_child(_menu)
	_tool_scroll = ScrollContainer.new()
	_tool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_tool_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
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
	_layout_in(Touch.safe_bounds(size) if _mobile or OS.has_feature("mobile") else Rect2(Vector2.ZERO,size))

func _layout_in(safe: Rect2) -> void:
	var window := Vector2(DisplayServer.window_get_size())
	if _title:
		var ratio := size.x / maxf(window.x,1.0) if window.x > 0 else 1.0
		_menu.arrange(safe,ratio)
		queue_redraw()
		return
	if _mobile and not _title and Touch.compact_window():
		var pixel_scale := size.x / maxf(window.x,1.0)
		_layout_compact(safe,pixel_scale)
		return
	_compact = false
	var inset := minf(22.0,safe.size.x*0.05)
	var available := maxf(1.0,safe.size.x-inset*2.0)
	var scale_ui := minf(_theme_scale,1.35)
	var status_w := minf(366*scale_ui,maxf(available*0.43,minf(available*0.8,270)))
	var top := minf(20.0,safe.size.y*0.04)
	var status_h := minf(120.0*minf(scale_ui,1.18),safe.size.y*0.24)
	_status = Rect2(safe.position+Vector2(inset,top),Vector2(status_w,status_h))
	var snack_w := minf(status_w*0.32,maxf(status_w*0.24,108.0 if _mobile else 72.0))
	_held.position = _status.position
	_held.size = Vector2(_status.size.x-snack_w,_status.size.y)
	_meal.position = Vector2(_held.get_rect().end.x,_status.position.y)
	_meal.size = Vector2(snack_w,_status.size.y)
	var gap := minf(12.0,available*0.02)
	var right_w := minf(305*scale_ui,maxf(1.0,available-status_w-gap))
	_region = Rect2(Vector2(safe.end.x-inset-right_w,_status.position.y),Vector2(right_w,68*minf(scale_ui,1.18)))
	var middle := _region.position.x-_status.end.x-2*gap
	var top_quest := _mobile and middle>=265.0
	if not _title:
		_tool_scroll.visible=not _mobile
	for label: Label in [_task,_text,_alert]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.max_lines_visible = -1
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_prompt.clip_text = false
	for detail: Button in _notice_buttons:
		detail.hide()
	for label: Label in [_task,_text,_alert]:
		var pts := roundi(16*_theme_scale) if top_quest and label==_task else roundi(17*_theme_scale)
		if label.get_theme_font_size("font_size")!=pts:
			label.add_theme_font_size_override("font_size",pts)
	_prompt.add_theme_font_size_override("font_size",roundi(18*_theme_scale))
	var tool_side := Touch.toolbar_side(safe) if _mobile else 50.0
	var tool_button_width := tool_side if _mobile else 70.0
	for button: Button in _buttons:
		var wanted := Vector2(tool_button_width,tool_side)
		if button.custom_minimum_size != wanted:
			button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if _mobile and tool_side>=78.0 else VERTICAL_ALIGNMENT_CENTER
			button.custom_minimum_size = wanted
	var full_width := tool_button_width * TOOLS.size() + 4.0 * (TOOLS.size()-1)
	var overflowing := full_width > safe.size.x-16.0
	var arrows := 2.0*(tool_side+4.0) if overflowing else 0.0
	var tool_width := minf(maxf(1.0,safe.size.x-16.0-arrows),full_width)
	var group_width := tool_width + arrows
	var start_x := safe.position.x+(safe.size.x-group_width)*0.5
	var y := safe.end.y-tool_side-12.0
	_tool_prev.visible = overflowing and not _title and not _mobile
	_tool_next.visible = overflowing and not _title and not _mobile
	_tool_prev.size = Vector2(tool_side,tool_side)
	_tool_next.size = Vector2(tool_side,tool_side)
	_tool_prev.position = Vector2(start_x,y).round()
	_tool_scroll.size = Vector2(tool_width,tool_side)
	_tool_scroll.position = Vector2(start_x+(tool_side+4.0 if overflowing else 0.0),y).round()
	_tool_next.position = Vector2(_tool_scroll.position.x+tool_width+4.0,y).round()
	# Keep messages within the usable horizontal area, even in narrow windows.
	# Set the wrap width once per frame. Reflowing through a different width
	# first can leave a foldable with the previous, shorter line count.
	if top_quest:
		var quest_width := minf(middle,640.0)
		_task.position = Vector2((_region.position.x+_status.end.x-quest_width)*0.5,_status.position.y).round()
		_task.size = Vector2(quest_width,0)
	else:
		_task.position = Vector2(_status.position.x,_status.end.y+gap)
		_task.size = Vector2(status_w,0)
	_task.size.y = _task.get_combined_minimum_size().y
	_alert.size = Vector2(right_w,0)
	var toast_in_middle := middle >= 232.0
	_text.size = Vector2(minf(680.0,middle) if toast_in_middle else right_w,0)
	_text.position = Vector2((_region.position.x+_status.end.x-_text.size.x)*0.5,_status.position.y).round() if toast_in_middle else Vector2(_region.position.x,_region.end.y+gap)
	_alert.position = Vector2(_region.position.x,(_text.get_rect().end.y if _text.visible and not toast_in_middle else _region.end.y)+gap)
	_prompt.size = _prompt.get_combined_minimum_size()
	if top_quest:
		# Keep the pilgrim and objective marker out of the message column.
		_text.position = Vector2(_status.position.x,_status.end.y+gap).round()
		_text.size = Vector2(status_w,0)
	if _mobile:
		var reserve := 2.0*(18.0+3.2*108.0+gap)
		var lane := maxf(144.0,safe.size.x-reserve)
		_prompt.clip_text = true
		_prompt.size.x = minf(lane,_prompt.size.x)
		_prompt.accessibility_name = _prompt.text.strip_edges()
	var prompt_bottom:=safe.end.y-20.0 if _mobile else _tool_scroll.position.y-10.0
	_prompt.position = Vector2(safe.position.x+(safe.size.x-_prompt.size.x)*0.5,prompt_bottom-_prompt.size.y).round()
	queue_redraw()

func _layout_compact_title(safe: Rect2, pixel_scale: float) -> void:
	_menu.arrange(safe,pixel_scale)

func _layout_compact(safe: Rect2, pixel_scale: float) -> void:
	pixel_scale = minf(pixel_scale,minf(safe.size.x/200.0,safe.size.y/100.0))
	_compact = true
	_tool_scroll.hide()
	_tool_prev.hide()
	_tool_next.hide()
	var edge := 4.0 * pixel_scale
	var left_width := 96.0 * pixel_scale
	var status_width := (176.0 if not mark_points_text().is_empty() else 150.0) * pixel_scale
	_held.position = safe.position + Vector2(4,4)*pixel_scale
	_held.size = Vector2(status_width-48*pixel_scale,48*pixel_scale)
	_meal.position = Vector2(_held.get_rect().end.x,_held.position.y)
	_meal.size = Vector2.ONE*48*pixel_scale
	_status = _held.get_rect().merge(_meal.get_rect())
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
	_prompt.position = Vector2(safe.position.x+edge,_status.end.y+pixel_scale)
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

func show_title(resume: bool, factor: float, location: String = "") -> void:
	relief.hide()
	_title = true
	_held.hide()
	_meal.hide()
	_s = null
	_theme_scale = factor
	_queue.clear()
	_toast_left = 0
	for control: Control in [_tool_scroll,_tool_prev,_tool_next,_task,_text,_alert,_prompt]:
		control.hide()
	for detail: Button in _notice_buttons:
		detail.hide()
	_menu.show()
	_menu.populate(resume,location,factor)
	_title_settings = _menu.settings
	focus_title.call_deferred()
	_layout()

func set_update_available(available: bool) -> void:
	if is_instance_valid(_title_settings):
		_menu.update_notice(available)

func focus_title() -> void:
	if visible and _title and _menu.get_child_count():
		_menu.get_child(0).grab_focus()

func play(factor: float, keys: Dictionary, mobile: bool = false) -> void:
	_mobile = mobile
	_title = false
	_held.show()
	_meal.show()
	_menu.hide()
	_theme_scale = factor
	_tool_scroll.visible=not mobile
	var accent:=Color("#82ffcd") if mobile else F.GOLD
	_prompt.add_theme_stylebox_override("normal",glass_style(Color("#10282bf0"),accent,11))
	_prompt.add_theme_color_override("font_color",accent if mobile else PARCHMENT)
	for n: int in TOOLS.size():
		_buttons[n].custom_minimum_size = Vector2(108,108) if mobile else Vector2(70,50)
		_buttons[n].add_theme_font_size_override("font_size",20 if mobile else 15)
		_buttons[n].add_theme_constant_override("icon_max_width",36 if mobile else 26)
		_buttons[n].icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if mobile else HORIZONTAL_ALIGNMENT_LEFT
		_buttons[n].vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if mobile else VERTICAL_ALIGNMENT_CENTER
		_buttons[n].clip_text = mobile
		_buttons[n].expand_icon = mobile
		_buttons[n].accessibility_name = TOUCH_NAMES[n]
		if mobile:
			_buttons[n].add_theme_stylebox_override("normal",glass_style(Color("#0a202ad9"),Color("#8ea79a85"),6))
		else:
			_buttons[n].add_theme_stylebox_override("normal",F.box(Color("#193840e8"),Color("#667e75"),1,10))
		var key: String = keys.get(TOOLS[n],"")
		# Long controller routes remain readable in tooltips and do not imply a button exists.
		_buttons[n].text = "Menu" if key.begins_with("Start >") else ("Esc" if key == "Escape" else (key if key in ["D-down","D-up"] else (key.left(4) if key.length() > 2 else key)))
		if mobile and key in ["Bag","Gear","Craft","Build","Map","Journal","Mark menu","Pause"]:
			_buttons[n].text = TOUCH_NAMES[n]
		_buttons[n].tooltip_text = "%s  ·  %s" % [TOOLS[n].capitalize(), key]
		if TOOLS[n] == "mark":
			_mark_key_text = _buttons[n].text
			_mark_key_hint = _buttons[n].tooltip_text
	for label: Label in [_task, _text, _alert]:
		label.add_theme_font_size_override("font_size",roundi(17*factor))
	_prompt.add_theme_font_size_override("font_size",roundi(18*factor))
	_layout()
	_layout.call_deferred()

func teach(text:String)->void:
	# First-use help is brief and non-modal. Keep pending quest messages.
	if not _teaching and _toast_left>0 and _text.text!="" and _text.text!=text:
		_queue.push_front(_text.text)
	_text.text=text
	_teaching=true
	_toast_left=4.6
	_text.show()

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
	_fullness = Nutrition.level(s)
	_quick_id = Nutrition.quick_item(s)
	var preview := Nutrition.future_item(s) if _quick_id.is_empty() else _quick_id
	_meal_art = _icons.get_icon(preview if not preview.is_empty() else "stew")
	_held.accessibility_name = "Level %d, %s, %d gold. Health %s, stamina %s. Open pack." % [s.level,Stock.title(s.weapon),s.gold,Vitals.hp_text(s.hp,s.max_hp),Vitals.hp_text(s.stamina,s.max_stamina)]
	var snack := "Eat "+Stock.title(_quick_id) if not _quick_id.is_empty() else "Snack · "+Stock.title(preview) if not preview.is_empty() else "No quick snack"
	_meal.accessibility_name = "%s · %d%% full" % [snack,ceili(_fullness)]
	_meal.tooltip_text = "" if _mobile else _meal.accessibility_name
	if _buttons.size() > 6:
		var cue := mark_points_text()
		_buttons[6].text = _mark_key_text + (" +%d" % int(s.mark.get("points",0)) if not cue.is_empty() else "")
		_buttons[6].tooltip_text = _mark_key_hint + (" · %d unspent attribute points" % int(s.mark.points) if not cue.is_empty() else "")
	_heading = title
	_goal = goal
	_target = objective
	_task.visible = objective != ""
	# Keep a route instruction together with its distance, especially on a foldable.
	# Compact notices remain one line with the complete wording in their detail view.
	_task.text = objective if _mobile and Touch.compact_window() else objective.replace("   ·   via passages   ·   ","\nVia passages  ·  ")
	_prompt.visible = prompt != ""
	_prompt.text = prompt.strip_edges() if _mobile else "   " + prompt + "   "
	_prompt.accessibility_name=prompt.strip_edges()
	_alert.visible = warning != ""
	_alert.text = warning
	_toast_left -= dt
	if _toast_left <= 0.0:_teaching=false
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
		return
	if not _s:
		return
	if _compact:
		_draw_compact()
		return
	var factor := minf(_theme_scale,1.35)
	_paint_status()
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
	_frame(_region)
	_vitals.clock(self,_s,_region,_heading,factor)
	if _goal.length() > 80 and _target != "":
		var u := _goal.normalized()
		var axis := u.orthogonal()
		var pos := size*0.5 + u*90.0
		var vertices := PackedVector2Array([pos+u*13,pos-u*7+axis*9,pos-u*3,pos-u*7-axis*9])
		draw_colored_polygon(vertices,F.GOLD)
		draw_polyline(PackedVector2Array([vertices[0],vertices[1],vertices[2],vertices[3],vertices[0]]),F.INK,2)

func _paint_status() -> void:
	_frame(_status)
	_vitals.paint(self,_s,_held.get_rect(),_held_art,_meal,_fullness,_quick_id,_meal_art,progress,_compact,mark_points_text())

func _draw_compact() -> void:
	_paint_status()
	if _goal.length() > 80 and _target != "":
		var u := _goal.normalized()
		var axis := u.orthogonal()
		var pos := size*0.5 + u*90.0
		var vertices := PackedVector2Array([pos+u*13,pos-u*7+axis*9,pos-u*3,pos-u*7-axis*9])
		draw_colored_polygon(vertices,F.GOLD)
		draw_polyline(PackedVector2Array([vertices[0],vertices[1],vertices[2],vertices[3],vertices[0]]),F.INK,2)

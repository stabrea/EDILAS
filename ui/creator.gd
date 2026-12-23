extends Control
## Pilgrimage creation and wardrobe. The record changes only after an explicit commit.
const Appearance = preload("res://actors/appearance.gd")
const Stage = preload("res://ui/creator_stage.gd")
const Profiles = preload("res://ui/creator_profiles.gd")
const Touch = preload("res://ui/touch.gd")
const Icons = preload("res://icons/icons.gd")
const DISPLAY: Font = preload("res://fonts/Cinzel.ttf")
const SKY: Texture2D = preload("res://title/haven.png")
const GOLD := Color("#ffda90")
const INK := Color("#0a1925")
const MIST := Color("#b8cdcf")
const PEARL := Color("#fff1d6")
const LEVELS := ["Story","Normal","Hard"]
const CONSEQUENCE := ["Gentler foes. Reach the shrine. No gold lost.","Clear each floor. Lose 5% gold on defeat, up to 50.","Tougher foes and weather. Lose 10% gold, up to 50."]
const TABS := ["Origins","Face","Wardrobe"]
const FIELDS := [["preset","body","skin"],["hair","color","beard","accessory"],["outfit","cloak","hood","pin"]]
const NAMES := {"preset":"Starting look","body":"Build","skin":"Skin","hair":"Hair","color":"Hair color","beard":"Beard","outfit":"Outfit","cloak":"Cloak","pin":"Clasp","hood":"Hood","accessory":"Details"}

signal begin(level: int, look: Dictionary)
signal worn(look: Dictionary)
signal reroll
signal dismissed

var rows: Array[Button] = []
var look: Dictionary = {}
var stage: Stage
var level := 1
var _editing := false
var _factor := 1.0
var _tab := 0
var _seed := 0
var _slot := 0
var _still := false
var _panel: PanelContainer
var _choices: VBoxContainer
var _tabs: Array[Button] = []
var _levels: Array[Button] = []
var _seed_button: Button
var _accept: Button
var _detail: Label
var _failure: Label
var _reason := ""
var _portrait: Button
var _toolbar: HBoxContainer
var _record: Label
var _scroll: ScrollContainer
var _icons := Icons.new()
var _px := 1.0
var _target := 48.0
var _available := 0.0
var _scale := 1.0
var _needs_layout := false
var _inline := false
var _profiles: Profiles
var _card_height := 0.0
var _short := false

func _init() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_STOP

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_request_layout)

func present(initial: Dictionary, seed_value: int, slot: int, editing: bool, factor: float, reduced: bool) -> void:
	look = Appearance.normalize(initial)
	_seed = seed_value
	_slot = slot
	_editing = editing
	_factor = clampf(factor,1.0,2.0)
	_still = reduced
	level = 1
	_tab = 2 if editing else 0
	show()
	if not stage:
		stage = Stage.new()
		add_child(stage)
	stage.yaw = -0.32
	stage.zoom(false)
	stage.refresh(look,_still)
	_rebuild()

func set_seed_value(value: int) -> void:
	_seed = value
	if is_instance_valid(_seed_button):
		_seed_button.text = "↻  World" if _short else "World %d  ↻" % value
		_seed_button.accessibility_name = "Reroll world %d" % value

func _request_layout() -> void:
	queue_redraw()
	if not _needs_layout and visible and stage:
		_needs_layout = true
		_rebuild.call_deferred()

func _box(fill: Color, border: Color, radius: int = 5) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(0)
	if border.a > 0:
		box.set_border_width_all(1)
		box.border_color = border
	return box

func _paint(b: Button, active: bool, primary: bool = false) -> void:
	var fill := Color("#eac887") if primary else (Color("#244149") if active else Color("#122a36"))
	var edge := GOLD if active else Color("#3b5056")
	for state: String in ["normal","hover","pressed"]:
		var tone := fill if state=="normal" else (fill.lightened(.09) if state=="hover" else fill.darkened(.08))
		var box := _box(tone, edge if state=="normal" else GOLD)
		if b.icon:
			box.content_margin_left = 11*_scale
			box.content_margin_right = 5*_scale
		b.add_theme_stylebox_override(state,box)
	b.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,PEARL))
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,INK if primary else (GOLD if active else PEARL))

func _label(host: Control, text: String, pts: float, tint: Color = MIST, display: bool = false) -> Label:
	var l := Label.new()
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color",tint)
	if display:
		l.add_theme_font_override("font",DISPLAY)
	l.add_theme_font_size_override("font_size",roundi(pts*_scale))
	host.add_child(l)
	return l

func _button(host: Control, id: String, caption: String, pressed: Callable, active: bool = false, pts: float = 17.0) -> Button:
	var b := Button.new()
	b.set_meta("id",id)
	b.text = caption
	b.accessibility_name = caption
	b.mouse_filter = MOUSE_FILTER_PASS
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",roundi(pts*_scale))
	b.custom_minimum_size = Vector2(_target,_target)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.clip_text = true
	_paint(b,active)
	b.pressed.connect(pressed)
	rows.append(b)
	host.add_child(b)
	return b

func _row(host: Control, gap: int = 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	host.add_child(row)
	return row

func _column(host: Control, gap: int) -> VBoxContainer:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",gap)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	host.add_child(body)
	return body

func _line(host: Control) -> void:
	var rule := ColorRect.new()
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	rule.color = Color("#66583e")
	rule.custom_minimum_size.y = 1
	host.add_child(rule)

func _rebuild(density: float = 0.0) -> void:
	_needs_layout = false
	if not visible or not stage or size.x<1:
		return
	for node: Node in get_children():
		if node != stage and node != _profiles:
			remove_child(node)
			node.queue_free()
	rows.clear()
	_tabs.clear()
	_levels.clear()
	var safe := Touch.safe_bounds(size) if OS.has_feature("mobile") else Rect2(Vector2.ZERO,size)
	var window_x := DisplayServer.window_get_size().x
	_px = size.x/float(window_x) if OS.has_feature("mobile") and window_x>0 else 1.0
	if density>0:
		_px = density
	_px = minf(_px,minf(safe.size.y/226.0,safe.size.x/310.0))
	_target = ceilf(maxf(48.0*_px,46.0+10.0*(_factor-1.0)))
	_scale = _factor*0.90+0.10
	_scale = maxf(_scale,11*_px/15.0)
	var stack := safe.size.y>safe.size.x*1.08
	_short = safe.size.x/_px < 530.0
	var pad := 10.0 if _short else minf(32.0,minf(safe.size.x,safe.size.y)*0.039)
	var width := safe.size.x-2*pad if stack else clampf(654.0*_scale,safe.size.x*0.49,safe.size.x*0.575)
	if not stack:
		width = minf(width,safe.size.x-2*pad-3*_target-24)
	var ideal := 436.0+320*(_scale-1.0) if _editing else 638.0+380*(_scale-1.0)
	var space := safe.size.y*(0.54 if stack else 1.0)
	var height := minf(space-2*pad,maxf(ideal,0.68*space))
	_inline = height < (368+210*_scale if _editing else 455.0+234*_scale)
	var left := safe.end.x-width-pad
	var top := safe.end.y-height-pad if stack else safe.position.y+(safe.size.y-height)*0.5
	var photo := Rect2(safe.position,Vector2(safe.size.x if stack else left-safe.position.x,top-safe.position.y if stack else safe.size.y))
	var tool_width := minf(photo.size.x-pad,maxf(260.0*_scale,_target*3.0+24))
	var bar_y := photo.end.y-pad*0.68-_target
	_record = _label(self,"◇    RECORD  %02d    ◇"%_slot,14,GOLD)
	_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_record.position = Vector2(photo.position.x,photo.position.y+pad*.60)
	_record.size = Vector2(photo.size.x,26*_scale)
	stage.position = Vector2(photo.position.x,_record.get_rect().end.y).round()
	stage.size = Vector2(photo.size.x,maxf(8.0,bar_y-stage.position.y)).round()
	_toolbar = _row(self)
	_toolbar.position = Vector2(photo.get_center().x-tool_width*0.5,bar_y).round()
	_toolbar.size = Vector2(tool_width,_target)
	var ccw := _button(_toolbar,"turn_left","‹",stage.turn.bind(-PI/4.0),false,27)
	ccw.accessibility_name = "Turn left"
	_portrait = _button(_toolbar,"zoom","",_zoom,false,16)
	_portrait.size_flags_stretch_ratio = 2.2
	var cw := _button(_toolbar,"turn_right","›",stage.turn.bind(PI/4.0),false,27)
	cw.accessibility_name = "Turn right"
	_zoom_caption()
	_panel = PanelContainer.new()
	var frame := _box(Color("#071925fa"),Color("#b78c51"),8)
	frame.shadow_size = 16
	frame.shadow_color = Color("#00000065")
	var inner := roundi(minf(24.0,width*.04))
	frame.content_margin_left = inner
	frame.content_margin_right = inner
	frame.content_margin_top = 14
	frame.content_margin_bottom = 18
	_available = width-2*inner-14
	_panel.add_theme_stylebox_override("panel",frame)
	_panel.position = Vector2(left,top).round()
	_panel.size = Vector2(width,height).round()
	add_child(_panel)
	var content := _column(_panel,10)
	var header := _row(content)
	var heading := _label(header,"Dress your pilgrim" if _editing else "Choose your road",28,GOLD,true)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.clip_text = true
	heading.add_theme_font_size_override("font_size",mini(roundi(28*_scale),floori((_available-maxf(80*_scale,_target)-8)/10.5)))
	var cancel := _button(header,"back","Back",dismissed.emit,false,16)
	cancel.size_flags_horizontal = SIZE_SHRINK_END
	cancel.custom_minimum_size.x = maxf(80*_scale,_target)
	_line(content)
	var tabs := _row(content)
	for i: int in TABS.size():
		var t := _button(tabs,"tab:%d"%i,TABS[i],_change_tab.bind(i),_tab==i)
		t.add_theme_font_size_override("font_size",mini(roundi(17*_scale),floori(_available/17)))
		_tabs.append(t)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	content.add_child(_scroll)
	var mid := _column(_scroll,12)
	_failure = _label(mid,"",16,Color("#ffbb93"))
	_failure.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_failure.hide()
	_choices = _column(mid,10)
	_card_height = clampf(height-120.0-6.0*_target-95.0*_scale,76.0*_scale,145.0*_scale)
	_refresh_choices()
	if not _editing:
		_line(mid)
		var levels: HBoxContainer
		if _available-3*_target>=113*_scale+24.0:
			levels = _row(mid)
			var label := _label(levels,"Difficulty",16,GOLD)
			label.custom_minimum_size.x = minf(113*_scale,_available*0.205)
		else:
			_label(mid,"Difficulty",18,GOLD,true)
			levels = _row(mid)
		for i: int in 3:
			var b := _button(levels,"difficulty:%d"%i,LEVELS[i],activate_difficulty.bind(i),level==i)
			if _available>515*_scale:
				b.icon = _icons.get_icon(["heart","shield","sword"][i])
				b.add_theme_constant_override("icon_max_width",roundi(25*_scale))
				b.add_theme_constant_override("h_separation",6)
			_levels.append(b)
		_detail = _label(mid,"",16)
		_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line(content)
	var commit := _row(content,12)
	if not _editing:
		_seed_button = _button(commit,"reroll","",reroll.emit,false,15)
		_seed_button.size_flags_stretch_ratio = 0.85
		set_seed_value(_seed)
	var caption := "Wear this look" if _editing else ("Begin" if _short else "Begin pilgrimage")
	_accept = _button(commit,"accept",caption,_commit,true,19)
	_accept.add_theme_font_override("font",DISPLAY)
	_accept.size_flags_stretch_ratio = 1.15
	_accept.custom_minimum_size.y = maxf(_target,57*_scale)
	_paint(_accept,true,true)
	activate_difficulty(level)
	if not _reason.is_empty():
		save_failed(_reason)
	_focus_commit.call_deferred()

func _focus_commit() -> void:
	if is_instance_valid(_accept) and _accept.is_visible_in_tree():
		_accept.grab_focus()

func _change_tab(index: int) -> void:
	_tab = index
	for i: int in _tabs.size():
		_paint(_tabs[i],i==index)
	_scroll.scroll_vertical = 0
	stage.zoom(index==1)
	_zoom_caption()
	_refresh_choices()

func _zoom() -> void:
	stage.zoom(not stage.is_zoomed)
	_zoom_caption()

func _zoom_caption() -> void:
	_portrait.text = ("Full" if _short else "Full view") if stage.is_zoomed else ("Face" if _short else "Portrait")
	_portrait.accessibility_name = _portrait.text

func _refresh_choices() -> void:
	for b: Button in rows.duplicate():
		if _choices.is_ancestor_of(b):
			rows.erase(b)
	for old: Node in _choices.get_children():
		_choices.remove_child(old)
		old.queue_free()
	for key: String in FIELDS[_tab]:
		_group(key)

func _group(key: String) -> void:
	var preset := key=="preset"
	var options: Array = Appearance.OPTIONS["outfit" if preset else key]
	var colors: Array = Appearance.SWATCHES.get(key,[])
	var selected := int(look.outfit) if preset else int(look[key])
	if preset:
		_presets(options,selected)
		return
	var total := options.size()
	var label_width := minf(113*_scale,_available*0.205)
	var use_inline := (_inline or _tab==0) and (_available-label_width-8)>total*(_target+8)
	var header := _row(_choices)
	var title := _label(header,NAMES[key],16)
	if use_inline:
		title.custom_minimum_size.x = label_width
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		if not colors.is_empty():
			_label(header,options[selected],16,GOLD)
	var area := _available-label_width-8 if use_inline else _available
	var available := floori((area+8.0)/(_target+8.0))
	var columns := total if available>=total else ceili(total/2.0)
	var bar: HBoxContainer
	for i: int in total:
		if i%columns==0:
			bar = header if use_inline else _row(_choices)
		var caption := str(options[i])
		var b := _button(bar,key+":"+str(i),caption,_apply_choice.bind(key,i),i==selected,16)
		b.accessibility_name = "%s · %s"%[NAMES[key],caption]
		if not colors.is_empty() and key!="pin":
			b.text = ""
			b.draw.connect(_swatch.bind(b,colors[i],i==selected))
		else:
			var room := (area-(columns-1)*8)/columns-9
			var px := b.get_theme_font_size("font_size")
			var measured := b.get_theme_default_font().get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			b.add_theme_font_size_override("font_size",maxi(10,floori(px*minf(1.0,room/maxf(1.0,measured)))))

func _presets(names: Array, selected: int) -> void:
	if not _profiles:
		_profiles = Profiles.new()
		add_child(_profiles)
	var cards := _row(_choices)
	for i: int in names.size():
		if i == 2 and _available<4*_target+24:
			cards = _row(_choices)
		var entry := _button(cards,"preset:"+str(i),"",_apply_choice.bind("preset",i),i==selected)
		entry.accessibility_name = str(names[i])+" starting look"
		entry.custom_minimum_size.y = maxf(_target,_card_height)
		var portrait := TextureRect.new()
		portrait.texture = _profiles.portrait(i)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture_filter = TEXTURE_FILTER_LINEAR
		portrait.mouse_filter = MOUSE_FILTER_IGNORE
		entry.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		portrait.offset_top = 3.0
		portrait.offset_bottom = -30*_scale
		var label := _label(entry,names[i],16,GOLD if i==selected else PEARL)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		label.offset_top = -30*_scale
		label.offset_bottom = -3

func _swatch(b: Button, color: Color, selected: bool) -> void:
	var rect := Rect2(Vector2.ZERO,b.size).grow(-7)
	b.draw_rect(rect,color)
	if selected:
		var center := rect.get_center()
		var ink := Color("#fff8e1") if color.get_luminance()<0.42 else INK
		var r := minf(rect.size.y,rect.size.x)*0.23
		b.draw_polyline(PackedVector2Array([center+Vector2(-r,0),center+Vector2(-r*.26,r*.65),center+Vector2(r,-r*.66)]),ink,3.0,true)

func _apply_choice(key: String, index: int) -> void:
	if key == "preset":
		look = Appearance.preset(index)
	else:
		look[key] = index
		if key in ["hair","color","accessory"]:
			look.hood = 1
	stage.refresh(look,_still)
	var offset := _scroll.scroll_vertical
	_refresh_choices()
	_scroll.scroll_vertical = offset
	for b: Button in rows:
		if b.get_meta("id","")==key+":"+str(index):
			b.grab_focus()
			break

func activate_difficulty(value: int) -> void:
	level = clampi(value,0,2)
	if _editing:
		_accept.set_meta("id","wear_style")
		return
	for i: int in _levels.size():
		_paint(_levels[i],i==level)
	_detail.text = CONSEQUENCE[level]
	_accept.set_meta("id","begin:%d"%level)

func save_failed(reason: String) -> void:
	_reason = reason if reason else "Check available storage."
	_failure.text = "Couldn’t save. " + _reason
	_failure.show()
	_scroll.scroll_vertical = 0
	_accept.text = "Retry"
	_accept.accessibility_name = "Retry saving. " + _reason

func _commit() -> void:
	if _editing:
		worn.emit(look.duplicate())
	else:
		begin.emit(level,look.duplicate())

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_Q: stage.turn(-PI/4)
		KEY_E: stage.turn(PI/4)
		KEY_Z: _zoom()
		KEY_1,KEY_2,KEY_3:
			if not _editing:
				activate_difficulty(event.keycode-KEY_1)
		_: return
	get_viewport().set_input_as_handled()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#06121c"))
	draw_texture_rect(SKY,Rect2(Vector2.ZERO,size),false,Color("#b5ced2c9"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#04121aa1"))

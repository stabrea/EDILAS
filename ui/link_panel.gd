extends Control
## This screen never opens a socket. Network work belongs to the game controller.
signal host_requested(address: String)
signal join_requested(address: String, code: String)
signal resume_requested
signal disconnect_requested
signal dismissed

const Icons = preload("res://icons/icons.gd")
const Touch = preload("res://ui/touch.gd")
const DISPLAY: Font = preload("res://fonts/Cinzel.ttf")
const GOLD := Color("#ffdc96")
const LIGHT := Color("#ffefd0")
const MINT := Color("#93e0cc")
const MIST := Color("#b6cdd5")
const INK := Color("#0b1c27")
const WARNING := "Unencrypted. Only use a trusted local network. Never share your code publicly."
const Radar = preload("res://multiplayer/link_radar.gd")
const Link = preload("res://multiplayer/link.gd")

var rows: Array[Button] = []
var back: Button
var scroll: ScrollContainer
var radar: Control
var address: LineEdit
var code: LineEdit
var picker: OptionButton
var submit: Button
var notice: Label
var _card: PanelContainer
var _body: VBoxContainer
var _link: Object
var _icons := Icons.new()
var _mode := "idle"
var _identity := ""
var _status := ""
var _scale := 1.0
var _focus_serial := 0
var _pending := false

func _init() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_STOP

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_place)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#020811a8"))

func present(link: Object, factor: float = 1.0) -> void:
	_link = link
	_scale = clampf(factor,1.0,2.0)
	_identity = _state()
	_mode = _identity
	show()
	_rebuild()

func _state() -> String:
	if not _link.active: return "idle"
	if _link.hosting: return "playing" if _link.linked else "host"
	return "guest" if _link.linked else "joining"

func guest_controls() -> bool:
	return is_visible_in_tree() and is_instance_valid(_link) and _state()=="guest"

func refresh() -> void:
	if not visible or not is_instance_valid(_link): return
	var state := _state()
	if state!=_identity:
		_identity = state
		_mode = state
		_rebuild()
	if _status!=str(_link.status):
		_status = str(_link.status)
		notice.text = _status
		notice.visible = not _status.is_empty()
	if is_instance_valid(radar):
		radar.call("sync",_link.radar)

func close() -> void:
	_clear()
	_link = null
	hide()

func _clear() -> void:
	_focus_serial+=1
	if is_instance_valid(code):
		code.clear()
	if is_instance_valid(_card):
		remove_child(_card)
		_card.queue_free()
	_card = null
	address = null
	code = null
	picker = null
	submit = null
	radar = null
	_pending = false
	rows.clear()

func _place() -> void:
	if not is_instance_valid(_card): return
	var safe := Touch.safe_bounds(size)
	var span := (safe.size-Vector2.ONE*36).min(Vector2(616*minf(_scale,1.47),560*_scale))
	_card.position = (safe.get_center()-span*0.5).round()
	_card.size = span.floor()

static func _box(fill: Color, edge: Color, padding: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(padding)
	return style

func _label(parent: Control, value: String, tint: Color, pts := 17) -> Label:
	var l := Label.new()
	l.text = value
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",roundi(pts*_scale))
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _button(parent: Control, title: String, glyph: String, fn: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = title
	b.accessibility_name = title
	b.mouse_filter = MOUSE_FILTER_PASS
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(76*_scale,maxf(48,36*_scale))
	b.clip_text = true
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.icon = _icons.get_icon(glyph)
	b.add_theme_constant_override("icon_max_width",roundi(28*_scale))
	b.add_theme_constant_override("h_separation",10)
	b.add_theme_font_size_override("font_size",roundi(17*_scale))
	b.add_theme_stylebox_override("normal",_box(GOLD if primary else Color("#153440"),GOLD if primary else Color("#537379"),6))
	b.add_theme_stylebox_override("hover",_box(Color("#ffecbc") if primary else Color("#285056"),GOLD,6))
	b.add_theme_stylebox_override("pressed",_box(Color("#dcaa63") if primary else Color("#3b4952"),LIGHT,6))
	var focus := _box(Color.TRANSPARENT,LIGHT)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	for k: String in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(k,INK if primary else LIGHT)
	b.pressed.connect(fn)
	rows.append(b)
	parent.add_child(b)
	return b

func _edit(parent: Control, title: String, hint: String, length: int) -> LineEdit:
	var field := LineEdit.new()
	field.accessibility_name = title
	field.placeholder_text = hint
	field.max_length = length
	field.context_menu_enabled = true
	field.custom_minimum_size.y = maxf(48,38*_scale)
	field.add_theme_font_size_override("font_size",roundi(19*_scale))
	field.add_theme_stylebox_override("normal",_box(Color("#051521"),Color("#40656a"),9))
	field.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,GOLD,9))
	field.text_changed.connect(_edited)
	parent.add_child(field)
	return field

func _rebuild() -> void:
	_clear()
	_card = PanelContainer.new()
	add_child(_card)
	var frame := _box(Color("#081b27fa"),Color("#b08b55"),21)
	frame.shadow_size=14
	frame.shadow_color=Color("#02080c95")
	_card.add_theme_stylebox_override("panel",frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	_card.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",14)
	column.add_child(header)
	var lamp := TextureRect.new()
	lamp.texture = _icons.get_icon("lantern")
	lamp.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	lamp.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lamp.texture_filter=TEXTURE_FILTER_NEAREST
	lamp.custom_minimum_size = Vector2.ONE*44
	header.add_child(lamp)
	var title := _label(header,"Lantern link",GOLD,26)
	title.add_theme_font_override("font",DISPLAY)
	title.add_theme_font_size_override("font_size",roundi(27*minf(_scale,1.4)))
	back = _button(header,"Back","",_back)
	back.name="Back"
	back.size_flags_horizontal = SIZE_SHRINK_END
	var warning := _label(column,WARNING,Color("#ffce9d"),15)
	warning.name = "LocalWarning"
	warning.add_theme_stylebox_override("normal",_box(Color("#332722"),Color("#76573c"),9))
	notice = _label(column,str(_link.status),MINT,16)
	_status = str(_link.status)
	notice.visible = not _status.is_empty()
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.follow_focus=true
	column.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal=SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation",10)
	scroll.add_child(_body)
	var focus: Control = back
	match _mode:
		"idle":
			_label(_body,"Play together on two computers",LIGHT,21)
			_label(_body,"One player explores. The other guides a lantern spirit from a radar screen. Only the host keeps the world and its rewards.",MIST)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation",12)
			_body.add_child(row)
			focus = _button(row,"Host","campfire",_choose.bind("offer"),true)
			_button(row,"Join","waystone",_choose.bind("request"))
		"offer":
			_label(_body,"Choose the address of your private network.",LIGHT)
			picker=OptionButton.new()
			picker.accessibility_name="Local address"
			picker.add_theme_font_size_override("font_size",roundi(18*_scale))
			picker.custom_minimum_size.y=maxf(48,38*_scale)
			_body.add_child(picker)
			var choices: Array = Link.addresses() if _link is Link else _link.addresses()
			for ip: String in choices:
				if Link.private_ip(ip):
					picker.add_item(ip)
			if picker.item_count==0:
				picker.add_item("No private address")
				picker.disabled=true
			_label(_body,"Start hosting opens TCP port 49736 on this address. Share the address and six-digit code with your partner.",MIST)
			submit = _button(_body,"Start hosting","lantern",_host,true)
			submit.disabled=picker.disabled
			focus = picker if not picker.disabled else back
			_button(_body,"Refresh addresses","return",_choose.bind("offer"))
		"request":
			_label(_body,"Host address",LIGHT)
			address = _edit(_body,"Host IPv4 address","192.168.1.12",15)
			_label(_body,"Six-digit code",LIGHT)
			code = _edit(_body,"Six-digit host code","000000",6)
			code.secret = true
			code.context_menu_enabled = false
			submit = _button(_body,"Join host","waystone",_join,true)
			submit.disabled = true
			focus=address
		"host","playing":
			if _mode=="host":
				_label(_body,"Share privately",LIGHT,20)
				_label(_body,str(_link.address)+"   ·   "+str(_link.code),GOLD,24)
			else:
				_label(_body,"Your companion is here",LIGHT,20)
			_label(_body,"Resume to start moving. The link stays open until you disconnect.",MIST)
			focus=_button(_body,"Resume","play",resume_requested.emit,true)
			_button(_body,"Disconnect","return",disconnect_requested.emit)
		"joining":
			_label(_body,"Waiting for the host on "+str(_link.address),LIGHT)
			focus=_button(_body,"Cancel connection","return",disconnect_requested.emit)
		"guest":
			_label(_body,"WASD   Move      F   Cast      V   Mend",LIGHT)
			radar = Radar.new()
			radar.custom_minimum_size = Vector2(248,205)
			radar.size_flags_vertical = SIZE_EXPAND_FILL
			_body.add_child(radar)
			radar.call("sync",_link.radar)
			_label(_body,"Release controls when the host resumes. Leaving disconnects.",MIST,15)
			_button(_body,"Disconnect","return",disconnect_requested.emit)
	_card.minimum_size_changed.connect(_place)
	_place()
	_place.call_deferred()
	_focus_after.call_deferred(focus,_focus_serial)

func _focus_after(c: Control, stamp: int) -> void:
	if stamp==_focus_serial and is_visible_in_tree() and is_instance_valid(c):
		c.grab_focus()
		if _mode=="guest": scroll.scroll_vertical=0

func _choose(mode: String) -> void:
	_mode = mode
	_rebuild()

func _back() -> void:
	if _mode in ["request","offer"] and not _link.active:
		_choose("idle")
	else:
		dismissed.emit()

static func _valid_code(value: String) -> bool:
	return value.length()==6 and value.is_valid_int() and int(value)>=100000 and str(int(value))==value

func _edited(_value: String) -> void:
	submit.disabled = not Link.private_ip(address.text) or not _valid_code(code.text)

func _host() -> void:
	if not visible or _pending or _link.active or _mode!="offer" or picker.disabled or picker.selected<0: return
	var ip := picker.get_item_text(picker.selected)
	if not Link.private_ip(ip): return
	_pending=true
	host_requested.emit(ip)
	_unlock.call_deferred()

func _join() -> void:
	if not visible or _pending or _link.active or _mode!="request": return
	if not Link.private_ip(address.text) or not _valid_code(code.text): return
	_pending=true
	join_requested.emit(address.text,code.text)
	_unlock.call_deferred()

func _unlock() -> void:
	_pending=false

func shortcut(event: InputEvent) -> bool:
	if not is_visible_in_tree(): return false
	if is_instance_valid(picker) and picker.get_popup().visible: return false
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ed_pause"):
		_back()
		return true
	if event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		scroll.scroll_vertical += roundi(scroll.size.y*0.7) * (1 if event.keycode==KEY_PAGEDOWN else -1)
		return true
	return false

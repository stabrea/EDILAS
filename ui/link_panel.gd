extends Control
## This screen never opens a socket. Network work belongs to the game controller.
signal host_requested(address: String)
signal join_requested(address: String, code: String)
signal relay_requested(server: String, offer: bool, ticket: String)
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
const REMOTE := "Private relay · The server can see the radar and controls. Only use a server you trust."
const WARNING := "Unencrypted. Only use a trusted local network. Never share your code publicly."
const LanternPad = preload("res://ui/lantern_pad.gd")
const Controls = preload("res://ui/controls.gd")
const Link = preload("res://multiplayer/link.gd")

var rows: Array[Button] = []
var back: Button
var scroll: ScrollContainer
var radar: Control
var pad: LanternPad
var _controls: Controls
var _hint: Label
var _touch := false
var _gamepad := false
var _visitor := false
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
var _expiry: Label
var _copy: Button
var _seconds := -1

func _init() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_STOP

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_place)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_IN] and _link is Link:
		_link.guest_focus(what==NOTIFICATION_WM_WINDOW_FOCUS_IN)
		if is_instance_valid(pad): refresh()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#020811a8"))

func present(link: Object, factor: float = 1.0, controls: Controls = null, visitor: bool = false) -> void:
	_visitor = visitor
	_controls = controls
	_touch = controls.touch if controls else OS.has_feature("mobile")
	_gamepad = controls.gamepad if controls else false
	_link = link
	_scale = clampf(factor,1.0,2.0)
	_identity = _state()
	_mode = _identity
	show()
	_rebuild()

func _using_relay() -> bool:
	return _link is Link and _link.route!=null

func _relay_form()->Control:
	var hosting:=_mode=="share_online"
	if not hosting:_add_paste()
	_label(_body,"Your relay server",LIGHT)
	address=_edit(_body,"Relay domain","play.example.org",253)
	address.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_URL
	if not hosting:
		_label(_body,"One-time invitation",LIGHT)
		code=_edit(_body,"Private invite","Paste the host’s 32-character key",32)
		code.secret=true
	_label(_body,"Use the same server as your friend. EDILAS does not provide a public relay.",MIST,16)
	submit=_button(_body,"Create invite" if hosting else "Join via relay","lantern",_remote,true)
	submit.disabled=true
	return address

func _valid_relay()->bool:
	return is_instance_valid(address) and Link.Route.valid_domain(address.text.strip_edges().to_lower()) and (_mode=="share_online" or (is_instance_valid(code) and Link.Route.valid_ticket(code.text.strip_edges().to_lower())))

func _remote()->void:
	if _visitor and _mode!="join_online":return
	if not visible or _pending or _link.active or not _mode in ["share_online","join_online"] or not _valid_relay():return
	_pending=true
	var offer:=_mode=="share_online"
	var invite:="" if offer else code.text.strip_edges().to_lower()
	if is_instance_valid(code):code.clear()
	relay_requested.emit(address.text.strip_edges().to_lower(),offer,invite)
	_unlock.call_deferred()

# Plain text invitations are deliberately inert. Only a user pressing
# Paste reads the clipboard. Only a separate Join submits a reviewed form.
static func parse_invitation(value: String, relay: bool) -> Dictionary:
	if value.length()>320:return {}
	var fields := value.strip_edges().split(" ",false)
	if fields.size()!=4 or fields[0]!="EDILAS":return {}
	var server := fields[2].to_lower()
	var ticket := fields[3].to_lower()
	if relay:
		if fields[1]!="RELAY" or not Link.Route.valid_domain(server) or not Link.Route.valid_ticket(ticket):return {}
	elif fields[1]!="LAN" or not Link.private_ip(server) or not _valid_code(ticket):return {}
	return {"server":server,"ticket":ticket}

func _invitation() -> String:
	if not visible or _mode!="host" or not _link is Link or _link.invitation_seconds()<=0:return ""
	var relay := _using_relay()
	var value := "EDILAS %s %s %s"%["RELAY" if relay else "LAN",_link.address,_link.code]
	return "" if parse_invitation(value,relay).is_empty() else value

func _copy_ticket() -> void:
	var value := _invitation()
	if value.is_empty() or not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):return
	DisplayServer.clipboard_set(value)
	notice.text="Address and code copied. Share privately."
	notice.show()

func _add_paste() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_button(_body,"Paste invitation","book",_paste)

func _paste() -> void:
	if visible and _mode in ["request","join_online"] and not _link.active and DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_fill_invitation(DisplayServer.clipboard_get())

func _fill_invitation(value: String) -> bool:
	if not visible or _pending or _mode not in ["request","join_online"] or _link.active:return false
	var relay := _mode=="join_online"
	var pair := parse_invitation(value,relay)
	notice.show()
	if pair.is_empty():
		notice.text="Use a full %s invitation."%("relay" if relay else "LAN")
		return false
	address.text=pair.server
	code.text=pair.ticket
	_edited("")
	notice.text="Check the %s before joining."%("server" if relay else "address")
	scroll.scroll_vertical=0
	return not submit.disabled

func _clock() -> void:
	if not is_instance_valid(_expiry) or not _link is Link:return
	var left: int = _link.invitation_seconds()
	if left==_seconds:return
	_seconds=left
	_expiry.text="Expires in %d:%02d"%[left/60,left%60] if left else "Invitation expired"
	if is_instance_valid(_copy):_copy.disabled=left<=0

func _state() -> String:
	if _using_relay() and _link.hosting and not _link.linked and _link.code=="":return "waiting_relay"
	if not _link.active: return "idle"
	if _link.hosting: return "playing" if _link.linked else "host"
	return "guest" if _link.linked else "joining"

func guest_controls() -> bool:
	return is_visible_in_tree() and is_instance_valid(_link) and _state()=="guest"

func touch_axis() -> Vector2:
	return pad.axis() if guest_controls() and is_instance_valid(pad) else Vector2.ZERO

func touch_buttons() -> int:
	return pad.buttons() if guest_controls() and is_instance_valid(pad) else 0

func release_touch() -> void:
	if is_instance_valid(pad): pad.release_all()

func _sync_pad() -> void:
	pad.sync(_link.radar,_link is Link and _link.stalled,_link is Link and _link.release_required)

func refresh() -> void:
	if not visible or not is_instance_valid(_link): return
	var state := _state()
	if state!=_identity:
		_identity = state
		_mode = state
		_rebuild()
	_clock()
	if _status!=str(_link.status):
		_status = str(_link.status)
		notice.text = _status
		notice.visible = not _status.is_empty()
	if is_instance_valid(pad):
		_sync_pad()

func close() -> void:
	_clear()
	_link = null
	_controls = null
	hide()

func _clear() -> void:
	release_touch()
	pad = null
	_hint = null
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
	_expiry = null
	_copy = null
	_seconds = -1
	rows.clear()

func _place() -> void:
	if not is_instance_valid(_card): return
	var safe := Touch.safe_bounds(size)
	var span := (safe.size-Vector2.ONE*minf(36.0,safe.size.y*0.07)).min(Vector2(616*minf(_scale,1.47),560*_scale)*_pixel_ratio())
	if is_instance_valid(pad):
		var ratio := _pixel_ratio()
		span = (safe.size-Vector2.ONE*10*ratio).min(Vector2(1280,860)*ratio)
		pad.configure(ratio,_scale)
		scroll.custom_minimum_size.y = maxf(48.0*ratio,minf(span.y*0.26,100*ratio*_scale))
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
	l.add_theme_font_size_override("font_size",roundi(pts*maxf(_scale,_pixel_ratio())))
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
	b.custom_minimum_size = Vector2(76*maxf(_scale,_pixel_ratio()),maxf(48*_pixel_ratio(),36*_scale))
	b.clip_text = true
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.icon = _icons.get_icon(glyph)
	b.add_theme_constant_override("icon_max_width",roundi(28*maxf(_scale,_pixel_ratio())))
	b.add_theme_constant_override("h_separation",10)
	b.add_theme_font_size_override("font_size",roundi(17*maxf(_scale,_pixel_ratio())))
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
	field.custom_minimum_size.y = maxf(48*_pixel_ratio(),38*_scale)
	field.add_theme_font_size_override("font_size",roundi(19*maxf(_scale,_pixel_ratio())))
	field.add_theme_stylebox_override("normal",_box(Color("#051521"),Color("#40656a"),9))
	field.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,GOLD,9))
	field.text_changed.connect(_edited)
	parent.add_child(field)
	return field

func _pixel_ratio() -> float:
	if not OS.has_feature("mobile"): return 1.0
	var window := DisplayServer.window_get_size()
	return maxf(1.0,size.x/maxf(1.0,window.x))

func _instructions() -> void:
	if not is_instance_valid(_hint): return
	if _touch:
		_hint.text = "Drag to steer  ·  Hold Cast  ·  Tap Mend"
	elif _gamepad:
		_hint.text = "Stick to steer  ·  X to cast  ·  LB to mend"
	else:
		var keys: Dictionary = _controls.keys if _controls else Controls.DEFAULTS
		var names := PackedStringArray()
		for id: String in ["up","left","down","right","attack","guard"]:
			names.append(OS.get_keycode_string(keys[id]))
		_hint.text = "%s %s %s %s   Move      %s   Cast      %s   Mend"%Array(names)

func _guest(column: VBoxContainer) -> void:
	var ratio := _pixel_ratio()
	var top := HBoxContainer.new()
	column.add_child(top)
	top.add_theme_constant_override("separation",roundi(8*ratio))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_status = str(_link.status)
	notice = _label(_body,_status,MINT,16)
	notice.visible = not _status.is_empty()
	_hint = _label(_body,"",LIGHT,16)
	_instructions()
	var warning := _label(_body,"Relay session · Host owns the save" if _using_relay() else "Unencrypted  ·  Use a trusted local network",Color("#ffce9d"),14)
	warning.name = "LocalWarning"
	for label: Label in [notice,_hint,warning]:
		var pts := 13 if label==warning else 16
		label.add_theme_font_size_override("font_size",roundi(pts*maxf(_scale,ratio)))
	back = _button(top,"Leave","return",_back)
	back.name = "Back"
	back.accessibility_name = "Leave the lantern link and disconnect"
	back.custom_minimum_size = Vector2(94,48)*maxf(_scale,ratio)
	back.size_flags_horizontal = SIZE_SHRINK_END
	back.size_flags_vertical = SIZE_SHRINK_CENTER
	pad = LanternPad.new()
	column.add_child(pad)
	radar = pad.radar
	pad.radar.configure(_controls.reduced if _controls else false,_controls.high_contrast if _controls else false,_scale)
	_sync_pad()
	_place()
	_place.call_deferred()
	_focus_after.call_deferred(back,_focus_serial)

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
	if _mode=="guest":
		frame.set_content_margin_all(8)
		column.add_theme_constant_override("separation",6)
		_guest(column)
		return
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
	var title := _label(header,"Join a friend" if _visitor else "Lantern link",GOLD,26)
	title.add_theme_font_override("font",DISPLAY)
	title.add_theme_font_size_override("font_size",roundi(24*maxf(minf(_scale,1.4),_pixel_ratio())))
	back = _button(header,"Back","",_back)
	back.name="Back"
	back.size_flags_horizontal = SIZE_SHRINK_END
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.follow_focus=true
	column.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal=SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation",10)
	scroll.add_child(_body)
	var advice := REMOTE if _using_relay() or _mode in ["relay","share_online","join_online"] else WARNING
	if _visitor and _mode=="idle":
		advice = "Unencrypted on LAN. Use a trusted local network or a private relay you trust."
	var warning := _label(_body,advice,Color("#ffce9d"),15)
	warning.name = "LocalWarning"
	warning.add_theme_stylebox_override("normal",_box(Color("#332722"),Color("#76573c"),9))
	notice = _label(_body,str(_link.status),MINT,16)
	_status = str(_link.status)
	notice.visible = not _status.is_empty()
	var focus: Control = back
	match _mode:
		"idle":
			if _visitor:
				_label(_body,"Guide the lantern",LIGHT,21)
				_label(_body,"Cast at nearby enemies and mend your friend. Only the host saves the journey and its rewards.",MIST)
				focus = _button(_body,"Join on this network","waystone",_choose.bind("request"),true)
				_button(_body,"Join via relay","lantern",_choose.bind("join_online"))
			else:
				_label(_body,"Play together on two devices",LIGHT,21)
				_label(_body,"One player explores. The other guides a lantern spirit from a local survey. Only the host keeps the world and its rewards.",MIST)
				var row: BoxContainer = VBoxContainer.new() if Touch.safe_bounds(size).size.x<200*maxf(_scale,_pixel_ratio()) else HBoxContainer.new()
				row.add_theme_constant_override("separation",12)
				_body.add_child(row)
				focus = _button(row,"Host","campfire",_choose.bind("offer"),true)
				_button(row,"Join","waystone",_choose.bind("request"))
				_button(_body,"Use a private relay","lantern",_choose.bind("relay"))
		"relay":
			_label(_body,"Play across networks",LIGHT,21)
			_label(_body,"Both devices connect to the same relay over an encrypted connection. Each invitation works once. No save file is sent.",MIST,16)
			focus=_button(_body,"Host via relay","campfire",_choose.bind("share_online"),true)
			_button(_body,"Join via relay","waystone",_choose.bind("join_online"))
		"share_online","join_online":
			focus=_relay_form()
		"waiting_relay":
			_label(_body,"Waiting for an invitation…",LIGHT)
			focus=_button(_body,"Cancel","return",disconnect_requested.emit)
		"offer":
			_label(_body,"Choose the address of your private network.",LIGHT)
			picker=OptionButton.new()
			picker.accessibility_name="Local address"
			picker.add_theme_font_size_override("font_size",roundi(18*maxf(_scale,_pixel_ratio())))
			picker.custom_minimum_size.y=maxf(48*_pixel_ratio(),38*_scale)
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
			_add_paste()
			_label(_body,"Host address",LIGHT)
			address = _edit(_body,"Host IPv4 address","192.168.1.12",15)
			_label(_body,"Six-digit code",LIGHT)
			code = _edit(_body,"Six-digit host code","000000",6)
			code.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
			code.secret = true
			code.context_menu_enabled = false
			submit = _button(_body,"Join host","waystone",_join,true)
			submit.disabled = true
			focus=address
		"host","playing":
			if _mode=="host":
				_label(_body,"Share privately",LIGHT,20)
				if _using_relay():
					_label(_body,str(_link.address),LIGHT,17)
					_label(_body,str(_link.code),GOLD,18)
				else:
					_label(_body,str(_link.address)+"   ·   "+str(_link.code),GOLD,24)
				if _link is Link:
					_expiry=_label(_body,"",MINT,17)
					if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
						_copy=_button(_body,"Copy invitation","book",_copy_ticket)
					_clock()
			else:
				_label(_body,"Your companion is here",LIGHT,20)
			_label(_body,"Resume to start moving. The link stays open until you disconnect.",MIST)
			focus=_button(_body,"Resume","play",resume_requested.emit,true)
			_button(_body,"Disconnect","return",disconnect_requested.emit)
		"joining":
			_label(_body,"Waiting for the host on "+str(_link.address),LIGHT)
			focus=_button(_body,"Cancel connection","return",disconnect_requested.emit)
	_card.minimum_size_changed.connect(_place)
	_place()
	_place.call_deferred()
	_focus_after.call_deferred(focus,_focus_serial)

func _focus_after(c: Control, stamp: int) -> void:
	if stamp==_focus_serial and is_visible_in_tree() and is_instance_valid(c):
		c.grab_focus()
		if _mode=="guest" or _touch: scroll.scroll_vertical=0

func _choose(mode: String) -> void:
	if _visitor and mode not in ["idle","request","join_online"]: return
	_mode = mode
	_rebuild()

func _back() -> void:
	release_touch()
	if _mode in ["share_online","join_online"] and not _link.active:
		_choose("idle" if _visitor else "relay")
	elif _mode in ["request","offer","relay"] and not _link.active:
		_choose("idle")
	else:
		dismissed.emit()

static func _valid_code(value: String) -> bool:
	return value.length()==6 and value.is_valid_int() and int(value)>=100000 and str(int(value))==value

func _edited(_value: String) -> void:
	if not is_instance_valid(submit):return
	if _mode in ["share_online","join_online"]:
		submit.disabled=not _valid_relay()
		return
	submit.disabled = not Link.private_ip(address.text) or not _valid_code(code.text)

func _host() -> void:
	if _visitor or not visible or _pending or _link.active or _mode!="offer" or picker.disabled or picker.selected<0: return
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
	if is_instance_valid(pad):
		if event.is_pressed() and (event is InputEventScreenTouch or event is InputEventKey or event is InputEventJoypadButton):
			var touch := event is InputEventScreenTouch
			var joy := event is InputEventJoypadButton
			if touch!=_touch or joy!=_gamepad:
				_touch = touch
				_gamepad = joy
				_instructions()
		if pad.handle(event):return true
	if is_instance_valid(picker) and picker.get_popup().visible: return false
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ed_pause"):
		_back()
		return true
	if event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		scroll.scroll_vertical += roundi(scroll.size.y*0.7) * (1 if event.keycode==KEY_PAGEDOWN else -1)
		return true
	return false

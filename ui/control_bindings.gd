extends RefCounted
## The settings shell owns navigation. This page only builds bindings for the active device.
const GOLD := Color("#ffda90")
const PAPER := Color("#fff1d5")
const MIST := Color("#c1d2d2")
const GROUPS := {
	"Explore":["interact","next","map","inventory","journal"],
	"Combat":["attack","heavy","guard","dodge","switch","imprint"],
	"Pilgrimage":["gear","craft","build","mark","settlement","quick"]
}
const LABELS := {
	"up":"Up and jump in duels","left":"Left","down":"Down","right":"Right",
	"attack":"Attack","heavy":"Heavy attack","guard":"Guard / parry","dodge":"Dodge",
	"switch":"Switch weapon","imprint":"Imprint / rotate","interact":"Talk, gather or use",
	"next":"Next target","inventory":"Pack","gear":"Equipment","mark":"The Mark","quick":"Save"
}
const MOUSE := {"attack":"Left click","guard":"Right click","interact":"Left click"}

static func build(panel: PanelContainer, data: Dictionary) -> void:
	if data.device != "Keyboard & mouse":
		_device(panel,data)
		return
	var keys := {}
	for entry: Dictionary in data.rows:
		if entry.has("action"):
			keys[entry.action] = entry.key
	_heading(panel,data.device)
	_hint(panel,"Choose a key to change it. Assigned keys swap.")
	_movement(panel,keys)
	for group: String in GROUPS:
		_heading(panel,group)
		for action: String in GROUPS[group]:
			var b := _bind(panel,action,keys[action])
			_pair(panel,LABELS.get(action,action.capitalize()),keys[action],b,MOUSE.get(action,""))
	_pair(panel,"Pause / back","Esc")
	_heading(panel,"Camera")
	_pair(panel,"Turn and tilt","Middle drag")
	_pair(panel,"Zoom","Mouse wheel")
	_pair(panel,"Reset view","Middle double-click" if keys.values().has("Home") else "Home")
	var reset: Button = panel._button("Restore default keys",16)
	reset.set_meta("id","reset_keys")
	reset.accessibility_description = "Press twice to reset keyboard bindings."
	reset.toggle_mode = true
	reset.toggled.connect(func(armed: bool) -> void:
		reset.text = "Confirm reset" if armed else "Restore default keys"
		if not armed:
			panel.chosen.emit("reset_keys")
	)
	reset.focus_exited.connect(func() -> void:
		reset.set_pressed_no_signal(false)
		reset.text = "Restore default keys"
	)
	panel.content.add_child(reset)
	panel.rows.append(reset)

static func _heading(panel: PanelContainer, value: String) -> void:
	var head: Label = panel._label(value,16,GOLD)
	head.custom_minimum_size.y = 36.0*panel._scale
	panel.content.add_child(head)

static func _hint(panel: PanelContainer, value: String) -> void:
	var help: Label = panel._label(value,15,MIST)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.content.add_child(help)

static func _bind(panel: PanelContainer, action: String, key: String) -> Button:
	var b: Button = panel._button("",16)
	var id := "bind:"+action
	b.set_meta("id",id)
	b.accessibility_name = "%s, %s" % [LABELS.get(action,action.capitalize()),key]
	b.accessibility_description = "Choose a new key"
	b.pressed.connect(panel.chosen.emit.bind(id))
	panel.rows.append(b)
	return b

static func _movement(panel: PanelContainer, keys: Dictionary) -> void:
	var directions := {"left":"←","up":"↑","down":"↓","right":"→"}
	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_top",roundi(panel._scale*10))
	inset.add_theme_constant_override("margin_bottom",roundi(panel._scale*8))
	panel.content.add_child(inset)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	inset.add_child(row)
	for direction: String in directions:
		var b := _bind(panel,direction,keys[direction])
		var cap: Label = panel._label(directions[direction]+"   "+keys[direction],16,GOLD)
		b.set_meta("keycap",cap)
		b.set_meta("movement",true)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cap.clip_text = true
		b.add_child(cap)
		cap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_theme_stylebox_override("normal",panel._style(Color("#192f3b"),Color("#896e48"),5))
		b.custom_minimum_size.y = maxf(panel._side,46*panel._scale)
		row.add_child(b)
	_hint(panel,"Arrow keys also move. Up jumps in duels.")

static func _pair(panel: PanelContainer, label: String, value: String, button: Button = null, alternate: String = "") -> void:
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color("#32454b")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.content.add_child(rule)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",9)
	if button:
		panel.content.add_child(button)
		button.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 9
		row.offset_right = -9
		row.minimum_size_changed.connect(_fit.bind(panel,button,row))
	else:
		panel.content.add_child(row)
		row.custom_minimum_size.y = 40.0*panel._scale
	var name: Label = panel._label(label,16,PAPER)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(name)
	if not alternate.is_empty():
		row.add_child(panel._label(alternate,14,MIST))
	var cap: Label = panel._label(value,15,GOLD)
	if button:
		button.set_meta("keycap",cap)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.custom_minimum_size = Vector2(52,30)*panel._scale
	var style: StyleBoxFlat = panel._style(Color("#192f3b"),Color("#705c42"),5)
	style.content_margin_left = 8
	style.content_margin_right = 8
	cap.add_theme_stylebox_override("normal",style)
	row.add_child(cap)
	if button:
		_fit(panel,button,row)

static func _fit(panel: PanelContainer, b: Button, row: HBoxContainer) -> void:
	b.custom_minimum_size.y = maxf(panel._side,row.get_combined_minimum_size().y+10)

static func _device(panel: PanelContainer, data: Dictionary) -> void:
	var touch: bool = data.device == "Touch"
	var names: Dictionary = data.bindings
	_heading(panel,data.device)
	var keyboard: Button = panel._button("Keyboard bindings   ›",15)
	keyboard.set_meta("id","page:keys_keyboard")
	keyboard.pressed.connect(panel.chosen.emit.bind("page:keys_keyboard"))
	panel.rows.append(keyboard)
	panel.content.add_child(keyboard)
	_pair(panel,"Move","Drag the stick" if touch else "Left stick")
	_pair(panel,"Jump in duels","Up" if touch else "Stick up")
	_pair(panel,"Turn and tilt","Drag open ground" if touch else "Right stick")
	_pair(panel,"Zoom","Pinch or spread" if touch else "LT / RT")
	_pair(panel,"Reset view","Two-finger tap" if touch else "Press right stick")
	if not touch:_hint(panel,"In local co-op the second player uses the right stick and triggers.")
	for action: String in ["interact","next","attack","guard","dodge","heavy","switch","imprint"]:
		var binding: String = names[action]
		if touch and action in ["switch","imprint"]:
			binding = "More › "+binding
		_pair(panel,LABELS[action],binding)
	_pair(panel,"Pause",names.pause)
	if touch:
		_hint(panel,"Use the stick to move. Draw your weapon to reveal Strike and Roll.")
		_hint(panel,"Next target changes the selection. Confirm the named action to use it.")
		_hint(panel,"Swap changes weapons. Mark casts your spell or Imprint.")
		_hint(panel,"Find tools in Pause › Your life here.")
	else:
		for action: String in ["map","inventory","journal"]:
			_pair(panel,LABELS.get(action,action.capitalize()),names[action])
		_hint(panel,"Start › Your life here opens the other tools.")

extends RefCounted
## A single mapping supplies both live movement and the help page.
const DEFAULTS := {
	"up":KEY_W, "left":KEY_A, "down":KEY_S, "right":KEY_D, "interact":KEY_E, "next":KEY_TAB,
	"attack":KEY_F, "heavy":KEY_G, "guard":KEY_V, "dodge":KEY_SPACE, "switch":KEY_Q, "imprint":KEY_R,
	"inventory":KEY_I, "gear":KEY_K, "craft":KEY_C, "build":KEY_B, "map":KEY_M, "journal":KEY_J,
	"mark":KEY_P, "quick":KEY_F5, "settlement":KEY_H, "pause":KEY_ESCAPE
}
const PAD := {
	"interact":JOY_BUTTON_A, "attack":JOY_BUTTON_X, "dodge":JOY_BUTTON_B, "heavy":JOY_BUTTON_Y,
	"guard":JOY_BUTTON_LEFT_SHOULDER, "switch":JOY_BUTTON_DPAD_LEFT, "imprint":JOY_BUTTON_DPAD_RIGHT,
	"journal":JOY_BUTTON_DPAD_UP, "inventory":JOY_BUTTON_DPAD_DOWN, "map":JOY_BUTTON_BACK,
	"pause":JOY_BUTTON_START, "next":JOY_BUTTON_RIGHT_SHOULDER
}
const HELP := {
	"interact":"Talk, gather or use", "next":"Cycle nearby targets", "attack":"Attack • hold for combos",
	"guard":"Guard • tap to parry", "switch":"Switch weapon", "heavy":"Heavy attack",
	"imprint":"Imprint • rotate while building", "up":"Up • jump in duels", "dodge":"Dodge roll",
	"quick":"Save to active slot", "mark":"Open the Mark", "gear":"Equipment and bestiary"
}
var keys := DEFAULTS.duplicate()
var text_scale := 1.0
const DUNGEON_VIEWS := ["Wide","Trail","Close"]
var dungeon_view := 1
var reduced := false
var high_contrast := false
var action_left := false
var action_size := 100
var action_opacity := 100

static func _size_step(value:Variant, minimum:int, maximum:int)->int:
	if value is not int and value is not float:return 100
	if not is_finite(float(value)):return 100
	return roundi(clampf(float(value),minimum,maximum)/5.)*5

var master := 0.7
var music := 0.7
var effects := 0.8
var ambient := 0.6
var assists := false
var path := "user://pilgrimage.cfg"
var awaiting_release := false
# Mouse polling also reports the first touch finger. Only physical buttons
# that started in gameplay (after GUI routing) may own a combat command.
var _primary := false
var _secondary := false

func pointer(event: InputEventMouseButton) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION or (event.pressed and awaiting_release):
		return
	if event.button_index==MOUSE_BUTTON_LEFT:_primary=event.pressed and not event.canceled
	if event.button_index==MOUSE_BUTTON_RIGHT:_secondary=event.pressed and not event.canceled

var gamepad := false
var touch := false
var compact_touch := false

func names() -> Dictionary:
	var names_map: Dictionary = {}
	for action: String in keys:
		names_map[action] = OS.get_keycode_string(keys[action])
	names_map.jump = names_map.up
	if gamepad:
		names_map.merge({"attack":"X","guard":"LB","heavy":"Y","dodge":"B","interact":"A","next":"RB",
			"imprint":"D-right","switch":"D-left","jump":"Stick up","pause":"Start","map":"View",
			"inventory":"D-down","journal":"D-up","gear":"Start > Your life here > Gear",
			"craft":"Start > Your life here > Craft","build":"Start > Your life here > Build",
			"mark":"Start > Your life here > Mark","settlement":"Start > Your life here > Settlement",
			"quick":"Start > Save game"},true)
	elif touch:
		names_map.merge({"up":"▲","left":"◀","down":"▼","right":"▶","jump":"▲",
			"interact":"Use","next":"Next","attack":"Strike","heavy":"Heavy","guard":"Guard",
			"dodge":"Roll","switch":"Swap","imprint":"Mark","pause":"Pause","inventory":"Bag",
			"gear":"Gear","craft":"Craft","build":"Build","map":"Map","journal":"Journal",
			"mark":"Mark menu","settlement":"Pause > Settlement","quick":"Pause > Save game"},true)
		for a: String in ["inventory","gear","craft","build","map","journal","mark","settlement"]:
			var label: String = {"inventory":"Inventory", "gear":"Gear", "craft":"Craft", "build":"Build", "map":"Surveyed map", "journal":"Journal", "mark":"Mark", "settlement":"Settlement"}[a]
			names_map[a] = "Pause > Your life here > " + label
	return names_map

func load_config(mobile: bool = false) -> void:
	action_left=false
	action_size=100
	action_opacity=100
	var default_scale := 1.5 if mobile else 1.0
	text_scale = default_scale
	dungeon_view = 1
	var config := ConfigFile.new()
	if config.load(path) == OK:
		text_scale = clampf(config.get_value("view","scale",default_scale),1.0,2.0)
		dungeon_view = clampi(int(config.get_value("view","dungeon_view",1)),0,2)
		reduced = config.get_value("view","reduced",false)
		high_contrast = config.get_value("view","high_contrast",false)
		action_left = config.get_value("touch","left",false)==true
		action_size = _size_step(config.get_value("touch","size",100),95,120)
		action_opacity = _size_step(config.get_value("touch","opacity",100),55,100)
		assists = config.get_value("view","assist",false)
		for bus: String in ["master","music","effects","ambient"]:
			set(bus,clampf(config.get_value("audio",bus,get(bus)),0.0,1.0))
		for action: String in DEFAULTS:
			keys[action] = int(config.get_value("keys",action,DEFAULTS[action]))
	bind()

func save_config(refresh_bindings: bool = true) -> bool:
	var config := ConfigFile.new()
	config.set_value("view","scale",text_scale)
	config.set_value("view","dungeon_view",dungeon_view)
	config.set_value("view","reduced",reduced)
	config.set_value("view","high_contrast",high_contrast)
	config.set_value("view","assist",assists)
	config.set_value("touch","left",action_left)
	config.set_value("touch","size",action_size)
	config.set_value("touch","opacity",action_opacity)
	for bus: String in ["master","music","effects","ambient"]:
		config.set_value("audio",bus,get(bus))
	for action: String in keys:
		config.set_value("keys",action,keys[action])
	if refresh_bindings:
		bind()
	return config.save(path) == OK

func change(action: String, code: int) -> void:
	if keys.values().has(code):
		keys[keys.find_key(code)] = keys[action]
	keys[action] = code

func bind() -> void:
	# Some desktop and Web templates only supply keyboard Accept and Cancel.
	for action: String in ["ui_accept","ui_cancel"]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A if action == "ui_accept" else JOY_BUTTON_B
		if not InputMap.action_has_event(action,pad):
			InputMap.action_add_event(action,pad)
	for action: String in keys:
		var id := "ed_" + action
		if not InputMap.has_action(id):
			InputMap.add_action(id,0.23)
		InputMap.action_erase_events(id)
		var k := InputEventKey.new()
		k.keycode = keys[action]
		InputMap.action_add_event(id,k)
		if action in PAD:
			var j := InputEventJoypadButton.new()
			j.button_index = PAD[action]
			InputMap.action_add_event(id,j)
		if action in ["up","left","down","right"]:
			var a := InputEventJoypadMotion.new()
			a.axis = JOY_AXIS_LEFT_X if action in ["left","right"] else JOY_AXIS_LEFT_Y
			a.axis_value = -1 if action in ["left","up"] else 1
			InputMap.action_add_event(id,a)
			var arrow := InputEventKey.new()
			arrow.keycode = {"left":KEY_LEFT,"right":KEY_RIGHT,"up":KEY_UP,"down":KEY_DOWN}[action]
			InputMap.action_add_event(id,arrow)

func lock() -> void:
	_primary=false
	_secondary=false
	awaiting_release = true

func held(id: String) -> bool:
	return Input.is_action_pressed("ed_" + id)

func motion() -> Vector2:
	return Input.get_vector("ed_left","ed_right","ed_up","ed_down")

func neutral() -> bool:
	if motion().length_squared() > 0.0 or held("attack") or held("guard") or held("interact"):
		return false
	return not (_primary or _secondary)

func read(move: Vector2, aim: Vector2, mouse: bool) -> Dictionary:
	if awaiting_release:
		awaiting_release = not neutral()
		return {"move":Vector2.ZERO,"aim":Vector2.ZERO,"attack":false,"guard":false,"heavy":false,"switch":false,"dodge":false,"imprint":false,"jump":false}
	var click := mouse and _primary
	var command := {"move":move, "aim":aim if click else Vector2.ZERO, "attack":held("attack") or click,
		"guard":held("guard") or _secondary}
	for a: String in ["heavy","dodge","switch","imprint","up"]:
		command["jump" if a == "up" else a] = Input.is_action_just_pressed("ed_" + a)
	return command

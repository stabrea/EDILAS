extends SceneTree
## Device-specific controls guidance with optional keyboard bindings.
const Pages = preload("res://ui/pages.gd")
const Controls = preload("res://ui/controls.gd")
const State = preload("res://core/state.gd")
const Folio = preload("res://ui/folio.gd")
var errors: Array[String] = []
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		printerr("FAIL ", label)
func has_row(data: Dictionary, id: String) -> bool:
	for row: Dictionary in data.rows:
		if row.id == id: return true
	return false
func _initialize() -> void:
	var controls := Controls.new()
	var pages := Pages.new()
	pages.controls = controls
	var state := State.new()
	controls.touch = true
	var touch: Dictionary = pages.make(state,"keys")
	check(touch.body.begins_with("Touch"),"touch is primary")
	check(not touch.body.contains("Mouse click") and not has_row(touch,"reset_keys"),"touch screen avoids desktop dump")
	check(has_row(touch,"page:keys_keyboard"),"keyboard bindings remain accessible")
	var systems := pages.make(state,"systems")
	for compact: bool in [false,true]:
		controls.compact_touch = compact
		var names := controls.names()
		var guide := pages.make(state,"keys")
		check(names.pause == "Pause" and names.quick == "Pause > Save game","touch pause and save")
		for action: String in ["inventory","gear","craft","build","map","journal","mark","settlement"]:
			var route: String = "do:map" if action == "map" else Pages.LINKS[action]
			var index: int = systems.rows.find_custom(func(row: Dictionary) -> bool: return row.id == route)
			check(index >= 0,"systems menu includes "+action)
			if index >= 0:
				var path := "Pause > %s > %s" % [systems.title,systems.rows[index].label]
				check(names[action] == path and guide.bindings[action] == path,"touch settings match menu path "+action)
	controls.compact_touch = false
	controls.touch = false
	controls.gamepad = true
	var pad: Dictionary = pages.make(state,"keys")
	check(pad.body.begins_with("Gamepad") and not pad.body.contains("Mouse click"),"gamepad is primary")
	check(has_row(pad,"page:keys_keyboard"),"keyboard available from pad")
	controls.gamepad = false
	var key: Dictionary = pages.make(state,"keys")
	check(key.body.begins_with("Keyboard") and has_row(key,"reset_keys"),"keyboard primary and directly configurable")
	var keyboard: Dictionary = pages.make(state,"keys_keyboard")
	check(has_row(keyboard,"reset_keys") and has_row(keyboard,"bind:attack"),"keyboard bindings detail")
	var folio := Folio.new()
	check(folio.has_method("set_gamepad_mode"), "Folio supports controller prompts")
	if folio.has_method("set_gamepad_mode"):
		folio.call("set_gamepad_mode",true)
		check(folio._hint(false).contains("A") and folio._hint(false).contains("B") and not folio._hint(false).contains("Enter"), "controller footer uses controller labels")
		folio.set_touch_mode(true)
		check(folio._hint(false).contains("Tap"), "touch takes priority")
		folio.set_touch_mode(false)
		folio.call("set_gamepad_mode",false)
		check(folio._hint(false).contains("Enter"), "keyboard footer restored")
	folio.free()
	print("INPUT GUIDANCE ", checks, " checks, ", errors.size(), " failures")
	quit(1 if errors.size() else 0)
